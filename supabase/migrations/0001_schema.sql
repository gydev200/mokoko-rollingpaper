create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- 새 함수는 명시적으로 허용하기 전까지 아무도 실행할 수 없다.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon, authenticated;

create table if not exists public.members (
  id uuid primary key default gen_random_uuid(),
  name text unique not null,
  aliases text,
  pin_hash text,
  invite_hash bytea unique,
  fail_count int not null default 0,
  locked_until timestamptz,
  admin_fail_count int not null default 0,
  admin_locked_until timestamptz,
  is_admin boolean not null default false
);
create table if not exists public.letters (
  id uuid primary key default gen_random_uuid(),
  from_member uuid not null references public.members(id),
  to_member uuid references public.members(id),
  body text not null,
  flagged_terms text[] not null default '{}',
  review_state text not null default 'none' check (review_state in ('none','pending','kept','hidden')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.settings (key text primary key, value text not null);
create table if not exists public.bad_words (word text primary key);

alter table public.members enable row level security;
alter table public.letters enable row level security;
alter table public.settings enable row level security;
alter table public.bad_words enable row level security;
revoke all on public.members, public.letters, public.settings, public.bad_words from public, anon, authenticated;

insert into public.settings(key, value) values
  ('reveal_at', '2027-01-11T09:00:00+09:00'),
  ('write_close_at', '2027-01-10T22:00:00+09:00')
on conflict (key) do nothing;

create or replace function private.ok(data jsonb) returns jsonb language sql immutable
as $$ select jsonb_build_object('ok', true, 'data', data) $$;
create or replace function private.fail(code text) returns jsonb language sql immutable
as $$ select jsonb_build_object('ok', false, 'code', code) $$;

create or replace function private.setting_time(p_key text) returns timestamptz language sql stable
set search_path = public
as $$ select value::timestamptz from public.settings where key = p_key $$;
create or replace function private.revealed() returns boolean language sql stable
as $$ select coalesce(now() >= private.setting_time('reveal_at'), false) $$;
create or replace function private.writable() returns boolean language sql stable
as $$ select coalesce(now() < private.setting_time('write_close_at'), false) $$;

create or replace function private.code_hash(p_code text) returns bytea language sql immutable
set search_path = public, extensions
as $$ select digest(upper(btrim(p_code)), 'sha256') $$;

-- 초대코드 + PIN 확인. 멤버 행을 잠가 동시 요청이 5회 제한을 넘지 못하게 한다.
-- 예외를 던지지 않는다(던지면 실패 횟수 기록이 취소된다).
create or replace function private.authenticate(p_invite_code text, p_pin text, out member_id uuid, out err text)
language plpgsql set search_path = public, extensions, private
as $$
declare m public.members%rowtype;
begin
  select * into m from public.members where invite_hash = private.code_hash(p_invite_code) for update;
  if not found or m.pin_hash is null then err := 'invalid_pin'; return; end if;
  if m.locked_until > now() then err := 'locked'; return; end if;
  if p_pin is null or crypt(p_pin, m.pin_hash) is distinct from m.pin_hash then
    update public.members set
      fail_count = case when fail_count >= 4 then 0 else fail_count + 1 end,
      locked_until = case when fail_count >= 4 then now() + interval '10 minutes' else null end
    where id = m.id;
    err := 'invalid_pin'; return;
  end if;
  update public.members set fail_count = 0, locked_until = null where id = m.id;
  member_id := m.id;
end $$;

create or replace function private.new_invite_code() returns text language plpgsql
set search_path = public, extensions
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text := '';
  b int;
begin
  while length(code) < 10 loop
    b := get_byte(gen_random_bytes(1), 0);
    if b < 248 then code := code || substr(alphabet, (b % 31) + 1, 1); end if;
  end loop;
  return code;
end $$;

create or replace function private.issue_invite(p_target uuid) returns text language plpgsql
set search_path = public, private
as $$
declare code text := private.new_invite_code();
begin
  update public.members set invite_hash = private.code_hash(code) where id = p_target;
  if not found then raise exception 'member not found'; end if;
  return code;
end $$;

revoke execute on all functions in schema private from public, anon, authenticated;
