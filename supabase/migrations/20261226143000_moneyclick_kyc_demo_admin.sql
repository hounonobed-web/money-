create table if not exists public.kyc_demo_cases (
  id uuid primary key default gen_random_uuid(),
  case_code text not null unique,
  demo_label text not null default 'Dossier fictif de démonstration',
  status text not null default 'pending' check (status in ('pending','review','closed')),
  review_note text not null default 'Aucune pièce collectée' check (review_note in ('Aucune pièce collectée','Parcours de démonstration vérifié','Dossier fictif clôturé')),
  demo_only boolean not null default true check (demo_only = true),
  created_by uuid references auth.users(id) on delete set null,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.kyc_demo_cases enable row level security;
revoke all on public.kyc_demo_cases from public, anon, authenticated;
insert into public.kyc_demo_cases(case_code,demo_label,status,review_note,demo_only)
values
 ('DEMO-001','Dossier fictif — parcours initial','pending','Aucune pièce collectée',true),
 ('DEMO-002','Dossier fictif — contrôle simulé','review','Parcours de démonstration vérifié',true),
 ('DEMO-003','Dossier fictif — clôture simulée','closed','Dossier fictif clôturé',true)
on conflict (case_code) do nothing;

create or replace function public.admin_kyc_demo_list()
returns table(id uuid, case_code text, demo_label text, status text, review_note text, demo_only boolean, created_at timestamptz, updated_at timestamptz)
language plpgsql stable security definer set search_path = public, auth, pg_temp
as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  return query select c.id,c.case_code,c.demo_label,c.status,c.review_note,c.demo_only,c.created_at,c.updated_at
    from public.kyc_demo_cases c where c.demo_only = true order by c.created_at desc;
end;
$$;

create or replace function public.admin_kyc_demo_create()
returns table(id uuid, case_code text, demo_label text, status text, review_note text, demo_only boolean, created_at timestamptz, updated_at timestamptz)
language plpgsql security definer set search_path = public, auth, pg_temp
as $$
declare new_id uuid; new_code text;
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  new_id := gen_random_uuid();
  new_code := 'DEMO-' || upper(substr(replace(new_id::text,'-',''),1,8));
  insert into public.kyc_demo_cases(id,case_code,demo_label,status,review_note,demo_only,created_by,updated_by)
  values(new_id,new_code,'Dossier fictif — nouveau test','pending','Aucune pièce collectée',true,auth.uid(),auth.uid());
  insert into public.admin_log(admin_id,action,details)
  values(auth.uid(),'kyc_demo_case_created',jsonb_build_object('case_code',new_code,'demo_only',true));
  return query select c.id,c.case_code,c.demo_label,c.status,c.review_note,c.demo_only,c.created_at,c.updated_at
    from public.kyc_demo_cases c where c.id=new_id;
end;
$$;

create or replace function public.admin_kyc_demo_update(p_case_id uuid,p_status text,p_review_note text)
returns boolean
language plpgsql security definer set search_path = public, auth, pg_temp
as $$
declare changed boolean;
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  if p_status not in ('pending','review','closed') then raise exception 'Invalid demo status'; end if;
  if p_review_note not in ('Aucune pièce collectée','Parcours de démonstration vérifié','Dossier fictif clôturé') then raise exception 'Invalid demo note'; end if;
  update public.kyc_demo_cases set status=p_status,review_note=p_review_note,updated_at=now(),updated_by=auth.uid()
    where id=p_case_id and demo_only=true;
  changed := found;
  if changed then
    insert into public.admin_log(admin_id,action,details)
    select auth.uid(),'kyc_demo_case_updated',jsonb_build_object('case_code',c.case_code,'status',p_status,'demo_only',true)
      from public.kyc_demo_cases c where c.id=p_case_id;
  end if;
  return changed;
end;
$$;

revoke all on function public.admin_kyc_demo_list() from public, anon, authenticated;
revoke all on function public.admin_kyc_demo_create() from public, anon, authenticated;
revoke all on function public.admin_kyc_demo_update(uuid,text,text) from public, anon, authenticated;
grant execute on function public.admin_kyc_demo_list() to authenticated;
grant execute on function public.admin_kyc_demo_create() to authenticated;
grant execute on function public.admin_kyc_demo_update(uuid,text,text) to authenticated;
