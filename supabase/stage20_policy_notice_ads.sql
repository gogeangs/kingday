-- 왕이 되는 그날까지 · 개인정보처리방침·이용약관 변경 공지 (2026-12-07 공지, 2026-12-14 시행)
-- 모든 영주에게 공지 우편을 한 통씩 보내요. 보상은 없어요. 여러 번 실행해도 한 사람에게 한 통만 가요.
insert into public.mails (user_id, kind, title, body, reward, tag, expires_at)
select id, 'notice',
  '개인정보처리방침·이용약관 변경 안내',
  '영주님, 앱에 「광고 보고 보상 받기」(보상형 광고)가 다시 생겨요. 이에 맞춰 개인정보처리방침과 이용약관을 바꿉니다.' || chr(10) || chr(10) ||
  '· 광고는 영주님이 버튼을 눌렀을 때만 나와요. 억지로 보여 주는 광고는 없고, 광고를 보지 않아도 게임을 하는 데 지장이 없어요. 지금 받는 보상은 줄어들지 않아요.' || chr(10) ||
  '· 개인정보처리방침: 광고를 볼 때 광고 업체(Google AdMob)가 기기의 광고 식별자(안드로이드 광고 ID, 아이폰은 추적을 허용한 경우의 IDFA)를 처리할 수 있다는 내용과 끄는 방법을 넣어요. 회사 서버에 새로 저장하는 정보는 없어요.' || chr(10) ||
  '· 이용약관: 보상형 광고 조항(광고를 끝까지 봐야 보상, 광고 조작 금지)을 넣어요.' || chr(10) ||
  '· 웹 버전이 12월 6일에 끝나서 「웹」 관련 문구도 뺍니다.' || chr(10) ||
  '· 시행일: 2026년 12월 14일' || chr(10) ||
  '· 전문: https://gogeangs.github.io/kingday/privacy.html · https://gogeangs.github.io/kingday/terms.html' || chr(10) || chr(10) ||
  '궁금한 점은 게임 안 「⚙ 설정 → 문의하기」로 알려 주세요.',
  '{}'::jsonb, 'notice:policy-20261214', now() + interval '30 days'
from public.profiles
on conflict (user_id, tag) where tag is not null do nothing;

-- 확인: 보낸 공지 수
select count(*) as 보낸_공지 from public.mails where tag = 'notice:policy-20261214';
