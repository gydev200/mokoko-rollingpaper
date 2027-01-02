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
create or replace function public.invite_info(p_invite_code text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare m public.members%rowtype;
begin
  select * into m from public.members where invite_hash = private.code_hash(p_invite_code);
  if not found then return private.fail('invalid_invite'); end if;
  return private.ok(jsonb_build_object('name', m.name, 'has_pin', m.pin_hash is not null));
end $$;

create or replace function public.set_pin(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
begin
  if p_pin is null or p_pin !~ '^[0-9]{4}$' then return private.fail('invalid_pin_format'); end if;
  update public.members set pin_hash = crypt(p_pin, gen_salt('bf')), fail_count = 0, locked_until = null
  where invite_hash = private.code_hash(p_invite_code) and pin_hash is null;
  if found then return private.ok('null'::jsonb); end if;
  if exists (select 1 from public.members where invite_hash = private.code_hash(p_invite_code)) then
    return private.fail('pin_already_set');
  end if;
  return private.fail('invalid_invite');
end $$;

create or replace function public.login(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record; m public.members%rowtype;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  select * into m from public.members where id = a.member_id;
  return private.ok(jsonb_build_object(
    'name', m.name, 'is_admin', m.is_admin,
    'revealed', private.revealed(), 'reveal_at', private.setting_time('reveal_at'),
    'writable', private.writable(), 'write_close_at', private.setting_time('write_close_at')));
end $$;

revoke execute on function public.invite_info(text), public.set_pin(text, text), public.login(text, text) from public, anon, authenticated;
grant execute on function public.invite_info(text), public.set_pin(text, text), public.login(text, text) to anon;
drop function if exists public.send_letter(text, text, uuid, text, text, text);
drop function if exists public.send_letter(text, text, uuid, text, text);

create or replace function private.flag_terms(p_body text) returns text[] language sql stable
set search_path = public
as $$
  select coalesce(array_agg(word order by word), '{}') from public.bad_words
  where btrim(word) <> '' and strpos(lower(p_body), lower(word)) > 0
$$;

create or replace function private.clean_body(p_body text) returns text language sql immutable
as $$ select btrim(coalesce(p_body, ''), E' \t\n\r　') $$;

create or replace function private.body_problem(p_body text) returns text language sql immutable
as $$ select case when p_body = '' then 'empty' when char_length(p_body) > 500 then 'too_long' end $$;

create or replace function public.send_letter(p_invite_code text, p_pin text, p_to uuid, p_body text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record; v_body text := private.clean_body(p_body); v_terms text[]; v_id uuid;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.writable() then return private.fail('closed'); end if;
  if p_to = a.member_id then return private.fail('forbidden'); end if;
  if p_to is not null and not exists (select 1 from public.members where id = p_to) then return private.fail('not_found'); end if;
  if private.body_problem(v_body) is not null then return private.fail(private.body_problem(v_body)); end if;
  v_terms := private.flag_terms(v_body);
  insert into public.letters(from_member, to_member, body, flagged_terms, review_state)
  values (a.member_id, p_to, v_body, v_terms, case when cardinality(v_terms) > 0 then 'pending' else 'none' end)
  returning id into v_id;
  return private.ok(jsonb_build_object('id', v_id));
end $$;

create or replace function public.update_letter(p_invite_code text, p_pin text, p_letter_id uuid, p_body text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record; v_body text := private.clean_body(p_body); v_terms text[];
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.writable() then return private.fail('closed'); end if;
  if not exists (select 1 from public.letters where id = p_letter_id) then return private.fail('not_found'); end if;
  if not exists (select 1 from public.letters where id = p_letter_id and from_member = a.member_id) then return private.fail('forbidden'); end if;
  if private.body_problem(v_body) is not null then return private.fail(private.body_problem(v_body)); end if;
  v_terms := private.flag_terms(v_body);
  update public.letters set body = v_body, flagged_terms = v_terms,
    review_state = case when cardinality(v_terms) > 0 then 'pending' else 'none' end, updated_at = now()
  where id = p_letter_id;
  return private.ok('null'::jsonb);
end $$;

create or replace function public.delete_letter(p_invite_code text, p_pin text, p_letter_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.writable() then return private.fail('closed'); end if;
  if not exists (select 1 from public.letters where id = p_letter_id) then return private.fail('not_found'); end if;
  delete from public.letters where id = p_letter_id and from_member = a.member_id;
  if not found then return private.fail('forbidden'); end if;
  return private.ok('null'::jsonb);
end $$;

create or replace function public.list_recipients(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'aliases', aliases) order by name), '[]')
    from public.members where id <> a.member_id));
end $$;

create or replace function public.public_stats(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok(jsonb_build_object('total', (select count(*) from public.letters where review_state in ('none','kept'))));
end $$;

revoke execute on all functions in schema private from public, anon, authenticated;
revoke execute on function public.send_letter(text,text,uuid,text), public.update_letter(text,text,uuid,text),
  public.delete_letter(text,text,uuid), public.list_recipients(text,text), public.public_stats(text,text) from public, anon, authenticated;
grant execute on function public.send_letter(text,text,uuid,text), public.update_letter(text,text,uuid,text),
  public.delete_letter(text,text,uuid), public.list_recipients(text,text), public.public_stats(text,text) to anon;
create or replace function public.my_sent(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'to_member', l.to_member, 'to_name', m.name, 'body', l.body, 'created_at', l.created_at,
      'status', case l.review_state when 'pending' then 'checking' when 'hidden' then 'not_delivered' else 'delivered' end
    ) order by l.created_at desc), '[]')
    from public.letters l left join public.members m on m.id = l.to_member where l.from_member = a.member_id));
end $$;

create or replace function public.my_inbox_count(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok(jsonb_build_object('revealed', private.revealed(), 'total',
    (select count(*) from public.letters where (to_member = a.member_id or to_member is null) and review_state in ('none','kept'))));
end $$;

create or replace function public.my_inbox(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.revealed() then return private.fail('not_revealed'); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'from_name', m.name, 'body', l.body, 'created_at', l.created_at, 'to_all', l.to_member is null
    ) order by l.created_at desc), '[]')
    from public.letters l join public.members m on m.id = l.from_member
    where (l.to_member = a.member_id or l.to_member is null) and l.review_state in ('none','kept')));
end $$;

revoke execute on function public.my_sent(text,text), public.my_inbox_count(text,text), public.my_inbox(text,text) from public, anon, authenticated;
grant execute on function public.my_sent(text,text), public.my_inbox_count(text,text), public.my_inbox(text,text) to anon;
-- 카드 디자인 선택. 이미 setup.sql(0001~0004)을 실행한 DB에는 이 파일만 실행한다.
alter table public.letters add column if not exists design text not null default 'snow'
  check (design in ('snow','stars','snowman','wish','lantern','sunrise'));

drop function if exists public.send_letter(text, text, uuid, text, text, text);
drop function if exists public.send_letter(text, text, uuid, text);

create or replace function public.send_letter(p_invite_code text, p_pin text, p_to uuid, p_body text, p_design text default 'snow') returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record; v_body text := private.clean_body(p_body); v_terms text[]; v_id uuid;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.writable() then return private.fail('closed'); end if;
  if p_to = a.member_id then return private.fail('forbidden'); end if;
  if p_to is not null and not exists (select 1 from public.members where id = p_to) then return private.fail('not_found'); end if;
  if private.body_problem(v_body) is not null then return private.fail(private.body_problem(v_body)); end if;
  v_terms := private.flag_terms(v_body);
  insert into public.letters(from_member, to_member, body, flagged_terms, review_state, design)
  values (a.member_id, p_to, v_body, v_terms, case when cardinality(v_terms) > 0 then 'pending' else 'none' end,
    case when p_design in ('snow','stars','snowman','wish','lantern','sunrise') then p_design else 'snow' end)
  returning id into v_id;
  return private.ok(jsonb_build_object('id', v_id));
end $$;

create or replace function public.my_sent(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'to_member', l.to_member, 'to_name', m.name, 'body', l.body, 'created_at', l.created_at, 'design', l.design,
      'status', case l.review_state when 'pending' then 'checking' when 'hidden' then 'not_delivered' else 'delivered' end
    ) order by l.created_at desc), '[]')
    from public.letters l left join public.members m on m.id = l.to_member where l.from_member = a.member_id));
end $$;

create or replace function public.my_inbox(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.revealed() then return private.fail('not_revealed'); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'from_name', m.name, 'body', l.body, 'created_at', l.created_at, 'to_all', l.to_member is null, 'design', l.design
    ) order by l.created_at desc), '[]')
    from public.letters l join public.members m on m.id = l.from_member
    where (l.to_member = a.member_id or l.to_member is null) and l.review_state in ('none','kept')));
end $$;

revoke execute on function public.send_letter(text,text,uuid,text,text) from public, anon, authenticated;
grant execute on function public.send_letter(text,text,uuid,text,text) to anon;
-- 편지에 작은 사진 첨부. 0005 다음에 실행한다.
-- 사진은 화면에서 줄인 JPEG를 문자열로 저장해, 편지와 같은 권한 확인을 거쳐서만 내려간다.
alter table public.letters add column if not exists photo text;

drop function if exists public.send_letter(text, text, uuid, text, text);

create or replace function public.send_letter(p_invite_code text, p_pin text, p_to uuid, p_body text, p_design text default 'snow', p_photo text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record; v_body text := private.clean_body(p_body); v_terms text[]; v_id uuid;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.writable() then return private.fail('closed'); end if;
  if p_to = a.member_id then return private.fail('forbidden'); end if;
  if p_to is not null and not exists (select 1 from public.members where id = p_to) then return private.fail('not_found'); end if;
  if private.body_problem(v_body) is not null then return private.fail(private.body_problem(v_body)); end if;
  if p_photo is not null and (length(p_photo) > 200000 or p_photo !~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+=*$') then
    return private.fail('bad_photo');
  end if;
  v_terms := private.flag_terms(v_body);
  insert into public.letters(from_member, to_member, body, flagged_terms, review_state, design, photo)
  values (a.member_id, p_to, v_body, v_terms, case when cardinality(v_terms) > 0 then 'pending' else 'none' end,
    case when p_design in ('snow','stars','snowman','wish','lantern','sunrise') then p_design else 'snow' end,
    p_photo)
  returning id into v_id;
  return private.ok(jsonb_build_object('id', v_id));
end $$;

create or replace function public.my_sent(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'to_member', l.to_member, 'to_name', m.name, 'body', l.body, 'created_at', l.created_at, 'design', l.design, 'photo', l.photo,
      'status', case l.review_state when 'pending' then 'checking' when 'hidden' then 'not_delivered' else 'delivered' end
    ) order by l.created_at desc), '[]')
    from public.letters l left join public.members m on m.id = l.to_member where l.from_member = a.member_id));
end $$;

create or replace function public.my_inbox(p_invite_code text, p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions, private
as $$
declare a record;
begin
  select * into a from private.authenticate(p_invite_code, p_pin);
  if a.err is not null then return private.fail(a.err); end if;
  if not private.revealed() then return private.fail('not_revealed'); end if;
  return private.ok((select coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id, 'from_name', m.name, 'body', l.body, 'created_at', l.created_at, 'to_all', l.to_member is null, 'design', l.design, 'photo', l.photo
    ) order by l.created_at desc), '[]')
    from public.letters l join public.members m on m.id = l.from_member
    where (l.to_member = a.member_id or l.to_member is null) and l.review_state in ('none','kept')));
end $$;

revoke execute on function public.send_letter(text,text,uuid,text,text,text) from public, anon, authenticated;
grant execute on function public.send_letter(text,text,uuid,text,text,text) to anon;
