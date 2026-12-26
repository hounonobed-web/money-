-- Le parrain est crédité quand le filleul a été actif 3 jours différents.
drop trigger reward_referrer on public.profiles;
create or replace function public.reward_referrer() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare code text; ref uuid;
begin
  if (select count(*) from public.player_daily_clicks where user_id = new.user_id) < 3 then return new; end if;
  select lower(raw_user_meta_data->>'ref') into code from auth.users where id = new.user_id;
  if code is null or code !~ '^[0-9a-f]{8}$' then return new; end if;
  select id into ref from public.profiles where left(id::text, 8) = code and id <> new.user_id and approval_status = 'approved' limit 1;
  if ref is null then return new; end if;
  insert into public.referral_rewards(referred_id, referrer_id) values (new.user_id, ref) on conflict do nothing;
  if found then
    update public.player_stats set points = points + 50, updated_at = now() where user_id = ref;
    insert into public.point_events(user_id, event_type, points_delta, description) values (ref, 'referral', 50, 'Parrainage validé');
  end if;
  return new;
end $$;
revoke execute on function public.reward_referrer() from public, anon, authenticated;
create trigger reward_referrer after insert on public.player_daily_clicks
for each row execute function public.reward_referrer();
