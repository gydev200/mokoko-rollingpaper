# 모코코 연말 롤링페이퍼

작성 마감 2027-01-10(일) 22:00, 공개 2027-01-11(월) 09:00 (KST). 값은 `settings` 테이블에 있다.
이미 예전 `setup.sql`을 실행한 DB는 `supabase/upgrade.sql`을 한 번 실행한다.

## 오픈 순서
1. Supabase 프로젝트 만들기 (Seoul).
2. SQL Editor에 `supabase/setup.sql` 전체를 붙여 넣고 실행.
3. `supabase/seed/seed.example.sql`의 1~3번을 채워 실행.
4. 이 폴더를 배포한다.
   - GitHub 저장소를 Vercel에서 Import, 또는 이 폴더에서 `npx vercel`
   - Vercel 환경변수: `VITE_SUPABASE_URL`(Project URL), `VITE_SUPABASE_ANON_KEY`(publishable 또는 anon 키). `service_role`/secret 키는 절대 넣지 않는다.
   - 환경변수를 넣은 뒤 다시 배포 (`npx vercel --prod`)
5. seed의 4번을 배포 주소로 바꿔 실행하고 링크를 저장.
6. 내 링크로 확인: PIN 설정 → 쓰기 → 수정 → 삭제 → 틀린 PIN 5번 후 잠금. 휴대폰 카톡 인앱 브라우저에서도 확인.
7. DM으로 링크 전달.

확인용 편지는 지우고, 잠긴 계정은 `update members set fail_count = 0, locked_until = null where name = '<이름>';`

## 로컬 실행
`.env.example`을 `.env.local`로 복사해 채우고 `npm install && npm run dev`. 테스트는 `npm test`.

## 운영
- `supabase/maintenance/admin_queries.sql`: 운영자 화면 대신 쓰는 조회
- `supabase/maintenance/schedule_retention.sql`: 자동 삭제 예약
- `supabase/tests/rpc.test.sql`: 테스트용 DB 전용. 실제 DB에서는 실행하지 않는다.
