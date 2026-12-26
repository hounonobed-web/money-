create or replace function public.admin_delete_message(p_message_id bigint)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $function$
declare
  v_user_id uuid;
begin
  if auth.uid() is null or not public.is_moneyclick_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  if p_message_id is null or p_message_id <= 0 then
    raise exception 'Invalid message id' using errcode = '22023';
  end if;
  delete from public.messages where id = p_message_id returning user_id into v_user_id;
  if not found then
    raise exception 'Message not found' using errcode = 'P0002';
  end if;
  insert into public.admin_log(admin_id, action, target_user_id, details)
  values (auth.uid(), 'Message utilisateur supprimé', v_user_id, jsonb_build_object('message_id', p_message_id));
end;
$function$;
revoke all on function public.admin_delete_message(bigint) from public;
revoke all on function public.admin_delete_message(bigint) from anon;
grant execute on function public.admin_delete_message(bigint) to authenticated;
comment on function public.admin_delete_message(bigint) is 'Deletes one received MoneyClick message. Requires an authenticated MoneyClick admin and records the deletion in admin_log.';
