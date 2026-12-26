create or replace function public.admin_set_survey_status(p_survey_id uuid,p_status text) returns boolean language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
 if p_status not in ('published','closed','draft') then raise exception 'Statut invalide.'; end if;
 update public.surveys set status=p_status,updated_at=now() where id=p_survey_id;
 if not found then return false; end if;
 insert into public.admin_log(admin_id,action) values(auth.uid(),'Statut enquête modifié : '||p_status);
 return true;
end $$;
revoke execute on function public.admin_set_survey_status(uuid,text) from public,anon,authenticated;
grant execute on function public.admin_set_survey_status(uuid,text) to authenticated;