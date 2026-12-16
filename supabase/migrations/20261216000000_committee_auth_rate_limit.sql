-- Puja Committee: persistent rate limiting for committee-auth.
-- Run this migration once before deploying the matching Edge Function.
begin;

create table if not exists public.committee_auth_rate_limits (
  key_hash text primary key check (length(key_hash) = 64),
  window_started_at timestamptz not null,
  attempt_count integer not null default 0 check (attempt_count >= 0),
  blocked_until timestamptz,
  updated_at timestamptz not null default now()
);

alter table public.committee_auth_rate_limits enable row level security;
revoke all on table public.committee_auth_rate_limits from public, anon, authenticated;
grant select, insert, update, delete on table public.committee_auth_rate_limits to service_role;

create or replace function public.consume_committee_auth_attempt(
  p_key_hash text,
  p_limit integer,
  p_window_seconds integer,
  p_block_seconds integer
)
returns boolean
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_now timestamptz := clock_timestamp();
  v_row public.committee_auth_rate_limits%rowtype;
begin
  if p_key_hash is null or length(p_key_hash) <> 64
     or p_limit < 1 or p_limit > 100
     or p_window_seconds < 1 or p_block_seconds < 1 then
    raise exception 'Invalid rate limit parameters';
  end if;

  insert into public.committee_auth_rate_limits
    (key_hash, window_started_at, attempt_count, updated_at)
  values (p_key_hash, v_now, 0, v_now)
  on conflict (key_hash) do nothing;

  select * into v_row
  from public.committee_auth_rate_limits
  where key_hash = p_key_hash
  for update;

  if v_row.blocked_until is not null and v_row.blocked_until > v_now then
    return false;
  end if;

  if v_row.window_started_at + make_interval(secs => p_window_seconds) <= v_now then
    update public.committee_auth_rate_limits
    set window_started_at = v_now,
        attempt_count = 1,
        blocked_until = null,
        updated_at = v_now
    where key_hash = p_key_hash;
    return true;
  end if;

  if v_row.attempt_count >= p_limit then
    update public.committee_auth_rate_limits
    set blocked_until = v_now + make_interval(secs => p_block_seconds),
        updated_at = v_now
    where key_hash = p_key_hash;
    return false;
  end if;

  update public.committee_auth_rate_limits
  set attempt_count = attempt_count + 1,
      updated_at = v_now
  where key_hash = p_key_hash;

  -- Opportunistic cleanup keeps expired limiter keys from accumulating forever.
  if random() < 0.01 then
    delete from public.committee_auth_rate_limits
    where updated_at < v_now - interval '2 days';
  end if;

  return true;
end;
$function$;

revoke all on function public.consume_committee_auth_attempt(text, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.consume_committee_auth_attempt(text, integer, integer, integer)
  to service_role;

commit;
