-- 회원 탈퇴: 로그인한 본인 계정을 지움 (앱 MY > 회원 탈퇴)
-- 앱(anon/로그인 키)은 auth.users를 직접 못 지워서, 본인 것만 지우는 함수를 둠.
-- auth.users를 지우면 profiles·user_body는 on delete cascade로 같이 지워짐.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
