alter table public.profiles add column nickname text
  check (nickname is null or char_length(btrim(nickname)) between 2 and 20);
grant update (nickname) on public.profiles to authenticated;

create table public.period_claims (
  user_id uuid not null references public.profiles(id) on delete cascade,
  mission text not null check (mission in ('day','week')),
  period date not null,
  primary key (user_id, mission, period));
create table public.announcements (
  id bigint generated always as identity primary key,
  body text not null check (char_length(body) between 1 and 300),
  created_at timestamptz not null default now());
create table public.messages (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 3 and 1000),
  created_at timestamptz not null default now());
create table public.admin_log (
  id bigint generated always as identity primary key,
  admin_id uuid, action text not null, created_at timestamptz not null default now());
alter table public.period_claims enable row level security;
alter table public.announcements enable row level security;
alter table public.messages enable row level security;
alter table public.admin_log enable row level security;
revoke all on public.period_claims, public.announcements, public.messages, public.admin_log from anon, authenticated;

create function public.require_approved() returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or not exists(select 1 from public.profiles where id = auth.uid() and approval_status = 'approved')
  then raise exception 'Account approval required'; end if;
  return auth.uid();
end $$;

create function public.period_missions() returns table(mission text, done int, target int, reward int, claimed boolean)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := public.require_approved();
begin
  return query select m.k,
    (select count(*)::int from public.point_events e where e.user_id = uid and e.event_type = 'click'
       and e.created_at >= date_trunc(m.k, now(), 'UTC')), m.t, m.r,
    exists(select 1 from public.period_claims c where c.user_id = uid and c.mission = m.k
       and c.period = (date_trunc(m.k, now(), 'UTC') at time zone 'UTC')::date)
  from (values ('day', 25, 20), ('week', 150, 100)) as m(k, t, r);
end $$;

create function public.claim_period_mission(p_mission text) returns boolean
language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := public.require_approved(); m record;
begin
  perform 1 from public.player_stats where user_id = uid for update;
  select * into m from public.period_missions() x where x.mission = p_mission;
  if not found or m.claimed or m.done < m.target then return false; end if;
  insert into public.period_claims values (uid, p_mission, (date_trunc(p_mission, now(), 'UTC') at time zone 'UTC')::date)
    on conflict do nothing;
  if not found then return false; end if;
  update public.player_stats set points = points + m.reward, updated_at = now() where user_id = uid;
  insert into public.point_events(user_id, event_type, points_delta, description)
    values (uid, 'mission', m.reward, case p_mission when 'day' then 'Mission du jour' else 'Mission de la semaine' end);
  return true;
end $$;

create function public.leaderboard_by(p_period text) returns table(rank bigint, player text, points bigint, is_me boolean)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := public.require_approved(); since timestamptz;
begin
  since := case p_period when 'week' then date_trunc('week', now(), 'UTC')
                         when 'month' then date_trunc('month', now(), 'UTC') end;
  return query
  with totals as (
    select p.id,
      coalesce(btrim(p.nickname), coalesce(nullif(p.first_name, ''), 'Joueur') || coalesce(' ' || nullif(left(p.last_name, 1), '') || '.', '')) as n,
      (case when since is null then s.points::bigint else
        coalesce((select sum(e.points_delta) from public.point_events e where e.user_id = p.id and e.created_at >= since), 0)::bigint end) as pts
    from public.profiles p join public.player_stats s on s.user_id = p.id
    where p.approval_status = 'approved'),
  ranked as (select rank() over (order by t.pts desc) as r, t.n, t.pts, t.id from totals t)
  select x.r, x.n, x.pts, x.id = uid from ranked x where x.r <= 20 or x.id = uid order by x.r limit 25;
end $$;

create function public.latest_announcement() returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select body from public.announcements order by id desc limit 1 $$;

create function public.send_message(p_body text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if (select count(*) from public.messages where user_id = auth.uid() and created_at > now() - interval '1 day') >= 3
  then raise exception 'Daily message limit reached'; end if;
  insert into public.messages(user_id, body) values (auth.uid(), btrim(p_body));
end $$;

create function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if public.is_moneyclick_admin() then raise exception 'Administrator account cannot be deleted here'; end if;
  delete from auth.users where id = auth.uid();
end $$;

create function public.admin_overview(p_search text default '') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  return jsonb_build_object(
    'players', (select count(*) from public.profiles),
    'approved', (select count(*) from public.profiles where approval_status = 'approved'),
    'clicks', (select coalesce(sum(total_clicks), 0) from public.player_stats),
    'active_today', (select count(distinct user_id) from public.point_events where created_at >= date_trunc('day', now(), 'UTC')),
    'list', (select coalesce(jsonb_agg(x), '[]') from (
        select p.id, concat_ws(' ', p.first_name, p.last_name) as name, p.nickname, u.email, p.approval_status as status
        from public.profiles p join auth.users u on u.id = p.id
        where p.approval_status <> 'pending' and (coalesce(p_search, '') = ''
          or strpos(lower(concat_ws(' ', p.first_name, p.last_name, p.nickname, u.email)), lower(p_search)) > 0)
        order by p.created_at desc limit 20) x),
    'messages', (select coalesce(jsonb_agg(x), '[]') from (
        select m.body, u.email, m.created_at from public.messages m join auth.users u on u.id = m.user_id
        order by m.id desc limit 20) x),
    'log', (select coalesce(jsonb_agg(x), '[]') from (select action, created_at from public.admin_log order by id desc limit 15) x));
end $$;

create function public.admin_announce(p_body text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not public.is_moneyclick_admin() then raise exception 'Admin access required'; end if;
  insert into public.announcements(body) values (btrim(p_body));
  insert into public.admin_log(admin_id, action) values (auth.uid(), 'Annonce publiée');
end $$;

create function public.log_review() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into public.admin_log(admin_id, action)
  values (auth.uid(), 'Compte ' || left(new.id::text, 8) || ' : ' || new.approval_status);
  return new;
end $$;
create trigger log_review after update of approval_status on public.profiles
for each row when (old.approval_status is distinct from new.approval_status) execute function public.log_review();

revoke execute on function public.require_approved(), public.log_review(), public.period_missions(), public.claim_period_mission(text),
  public.leaderboard_by(text), public.latest_announcement(), public.send_message(text), public.delete_my_account(),
  public.admin_overview(text), public.admin_announce(text) from public, anon, authenticated;
grant execute on function public.period_missions(), public.claim_period_mission(text), public.leaderboard_by(text),
  public.latest_announcement(), public.send_message(text), public.delete_my_account(),
  public.admin_overview(text), public.admin_announce(text) to authenticated;
