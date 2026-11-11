-- 앱(anon/authenticated)에 필요한 권한만 남깁니다.
-- 지금까지는 RLS가 막고 있었지만 INSERT/DELETE/TRUNCATE 등 테이블 권한이 모두 열려 있었음.
revoke all on table public.food_groups, public.foods, public.regions,
  public.food_seasons, public.food_regions, public.profiles
  from anon, authenticated;

-- 공개 데이터는 읽기만
grant select on table public.food_groups, public.foods, public.regions,
  public.food_seasons, public.food_regions
  to anon, authenticated;

-- profiles: 아이디 중복 확인은 누구나, 수정은 로그인한 본인만(RLS)
grant select on table public.profiles to anon, authenticated;
grant update on table public.profiles to authenticated;

-- id 시퀀스는 앱에서 쓸 일이 없음 (데이터 입력은 대시보드/SQL)
revoke all on sequence public.foods_id_seq, public.food_groups_id_seq, public.regions_id_seq
  from anon, authenticated;

-- auth.uid()를 행마다 다시 계산하지 않도록 (select ...)로 감쌈 (성능 advisor 권고)
drop policy if exists "본인 프로필 수정" on public.profiles;
create policy "본인 프로필 수정" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);
