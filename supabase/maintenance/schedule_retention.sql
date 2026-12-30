-- 2027-02-01 00:00 KST에 편지 삭제. Database > Extensions에서 pg_cron을 켠 뒤 한 번 실행.
select cron.schedule('retention-delete', '0 15 31 1 *', $$
  delete from letters;
  update members set pin_hash = null, invite_hash = null;
  select cron.unschedule('retention-delete');
$$);
