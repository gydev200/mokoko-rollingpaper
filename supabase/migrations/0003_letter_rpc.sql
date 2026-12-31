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
