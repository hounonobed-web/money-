alter table public.point_events drop constraint point_events_event_type_check;
alter table public.point_events add constraint point_events_event_type_check
  check (event_type in ('click','mission','daily_bonus','cycle_bonus','referral'));

create table public.referral_rewards (
  referred_id uuid primary key references public.profiles(id) on delete cascade,
  referrer_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.referral_rewards enable row level security;
revoke all on public.referral_rewards from anon, authenticated;

-- 50 points au parrain quand l'administrateur valide le filleul (une seule fois)
create function public.reward_referrer() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare code text; ref uuid;
begin
  select lower(raw_user_meta_data->>'ref') into code from auth.users where id = new.id;
  if code is null or code !~ '^[0-9a-f]{8}$' then return new; end if;
  select id into ref from public.profiles
   where left(id::text, 8) = code and id <> new.id and approval_status = 'approved' limit 1;
  if ref is null then return new; end if;
  insert into public.referral_rewards(referred_id, referrer_id) values (new.id, ref) on conflict do nothing;
  if found then
    update public.player_stats set points = points + 50, updated_at = now() where user_id = ref;
    insert into public.point_events(user_id, event_type, points_delta, description)
    values (ref, 'referral', 50, 'Parrainage validé');
  end if;
  return new;
end $$;
revoke execute on function public.reward_referrer() from public, anon, authenticated;
create trigger reward_referrer after update of approval_status on public.profiles
for each row when (new.approval_status = 'approved' and old.approval_status is distinct from 'approved')
execute function public.reward_referrer();

-- Classement : prénom et initiale seulement, pour les comptes validés
create function public.get_leaderboard()
returns table(rank bigint, player text, points bigint, is_me boolean)
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or not exists(select 1 from public.profiles where id = auth.uid() and approval_status = 'approved') then
    raise exception 'Account approval required';
  end if;
  return query
  with ranked as (
    select rank() over (order by s.points desc) as r,
      coalesce(nullif(p.first_name, ''), 'Joueur') || coalesce(' ' || nullif(left(p.last_name, 1), '') || '.', '') as n,
      s.points::bigint as pts, p.id
    from public.player_stats s join public.profiles p on p.id = s.user_id
    where p.approval_status = 'approved')
  select r, n, pts, id = auth.uid() from ranked where r <= 20 or id = auth.uid() order by r limit 25;
end $$;

-- Série de jours consécutifs (heure de Lomé = UTC) et filleuls validés
create function public.get_my_progress() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); today date := (now() at time zone 'utc')::date; cur int; best int; refs int;
begin
  if uid is null then raise exception 'Authentication required'; end if;
  with days as (select distinct (created_at at time zone 'utc')::date as d from public.point_events
                where user_id = uid and event_type <> 'referral'),
  runs as (select count(*)::int as len, max(d) as last from
           (select d, d - (row_number() over (order by d))::int as g from days) x group by g)
  select coalesce(max(len) filter (where last >= today - 1), 0), coalesce(max(len), 0) into cur, best from runs;
  select count(*) into refs from public.referral_rewards where referrer_id = uid;
  return jsonb_build_object('streak', cur, 'best', best, 'referrals', refs);
end $$;
revoke execute on function public.get_leaderboard(), public.get_my_progress() from public, anon;
grant execute on function public.get_leaderboard(), public.get_my_progress() to authenticated;
