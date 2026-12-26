-- MoneyClick client portal: request ownership and a safe customer-facing status view.
-- Existing anonymous requests remain admin-only (created_by stays NULL).
-- Customer summaries are non-financial and never expose internal admin notes.

alter table public.business_integration_requests
  add column if not exists created_by uuid references auth.users(id) on delete set null,
  add column if not exists client_summary text not null default ''
    check (char_length(client_summary) <= 1200);

create index if not exists business_integration_requests_owner_created_idx
  on public.business_integration_requests(created_by, created_at desc)
  where created_by is not null;

grant insert (id, created_by) on table public.business_integration_requests to anon, authenticated;
grant select (
  id, company_name, survey_title, service_type, sample_range,
  target_region, desired_timeline, details, status, client_summary,
  created_at, updated_at
) on public.business_integration_requests to authenticated;

drop policy if exists business_requests_public_submit on public.business_integration_requests;
create policy business_requests_public_submit
  on public.business_integration_requests
  for insert
  to anon, authenticated
  with check (
    status = 'new'
    and admin_note = ''
    and reviewed_by is null
    and reviewed_at is null
    and created_by is not distinct from (select auth.uid())
    and (
      (select auth.uid()) is null
      or exists (
        select 1 from public.profiles p
        where p.id = (select auth.uid())
          and p.approval_status = 'approved'
      )
    )
  );

drop policy if exists business_requests_owner_read on public.business_integration_requests;
create policy business_requests_owner_read
  on public.business_integration_requests
  for select
  to authenticated
  using (
    created_by = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.approval_status = 'approved'
    )
  );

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
security invoker
set search_path = ''
as $$
declare
  v_id uuid := pg_catalog.gen_random_uuid();
  v_company text := btrim(coalesce(p_company_name, ''));
  v_title text := btrim(coalesce(p_survey_title, ''));
  v_region text := btrim(coalesce(p_target_region, ''));
  v_details text := btrim(coalesce(p_details, ''));
begin
  if nullif(btrim(coalesce(p_website, '')), '') is not null then raise exception 'Demande invalide.'; end if;
  if char_length(v_company) not between 2 and 100 then raise exception 'Le nom de l’organisation doit contenir entre 2 et 100 caractères.'; end if;
  if char_length(v_title) not between 4 and 120 then raise exception 'Le titre du sondage doit contenir entre 4 et 120 caractères.'; end if;
  if p_service_type not in ('Intégration simple','Conception et intégration','Diffusion et collecte','Étude complète') then raise exception 'Type de prestation invalide.'; end if;
  if p_sample_range not in ('100 à 250','251 à 500','501 à 1 000','Plus de 1 000','À déterminer') then raise exception 'Volume de réponses invalide.'; end if;
  if char_length(v_region) > 120 or char_length(v_details) > 1500 then raise exception 'La demande dépasse la longueur autorisée.'; end if;
  if p_desired_timeline not in ('Flexible','1 à 2 semaines','3 à 4 semaines','Plus d’un mois') then raise exception 'Délai invalide.'; end if;
  if (select auth.uid()) is not null and not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.approval_status = 'approved'
  ) then
    raise exception 'Votre compte MoneyClick doit être validé avant de soumettre une demande suivie.';
  end if;
  insert into public.business_integration_requests(
    id, created_by, company_name, survey_title, service_type,
    sample_range, target_region, desired_timeline, details
  ) values (
    v_id, (select auth.uid()), v_company, v_title, p_service_type,
    p_sample_range, v_region, p_desired_timeline, v_details
  );
  return v_id;
end;
$$;

revoke all on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) from public;
grant execute on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) to anon, authenticated;

create or replace function public.my_business_requests()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'Connectez-vous pour consulter vos demandes.'; end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.approval_status = 'approved'
  ) then
    raise exception 'Votre compte doit être validé par MoneyClick pour accéder au portail client.';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', r.id, 'company_name', r.company_name, 'survey_title', r.survey_title,
      'service_type', r.service_type, 'sample_range', r.sample_range,
      'target_region', r.target_region, 'desired_timeline', r.desired_timeline,
      'details', r.details, 'status', r.status, 'client_summary', r.client_summary,
      'created_at', r.created_at, 'updated_at', r.updated_at
    ) order by r.created_at desc)
    from public.business_integration_requests r
    where r.created_by = (select auth.uid())
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.my_business_requests() from public, anon;
grant execute on function public.my_business_requests() to authenticated;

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
    'stats', jsonb_build_object(
      'total', (select count(*) from public.business_integration_requests),
      'new', (select count(*) from public.business_integration_requests where status='new'),
      'reviewing', (select count(*) from public.business_integration_requests where status='reviewing'),
      'quote_prepared', (select count(*) from public.business_integration_requests where status='quote_prepared')
    ),
    'requests', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',r.id,'company_name',r.company_name,'survey_title',r.survey_title,
        'service_type',r.service_type,'sample_range',r.sample_range,
        'target_region',r.target_region,'desired_timeline',r.desired_timeline,
        'details',r.details,'status',r.status,'admin_note',r.admin_note,
        'client_summary',r.client_summary,'created_at',r.created_at,
        'updated_at',r.updated_at,'reviewed_at',r.reviewed_at
      ) order by r.created_at desc)
      from public.business_integration_requests r
    ), '[]'::jsonb)
  );
end;
$$;

drop function if exists public.admin_update_business_request(uuid,text,text);
create function public.admin_update_business_request(
  p_request_id uuid, p_status text, p_admin_note text default '', p_client_summary text default ''
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  if p_status not in ('new','reviewing','quote_prepared','declined','closed') then raise exception 'Statut invalide.'; end if;
  if char_length(coalesce(p_admin_note,'')) > 1000 then raise exception 'La note interne dépasse 1 000 caractères.'; end if;
  if char_length(coalesce(p_client_summary,'')) > 1200 then raise exception 'Le résumé client dépasse 1 200 caractères.'; end if;
  if p_status = 'quote_prepared' and char_length(btrim(coalesce(p_client_summary,''))) < 10 then
    raise exception 'Ajoutez un résumé de prestation visible par le client avant de préparer la proposition.';
  end if;
  update public.business_integration_requests
  set status=p_status, admin_note=btrim(coalesce(p_admin_note,'')),
      client_summary=btrim(coalesce(p_client_summary,'')), reviewed_by=auth.uid(),
      reviewed_at=now(), updated_at=now()
  where id=p_request_id;
  if not found then return false; end if;
  insert into public.admin_log(admin_id,action,details)
  values(auth.uid(),'Demande entreprise mise à jour',jsonb_build_object(
    'request_id',p_request_id,'status',p_status,
    'client_summary_updated',char_length(btrim(coalesce(p_client_summary,''))) > 0
  ));
  return true;
end;
$$;

revoke all on function public.admin_business_requests_overview() from public, anon;
grant execute on function public.admin_business_requests_overview() to authenticated;
revoke all on function public.admin_update_business_request(uuid,text,text,text) from public, anon;
grant execute on function public.admin_update_business_request(uuid,text,text,text) to authenticated;
