-- 대시보드에서 추가돼 마이그레이션에 없던 enum 값 기록 (기존 DB에서는 no-op)
alter type public.food_category add value if not exists 'not_food';

-- 아이디로 로그인: Supabase Auth는 이메일 로그인만 지원하므로 아이디 -> 이메일 변환
-- 주의: anon도 호출 가능해서 아이디만 알면 이메일 조회 가능 (실사용자 없는 과제용이라 허용)
create or replace function public.email_for_username(p_username text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select u.email
  from auth.users u
  join public.profiles p on p.id = u.id
  where p.username = p_username;
$$;

revoke execute on function public.email_for_username(text) from public;
grant execute on function public.email_for_username(text) to anon, authenticated;
