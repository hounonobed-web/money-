-- Active automatiquement un compte en attente dès que son e-mail est confirmé.
-- Les comptes suspendus (rejected) ne sont pas touchés.
create function public.approve_confirmed_user() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.email_confirmed_at is not null then
    update public.profiles set approval_status = 'approved'
    where id = new.id and approval_status = 'pending';
  end if;
  return new;
end $$;
revoke execute on function public.approve_confirmed_user() from public, anon, authenticated;

-- Le nom du déclencheur le place après on_auth_user_created (ordre alphabétique).
create trigger on_auth_user_z_confirmed
after insert or update of email_confirmed_at on auth.users
for each row execute function public.approve_confirmed_user();

update public.profiles p set approval_status = 'approved'
from auth.users u
where u.id = p.id and u.email_confirmed_at is not null and p.approval_status = 'pending';
