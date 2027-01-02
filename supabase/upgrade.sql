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

-- 새 일정: 작성 마감 2027-01-10(일) 22:00, 공개 2027-01-11(월) 09:00 KST
update public.settings set value = '2027-01-10T22:00:00+09:00' where key = 'write_close_at';
update public.settings set value = '2027-01-11T09:00:00+09:00' where key = 'reveal_at';
