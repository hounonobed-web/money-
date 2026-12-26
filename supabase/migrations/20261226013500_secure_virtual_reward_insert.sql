-- Une demande de test ne peut être créée qu'en attente, sans champs de revue,
-- et sans dépasser le solde du demandeur.
drop policy "Approved users create own virtual reward requests" on public.virtual_reward_requests;
create policy "Approved users create own virtual reward requests"
on public.virtual_reward_requests for insert to authenticated
with check (
  user_id = (select auth.uid())
  and status = 'pending'
  and reviewer_note is null and reviewed_at is null and reviewed_by is null
  and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.approval_status = 'approved')
  and points_requested <= (select s.points from public.player_stats s where s.user_id = (select auth.uid()))
);
revoke insert on public.virtual_reward_requests from authenticated;
grant insert (user_id, points_requested) on public.virtual_reward_requests to authenticated;
