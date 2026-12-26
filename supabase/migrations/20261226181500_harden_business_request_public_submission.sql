-- Harden public submission: SECURITY INVOKER plus column-level INSERT and RLS.
-- Visitors can submit a request but cannot read or modify any submitted row.

revoke all on table public.business_integration_requests from public, anon, authenticated;
grant insert (company_name,survey_title,service_type,sample_range,target_region,desired_timeline,details)
  on table public.business_integration_requests to anon, authenticated;

drop policy if exists business_requests_public_submit on public.business_integration_requests;
create policy business_requests_public_submit
  on public.business_integration_requests
  for insert
  to anon, authenticated
  with check (
    status='new'
    and admin_note=''
    and reviewed_by is null
    and reviewed_at is null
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
  v_id uuid;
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
  insert into public.business_integration_requests(company_name,survey_title,service_type,sample_range,target_region,desired_timeline,details)
  values(v_company,v_title,p_service_type,p_sample_range,v_region,p_desired_timeline,v_details)
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) from public;
grant execute on function public.submit_business_integration_request(text,text,text,text,text,text,text,text) to anon, authenticated;
