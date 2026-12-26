-- MoneyClick business survey integration requests.
-- Public submissions are accepted only through a narrow validated RPC.
-- No payment, payout, identity or financial data is stored.

create table if not exists public.business_integration_requests (
  id uuid primary key default gen_random_uuid(),
  company_name text not null check (char_length(btrim(company_name)) between 2 and 100),
  survey_title text not null check (char_length(btrim(survey_title)) between 4 and 120),
  service_type text not null check (service_type in ('Intégration simple','Conception et intégration','Diffusion et collecte','Étude complète')),
  sample_range text not null check (sample_range in ('100 à 250','251 à 500','501 à 1 000','Plus de 1 000','À déterminer')),
  target_region text not null default '' check (char_length(target_region) <= 120),
  desired_timeline text not null check (desired_timeline in ('Flexible','1 à 2 semaines','3 à 4 semaines','Plus d’un mois')),
  details text not null default '' check (char_length(details) <= 1500),
  status text not null default 'new' check (status in ('new','reviewing','quote_prepared','declined','closed')),
  admin_note text not null default '' check (char_length(admin_note) <= 1000),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.business_integration_requests enable row level security;
revoke all on table public.business_integration_requests from public, anon, authenticated;
grant all on table public.business_integration_requests to service_role;

create index if not exists business_integration_requests_status_created_idx
  on public.business_integration_requests(status, created_at desc);
create index if not exists business_integration_requests_company_title_created_idx
  on public.business_integration_requests(lower(company_name), lower(survey_title), created_at desc);

create or replace function public.submit_business_integration_request(
  p_company_name text,
  p_survey_title text,
  p_service_type text,
  p_sample_range text,
  p_target_region text default '',
  p_desired_timeline text default 'Flexible',
  p_details text default '',
  p_website text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_company text := btrim(coalesce(p_company_name, ''));
  v_title text := btrim(coalesce(p_survey_title, ''));
  v_region text := btrim(coalesce(p_target_region, ''));
  v_details text := btrim(coalesce(p_details, ''));
begin
  if nullif(btrim(coalesce(p_website, '')), '') is not null then
    raise exception 'Demande invalide.';
  end if;
  if char_length(v_company) not between 2 and 100 then
    raise exception 'Le nom de l’organisation doit contenir entre 2 et 100 caractères.';
  end if;
  if char_length(v_title) not between 4 and 120 then
    raise exception 'Le titre du sondage doit contenir entre 4 et 120 caractères.';
  end if;
  if p_service_type not in ('Intégration simple','Conception et intégration','Diffusion et collecte','Étude complète') then
    raise exception 'Type de prestation invalide.';
  end if;
  if p_sample_range not in ('100 à 250','251 à 500','501 à 1 000','Plus de 1 000','À déterminer') then
    raise exception 'Volume de réponses invalide.';
  end if;
  if char_length(v_region) > 120 or char_length(v_details) > 1500 then
    raise exception 'La demande dépasse la longueur autorisée.';
  end if;
  if p_desired_timeline not in ('Flexible','1 à 2 semaines','3 à 4 semaines','Plus d’un mois') then
    raise exception 'Délai invalide.';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(lower(v_company) || '|' || lower(v_title), 0));
  select r.id into v_id
  from public.business_integration_requests r
  where lower(r.company_name)=lower(v_company)
    and lower(r.survey_title)=lower(v_title)
    and r.created_at > now() - interval '10 minutes'
  order by r.created_at desc limit 1;
  if v_id is not null then return v_id; end if;
  insert into public.business_integration_requests(company_name,survey_title,service_type,sample_range,target_region,desired_timeline,details)
  values(v_company,v_title,p_service_type,p_sample_range,v_region,p_desired_timeline,v_details)
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) from public;
grant execute on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) to anon, authenticated;

create or replace function public.admin_business_requests_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  return jsonb_build_object(
    'stats',jsonb_build_object(
      'total',(select count(*) from public.business_integration_requests),
      'new',(select count(*) from public.business_integration_requests where status='new'),
      'reviewing',(select count(*) from public.business_integration_requests where status='reviewing'),
      'quote_prepared',(select count(*) from public.business_integration_requests where status='quote_prepared')
    ),
    'requests',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',r.id,'company_name',r.company_name,'survey_title',r.survey_title,
        'service_type',r.service_type,'sample_range',r.sample_range,
        'target_region',r.target_region,'desired_timeline',r.desired_timeline,
        'details',r.details,'status',r.status,'admin_note',r.admin_note,
        'created_at',r.created_at,'updated_at',r.updated_at,'reviewed_at',r.reviewed_at
      ) order by r.created_at desc)
      from public.business_integration_requests r
    ),'[]'::jsonb)
  );
end;
$$;

create or replace function public.admin_update_business_request(p_request_id uuid,p_status text,p_admin_note text default '')
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  if p_status not in ('new','reviewing','quote_prepared','declined','closed') then raise exception 'Statut invalide.'; end if;
  if char_length(coalesce(p_admin_note,'')) > 1000 then raise exception 'La note dépasse 1 000 caractères.'; end if;
  update public.business_integration_requests
  set status=p_status,admin_note=btrim(coalesce(p_admin_note,'')),reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now()
  where id=p_request_id;
  if not found then return false; end if;
  insert into public.admin_log(admin_id,action,details)
  values(auth.uid(),'Demande entreprise mise à jour',jsonb_build_object('request_id',p_request_id,'status',p_status));
  return true;
end;
$$;

revoke all on function public.admin_business_requests_overview() from public, anon;
grant execute on function public.admin_business_requests_overview() to authenticated;
revoke all on function public.admin_update_business_request(uuid,text,text) from public, anon;
grant execute on function public.admin_update_business_request(uuid,text,text) to authenticated;
