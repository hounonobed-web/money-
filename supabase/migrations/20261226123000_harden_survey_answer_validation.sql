create or replace function public.submit_survey(p_survey_id uuid,p_answers jsonb) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare uid uuid:=public.require_approved(); s public.surveys%rowtype; q public.survey_questions%rowtype; ans jsonb; opts uuid[]; pid uuid; txt text; valid_count integer;
begin
 if jsonb_typeof(p_answers)<>'array' then raise exception 'Réponses invalides.'; end if;
 select * into s from public.surveys where id=p_survey_id and status='published' and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>now()) for share;
 if not found then raise exception 'Cette enquête n’est plus disponible.'; end if;
 if exists(select 1 from jsonb_array_elements(p_answers) x where not exists(select 1 from public.survey_questions qx where qx.survey_id=s.id and qx.id::text=x->>'question_id')) then raise exception 'Une question transmise ne correspond pas à cette enquête.'; end if;
 if (select count(distinct x->>'question_id') from jsonb_array_elements(p_answers) x)<>jsonb_array_length(p_answers) then raise exception 'Une question ne peut recevoir qu’une réponse.'; end if;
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
 return pid;
exception when unique_violation then raise exception 'Vous avez déjà participé à cette enquête.';
end $$;