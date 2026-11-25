-- 왕이 되는 그날까지 · 앱 안에서 계정 삭제 (App Store 심사 5.1.1(v), 2026-11-25)
-- 로그인한 사람이 자기 계정을 지움. auth.users 를 지우면 profiles·saves·mails·랭킹·문의·미니게임 기록이
-- 모두 on delete cascade 로 함께 지워져요. 문의 사진 파일은 저장소 규칙상 SQL 로 못 지워서 지운 계정 번호를 남겨
-- 관리 페이지에서 정리할 수 있게 해요.
-- 여러 번 실행해도 괜찮아요.

create table if not exists public.kd_deleted_accounts (
  user_id uuid primary key,
  deleted_at timestamptz not null default now()
);
alter table public.kd_deleted_accounts enable row level security;   -- 정책 없음: 관리자(서비스 키)만 읽음

-- 'ok' · 'no_auth'(로그인 안 됨)
create or replace function public.kd_delete_account()
returns text language plpgsql security definer set search_path = public, auth as $$
declare uid uuid := auth.uid();
begin
  if uid is null then return 'no_auth'; end if;
  insert into public.kd_deleted_accounts (user_id) values (uid) on conflict (user_id) do nothing;
  delete from auth.users where id = uid;
  return 'ok';
end $$;

revoke all on function public.kd_delete_account() from public, anon;
grant execute on function public.kd_delete_account() to authenticated;

-- 확인: 함수가 생겼는지
select proname from pg_proc where proname = 'kd_delete_account';
