create table public.offerwall_transactions (
  tx_id text not null,
  reversal boolean not null default false,
  user_id uuid not null references public.profiles(id) on delete cascade,
  points integer not null check (points >= 0),
  created_at timestamptz not null default now(),
  primary key (tx_id, reversal)
);
alter table public.offerwall_transactions enable row level security;
revoke all on public.offerwall_transactions from anon, authenticated;

alter table public.point_events drop constraint point_events_points_delta_check;
alter table public.point_events add constraint point_events_points_delta_check
  check (points_delta > 0 or (event_type = 'survey' and points_delta <> 0));

create function public.credit_offerwall(p_user uuid, p_tx text, p_points integer, p_reversal boolean)
returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare balance bigint; delta integer;
begin
  if not exists(select 1 from public.profiles where id = p_user and approval_status = 'approved') then return 'ignored'; end if;
  select points into balance from public.player_stats where user_id = p_user for update;
  if not found then return 'ignored'; end if;
  insert into public.offerwall_transactions(tx_id, reversal, user_id, points)
  values (p_tx, p_reversal, p_user, abs(p_points)) on conflict do nothing;
  if not found then return 'duplicate'; end if;
  delta := case when p_reversal then -least(abs(p_points)::bigint, balance)::integer else abs(p_points) end;
  if delta = 0 then return 'ok'; end if;
  update public.player_stats set points = points + delta, updated_at = now() where user_id = p_user;
  insert into public.point_events(user_id, event_type, points_delta, description)
  values (p_user, 'survey', delta, case when p_reversal then 'Sondage annulé' else 'Sondage TheoremReach' end);
  return 'ok';
end $$;
revoke execute on function public.credit_offerwall(uuid, text, integer, boolean) from public, anon, authenticated;
grant execute on function public.credit_offerwall(uuid, text, integer, boolean) to service_role;
