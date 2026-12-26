-- MoneyClick internal surveys. Rewards are virtual points only.
alter table public.point_events drop constraint if exists point_events_event_type_check;
alter table public.point_events add constraint point_events_event_type_check check(event_type in ('click','mission','daily_bonus','cycle_bonus','referral','survey'));

create table if not exists public.surveys(id uuid primary key default gen_random_uuid(),title text not null check(char_length(btrim(title)) between 4 and 100),description text not null default '' check(char_length(description)<=600),reward_points integer not null default 0 check(reward_points between 0 and 1000),status text not null default 'draft' check(status in ('draft','published','closed')),starts_at timestamptz,ends_at timestamptz,created_by uuid references auth.users(id) on delete set null,created_at timestamptz not null default now(),updated_at timestamptz not null default now(),check(starts_at is null or ends_at is null or ends_at>starts_at));
create table if not exists public.survey_questions(id uuid primary key default gen_random_uuid(),survey_id uuid not null references public.surveys(id) on delete cascade,prompt text not null check(char_length(btrim(prompt)) between 3 and 300),question_type text not null check(question_type in ('single_choice','multiple_choice','text')),required boolean not null default true,position integer not null default 0);
create table if not exists public.survey_options(id uuid primary key default gen_random_uuid(),question_id uuid not null references public.survey_questions(id) on delete cascade,label text not null check(char_length(btrim(label)) between 1 and 160),position integer not null default 0);
create table if not exists public.survey_participations(id uuid primary key default gen_random_uuid(),survey_id uuid not null references public.surveys(id) on delete cascade,user_id uuid not null references public.profiles(id) on delete cascade,status text not null default 'pending' check(status in ('pending','approved','rejected')),submitted_at timestamptz not null default now(),reviewed_at timestamptz,reviewed_by uuid references auth.users(id) on delete set null,reviewer_note text check(reviewer_note is null or char_length(reviewer_note)<=300),rewarded_at timestamptz,unique(survey_id,user_id));
create table if not exists public.survey_answers(id uuid primary key default gen_random_uuid(),participation_id uuid not null references public.survey_participations(id) on delete cascade,question_id uuid not null references public.survey_questions(id) on delete cascade,answer_text text,selected_option_ids uuid[] not null default '{}',unique(participation_id,question_id));
create index if not exists surveys_status_dates_idx on public.surveys(status,starts_at,ends_at);
create index if not exists survey_questions_order_idx on public.survey_questions(survey_id,position);
create index if not exists survey_options_order_idx on public.survey_options(question_id,position);
create index if not exists survey_participations_status_idx on public.survey_participations(status,submitted_at desc);
create index if not exists survey_participations_user_idx on public.survey_participations(user_id,submitted_at desc);
alter table public.surveys enable row level security;
alter table public.survey_questions enable row level security;
alter table public.survey_options enable row level security;
alter table public.survey_participations enable row level security;
alter table public.survey_answers enable row level security;
revoke all on public.surveys,public.survey_questions,public.survey_options,public.survey_participations,public.survey_answers from anon,authenticated;

create or replace function public.list_available_surveys() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare uid uuid:=public.require_approved();
begin
 return coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'title',s.title,'description',s.description,'reward_points',s.reward_points,'question_count',(select count(*) from public.survey_questions q where q.survey_id=s.id),'questions',coalesce((select jsonb_agg(jsonb_build_object('id',q.id,'prompt',q.prompt,'type',q.question_type,'required',q.required,'options',coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'label',o.label) order by o.position,o.id) from public.survey_options o where o.question_id=q.id),'[]'::jsonb)) order by q.position,q.id) from public.survey_questions q where q.survey_id=s.id),'[]'::jsonb)) order by s.created_at desc) from public.surveys s where s.status='published' and (s.starts_at is null or s.starts_at<=now()) and (s.ends_at is null or s.ends_at>now()) and not exists(select 1 from public.survey_participations p where p.survey_id=s.id and p.user_id=uid)),'[]'::jsonb);
end $$;
create or replace function public.my_survey_history() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'title',s.title,'reward_points',s.reward_points,'status',p.status,'submitted_at',p.submitted_at,'reviewer_note',p.reviewer_note) order by p.submitted_at desc) from public.survey_participations p join public.surveys s on s.id=p.survey_id where p.user_id=auth.uid()),'[]'::jsonb);
end $$;
create or replace function public.submit_survey(p_survey_id uuid,p_answers jsonb) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare uid uuid:=public.require_approved(); s public.surveys%rowtype; q public.survey_questions%rowtype; ans jsonb; opts uuid[]; pid uuid; txt text; valid_count integer;
begin
 if jsonb_typeof(p_answers)<>'array' then raise exception 'Réponses invalides.'; end if;
 select * into s from public.surveys where id=p_survey_id and status='published' and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>now()) for share;
 if not found then raise exception 'Cette enquête n’est plus disponible.'; end if;
 insert into public.survey_participations(survey_id,user_id) values(s.id,uid) returning id into pid;
 for q in select * from public.survey_questions where survey_id=s.id order by position,id loop
  select x into ans from jsonb_array_elements(p_answers) x where x->>'question_id'=q.id::text limit 1;
  if ans is null then if q.required then raise exception 'Une réponse obligatoire est manquante.'; end if; continue; end if;
  txt:=nullif(btrim(ans->>'text'),'');
  if q.question_type='text' then
   if q.required and (txt is null or char_length(txt)<2) then raise exception 'Réponse textuelle trop courte.'; end if;
   if txt is not null and char_length(txt)>1000 then raise exception 'Réponse trop longue.'; end if;
   insert into public.survey_answers(participation_id,question_id,answer_text) values(pid,q.id,txt);
  else
   if jsonb_typeof(ans->'option_ids')<>'array' then raise exception 'Choix de réponse invalide.'; end if;
   select coalesce(array_agg(v::uuid),'{}'::uuid[]) into opts from jsonb_array_elements_text(ans->'option_ids') v;
   if q.question_type='single_choice' and cardinality(opts)>1 then raise exception 'Un seul choix est autorisé.'; end if;
   if q.required and cardinality(opts)=0 then raise exception 'Choisissez une réponse.'; end if;
   select count(*) into valid_count from public.survey_options o where o.question_id=q.id and o.id=any(opts);
   if valid_count<>cardinality(opts) then raise exception 'Un choix ne correspond pas à cette question.'; end if;
   insert into public.survey_answers(participation_id,question_id,selected_option_ids) values(pid,q.id,opts);
  end if;
 end loop;
 if jsonb_array_length(p_answers)>(select count(*) from public.survey_questions where survey_id=s.id) then raise exception 'Des réponses inconnues ont été transmises.'; end if;
 return pid;
exception when unique_violation then raise exception 'Vous avez déjà participé à cette enquête.';
end $$;
create or replace function public.admin_save_survey(p_survey_id uuid,p_title text,p_description text,p_reward_points integer,p_status text,p_starts_at timestamptz,p_ends_at timestamptz,p_questions jsonb) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare sid uuid:=p_survey_id; q jsonb; qid uuid; opt jsonb; n integer:=0;
begin
 if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
 if char_length(btrim(coalesce(p_title,''))) not between 4 and 100 then raise exception 'Titre : 4 à 100 caractères.'; end if;
 if char_length(coalesce(p_description,''))>600 then raise exception 'Description trop longue.'; end if;
 if coalesce(p_reward_points,-1) not between 0 and 1000 then raise exception 'Récompense : 0 à 1000 points virtuels.'; end if;
 if p_status not in ('draft','published','closed') then raise exception 'Statut invalide.'; end if;
 if p_starts_at is not null and p_ends_at is not null and p_ends_at<=p_starts_at then raise exception 'La date de fin doit suivre la date de début.'; end if;
 if jsonb_typeof(p_questions)<>'array' or jsonb_array_length(p_questions) not between 1 and 20 then raise exception 'Ajoutez de 1 à 20 questions.'; end if;
 if sid is not null then
  if exists(select 1 from public.survey_participations where survey_id=sid) then raise exception 'Une enquête ayant reçu des réponses ne peut plus être modifiée.'; end if;
  update public.surveys set title=btrim(p_title),description=btrim(coalesce(p_description,'')),reward_points=p_reward_points,status=p_status,starts_at=p_starts_at,ends_at=p_ends_at,updated_at=now() where id=sid;
  if not found then raise exception 'Enquête introuvable.'; end if;
  delete from public.survey_questions where survey_id=sid;
 else
  insert into public.surveys(title,description,reward_points,status,starts_at,ends_at,created_by) values(btrim(p_title),btrim(coalesce(p_description,'')),p_reward_points,p_status,p_starts_at,p_ends_at,auth.uid()) returning id into sid;
 end if;
 for q in select value from jsonb_array_elements(p_questions) loop
  n:=n+1;
  if char_length(btrim(coalesce(q->>'prompt','')))<3 or char_length(q->>'prompt')>300 then raise exception 'Question invalide.'; end if;
  if coalesce(q->>'type','') not in ('single_choice','multiple_choice','text') then raise exception 'Type de question invalide.'; end if;
  if q->>'type'<>'text' and (jsonb_typeof(q->'options')<>'array' or jsonb_array_length(q->'options')<2 or jsonb_array_length(q->'options')>10) then raise exception 'Chaque question à choix doit avoir de 2 à 10 options.'; end if;
  insert into public.survey_questions(survey_id,prompt,question_type,required,position) values(sid,btrim(q->>'prompt'),q->>'type',coalesce((q->>'required')::boolean,true),n) returning id into qid;
  if q->>'type'<>'text' then
   for opt in select value from jsonb_array_elements(q->'options') loop
    if char_length(btrim(coalesce(opt#>>'{}','')))=0 or char_length(opt#>>'{}')>160 then raise exception 'Option invalide.'; end if;
    insert into public.survey_options(question_id,label,position) values(qid,btrim(opt#>>'{}'),coalesce((select max(position)+1 from public.survey_options where question_id=qid),1));
   end loop;
  end if;
 end loop;
 insert into public.admin_log(admin_id,action) values(auth.uid(),'Enquête créée ou modifiée : '||btrim(p_title));
 return sid;
end $$;
create or replace function public.admin_survey_overview() returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
 return jsonb_build_object('surveys',coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'title',s.title,'description',s.description,'reward_points',s.reward_points,'status',s.status,'created_at',s.created_at,'responses',(select count(*) from public.survey_participations p where p.survey_id=s.id)) order by s.created_at desc) from public.surveys s),'[]'::jsonb),'pending',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'survey_title',s.title,'reward_points',s.reward_points,'user_id',p.user_id,'player',coalesce(nullif(btrim(concat_ws(' ',pr.first_name,pr.last_name)),''),'Membre'),'email',u.email,'submitted_at',p.submitted_at,'answers',coalesce((select jsonb_agg(jsonb_build_object('question',q.prompt,'text',a.answer_text,'choices',coalesce((select jsonb_agg(o.label order by o.position) from public.survey_options o where o.id=any(a.selected_option_ids)),'[]'::jsonb)) order by q.position) from public.survey_answers a join public.survey_questions q on q.id=a.question_id where a.participation_id=p.id),'[]'::jsonb)) order by p.submitted_at) from public.survey_participations p join public.surveys s on s.id=p.survey_id join public.profiles pr on pr.id=p.user_id left join auth.users u on u.id=p.user_id where p.status='pending'),'[]'::jsonb));
end $$;
create or replace function public.review_survey_participation(p_participation_id uuid,p_decision text,p_note text default null) returns boolean language plpgsql security definer set search_path=public,pg_temp as $$
declare p public.survey_participations%rowtype; s public.surveys%rowtype;
begin
 if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
 if p_decision not in ('approved','rejected') then raise exception 'Décision invalide.'; end if;
 select * into p from public.survey_participations where id=p_participation_id for update;
 if not found or p.status<>'pending' then return false; end if;
 select * into s from public.surveys where id=p.survey_id;
 update public.survey_participations set status=p_decision,reviewed_at=now(),reviewed_by=auth.uid(),reviewer_note=nullif(left(btrim(coalesce(p_note,'')),300),''),rewarded_at=case when p_decision='approved' and s.reward_points>0 then now() else null end where id=p.id;
 if p_decision='approved' and s.reward_points>0 then
  update public.player_stats set points=points+s.reward_points,updated_at=now() where user_id=p.user_id;
  insert into public.point_events(user_id,event_type,points_delta,description) values(p.user_id,'survey',s.reward_points,'Enquête validée : '||s.title);
 end if;
 insert into public.admin_log(admin_id,action) values(auth.uid(),'Participation enquête '||left(p.id::text,8)||' : '||p_decision);
 return true;
end $$;
revoke execute on function public.list_available_surveys(),public.my_survey_history(),public.submit_survey(uuid,jsonb),public.admin_save_survey(uuid,text,text,integer,text,timestamptz,timestamptz,jsonb),public.admin_survey_overview(),public.review_survey_participation(uuid,text,text) from public,anon,authenticated;
grant execute on function public.list_available_surveys(),public.my_survey_history(),public.submit_survey(uuid,jsonb) to authenticated;
grant execute on function public.admin_save_survey(uuid,text,text,integer,text,timestamptz,timestamptz,jsonb),public.admin_survey_overview(),public.review_survey_participation(uuid,text,text) to authenticated;