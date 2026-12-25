-- Restrict the admin-role helper to authenticated callers and avoid running it with elevated privileges.
alter function public.is_moneyclick_admin() security invoker;
revoke execute on function public.is_moneyclick_admin() from public, anon;
grant execute on function public.is_moneyclick_admin() to authenticated, service_role;

-- Add indexes for foreign-key joins and delete/update checks as the player base grows.
create index if not exists messages_user_id_idx on public.messages (user_id);
create index if not exists mission_claims_mission_id_idx on public.mission_claims (mission_id);
create index if not exists mission_submissions_mission_id_idx on public.mission_submissions (mission_id);
create index if not exists mission_submissions_reviewed_by_idx on public.mission_submissions (reviewed_by);
create index if not exists referral_rewards_referrer_id_idx on public.referral_rewards (referrer_id);
