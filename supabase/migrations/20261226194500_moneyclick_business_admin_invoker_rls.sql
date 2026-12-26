-- Keep the business portal administration under invoker privileges and explicit RLS.
-- Admin functions do not bypass row security; admin role is checked both in RPCs and policies.

grant select (admin_note, reviewed_by, reviewed_at)
  on public.business_integration_requests to authenticated;
grant update (status, admin_note, client_summary, reviewed_by, reviewed_at, updated_at)
  on public.business_integration_requests to authenticated;

drop policy if exists business_requests_admin_read on public.business_integration_requests;
create policy business_requests_admin_read
  on public.business_integration_requests
  for select
  to authenticated
  using ((select auth.uid()) is not null and public.is_moneyclick_admin());

drop policy if exists business_requests_admin_update on public.business_integration_requests;
create policy business_requests_admin_update
  on public.business_integration_requests
  for update
  to authenticated
  using ((select auth.uid()) is not null and public.is_moneyclick_admin())
  with check ((select auth.uid()) is not null and public.is_moneyclick_admin());

grant insert (admin_id, action, details) on public.admin_log to authenticated;
drop policy if exists admin_log_admin_insert on public.admin_log;
create policy admin_log_admin_insert
  on public.admin_log
  for insert
  to authenticated
  with check (
    admin_id = (select auth.uid())
    and (select auth.uid()) is not null
    and public.is_moneyclick_admin()
  );

create or replace function public.admin_business_requests_overview()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.is_moneyclick_admin() then
    raise exception 'Admin access required';
  end if;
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

create or replace function public.admin_update_business_request(
  p_request_id uuid, p_status text, p_admin_note text default '', p_client_summary text default ''
)
returns boolean
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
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
