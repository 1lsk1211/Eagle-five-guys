-- auth.users 트리거 전용 함수: RPC로 호출 못 하게 막음 (트리거 발동에는 영향 없음)
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- search_path 고정
alter function public.set_updated_at() set search_path = '';
