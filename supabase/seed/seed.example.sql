-- seed.local.sql로 복사해서 채운 뒤 Supabase SQL Editor에서 위에서부터 차례로 실행. 채운 파일은 커밋 금지.

-- 1) 길드원 (대표 닉네임, 부캐). 본인(운영자)도 넣는다.
insert into members(name, aliases) values
  ('대표닉네임1', '부캐1, 부캐2'),
  ('대표닉네임2', null);

-- 2) 걸러낼 단어
insert into bad_words(word) values ('단어1'), ('단어2') on conflict do nothing;

-- 3) 운영자 지정과 관리자 비밀값(12자 이상)
update members set is_admin = true where name = '<운영자 닉네임>';
insert into settings(key, value)
values ('admin_secret_hash', extensions.crypt('<12자 이상 비밀값>', extensions.gen_salt('bf')))
on conflict (key) do update set value = excluded.value;

-- 4) 초대 링크 발급. 결과는 이때 한 번만 보이므로 바로 따로 저장한다.
select name, 'https://<배포 주소>/?c=' || private.issue_invite(id) as link
from members where invite_hash is null order by name;
