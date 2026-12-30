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
