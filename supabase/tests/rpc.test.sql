-- 로컬 또는 staging 전용. 모든 변경은 rollback 된다.
begin;
delete from letters; delete from members; delete from bad_words;
update settings set value = (now() + interval '1 day')::text where key = 'write_close_at';
update settings set value = (now() + interval '2 days')::text where key = 'reveal_at';
insert into members(name) values ('T-A'), ('T-B'), ('T-C'), ('T-NOPIN');
insert into bad_words values ('테스트욕');
create temp table fx as select name, id, private.issue_invite(id) as code from members;
grant select on fx to anon;

do $$
declare
  a text; b text; c text; n text; a_id uuid; b_id uuid; c_id uuid; r jsonb; lid uuid;
begin
  select code, id into a, a_id from fx where name='T-A';
  select code, id into b, b_id from fx where name='T-B';
  select code, id into c, c_id from fx where name='T-C';
  select code into n from fx where name='T-NOPIN';

  assert length(a) = 10, 'invite length';
  assert invite_info('nope')->>'code' = 'invalid_invite';
  assert (invite_info(lower(a))->'data'->>'has_pin')::boolean = false, 'lowercase code accepted';
  assert set_pin(a, '12ab')->>'code' = 'invalid_pin_format';
  assert set_pin(a, null)->>'code' = 'invalid_pin_format';
  assert (set_pin(a, '1234')->>'ok')::boolean;
  assert set_pin(a, '9999')->>'code' = 'pin_already_set';
  perform set_pin(b, '1234'); perform set_pin(c, '1234');
  assert login(n, '1234')->>'code' = 'invalid_pin';
  assert login(a, null)->>'code' = 'invalid_pin', 'null pin must not pass';
  assert (login(a, '1234')->>'ok')::boolean;
  assert login(b_id::text, '1234')->>'code' = 'invalid_pin', 'member id is not a credential';

  r := send_letter(a, '1234', b_id, E'  안녕\n  ');
  assert (r->>'ok')::boolean, r::text; lid := (r->'data'->>'id')::uuid;
  assert (select body = '안녕' and from_member = a_id and review_state = 'none' from letters where id = lid);
  assert (send_letter(a,'1234',null, repeat('가',500))->>'ok')::boolean;
  assert (send_letter(a,'1234',b_id, repeat('😀',500))->>'ok')::boolean;
  assert send_letter(a,'1234',b_id, repeat('가',501))->>'code' = 'too_long';
  assert send_letter(a,'1234',b_id, E'  \n ')->>'code' = 'empty';
  assert send_letter(a,'1234',a_id, '나에게')->>'code' = 'forbidden';
  assert send_letter(a,'1234',gen_random_uuid(), 'x')->>'code' = 'not_found';
  assert jsonb_array_length(list_recipients(a,'1234')->'data') = 3;

  assert (select design = 'snow' from letters where id = lid);
  r := send_letter(a,'1234',c_id,'카드','stars');
  assert (select design = 'stars' from letters where id = (r->'data'->>'id')::uuid);
  r := send_letter(a,'1234',c_id,'카드2','<script>');
  assert (select design = 'snow' from letters where id = (r->'data'->>'id')::uuid);
  r := send_letter(a,'1234',c_id,'사진','snow','data:image/jpeg;base64,AAAA');
  assert (select photo = 'data:image/jpeg;base64,AAAA' from letters where id = (r->'data'->>'id')::uuid);
  assert send_letter(a,'1234',c_id,'x','snow','https://example.com/a.jpg')->>'code' = 'bad_photo';
  assert send_letter(a,'1234',c_id,'x','snow','data:image/jpeg;base64,' || repeat('A',200000))->>'code' = 'bad_photo';
  delete from letters where to_member = c_id;

  perform update_letter(a,'1234',lid,'테스트욕 있음');
  assert (select review_state = 'pending' from letters where id = lid);
  assert (public_stats(a,'1234')->'data'->>'total')::int = 2;
  assert (my_inbox_count(b,'1234')->'data'->>'total')::int = 2, 'pending excluded';
  assert (select count(*) from jsonb_array_elements(my_sent(a,'1234')->'data') x where x->>'status'='checking') = 1;
  assert jsonb_array_length(my_sent(b,'1234')->'data') = 0;
  perform update_letter(a,'1234',lid,'다시 안녕');
  assert (select review_state = 'none' from letters where id = lid);
  assert update_letter(b,'1234',lid,'x')->>'code' = 'forbidden';
  assert delete_letter(b,'1234',lid)->>'code' = 'forbidden';

  r := my_inbox(b,'1234');
  assert r->>'code' = 'not_revealed' and r::text not like '%안녕%';

  -- 잠금: 5번 실패 후 올바른 PIN도 거부, 풀린 뒤 한 번 틀려도 바로 재잠금되지 않음
  for i in 1..5 loop assert login(c,'0000')->>'code' = 'invalid_pin'; end loop;
  assert (select locked_until > now() and fail_count = 0 from members where name='T-C');
  assert login(c,'1234')->>'code' = 'locked';
  update members set locked_until = now() - interval '1 second' where name='T-C';
  assert login(c,'0000')->>'code' = 'invalid_pin';
  assert (login(c,'1234')->>'ok')::boolean;

  update settings set value = (now() - interval '1 minute')::text where key = 'write_close_at';
  assert send_letter(a,'1234',b_id,'x')->>'code' = 'closed';
  assert update_letter(a,'1234',lid,'x')->>'code' = 'closed';
  assert delete_letter(a,'1234',lid)->>'code' = 'closed';

  update settings set value = (now() - interval '1 minute')::text where key = 'reveal_at';
  r := my_inbox(b,'1234');
  assert (r->>'ok')::boolean and jsonb_array_length(r->'data') = 3, r::text;
  assert jsonb_array_length(my_inbox(c,'1234')->'data') = 1, 'only letters to all';
end $$;

-- 익명 권한: 테이블과 내부 함수는 막히고, 허용 목록만 실행 가능
do $$
declare bad text;
begin
  select string_agg(p.proname, ',') into bad from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
  where ns.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
    and p.proname not in ('invite_info','set_pin','login','list_recipients','public_stats','send_letter',
      'update_letter','delete_letter','my_sent','my_inbox_count','my_inbox','rls_auto_enable');
  assert bad is null, 'unexpected anon functions: ' || bad;
end $$;
set local role anon;
do $$
declare q text;
begin
  foreach q in array array['select 1 from members','select 1 from letters','select 1 from settings',
    'select 1 from bad_words','select private.issue_invite(gen_random_uuid())','select private.revealed()'] loop
    begin execute q; raise exception 'anon could run: %', q;
    exception when insufficient_privilege then null; end;
  end loop;
  assert invite_info('nope')->>'code' = 'invalid_invite';
end $$;
rollback;
