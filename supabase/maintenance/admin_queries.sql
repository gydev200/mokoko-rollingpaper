-- 필요한 문장만 골라 SQL Editor에서 실행

-- 사람별 가입 여부와 받은 개인 편지 수
select m.name, m.pin_hash is not null as joined, count(l.id) as received
from members m
left join letters l on l.to_member = m.id and l.review_state in ('none','kept')
group by m.id order by received, m.name;

-- 검토 대기 편지 (본문 대신 걸린 단어만 확인)
select id, flagged_terms from letters where review_state = 'pending';
-- 전달: 'kept', 숨김: 'hidden'
update letters set review_state = 'kept' where id = '<편지 id>';

-- 링크 분실·비밀번호 초기화: 두 문장을 함께 실행
update members set pin_hash = null, fail_count = 0, locked_until = null where name = '<이름>';
select 'https://<배포 주소>/?c=' || private.issue_invite(id) from members where name = '<이름>';

-- 작성 마감 / 공개 시각 확인
select * from settings where key in ('write_close_at', 'reveal_at');
