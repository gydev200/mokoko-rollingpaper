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
