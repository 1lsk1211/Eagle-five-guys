-- 제철 데이터 버전 숫자. 앱은 이 숫자 하나만 확인하고, 저장본과 다를 때만 전체를 다시 받습니다.
-- foods·food_seasons·food_regions·food_groups·regions 중 하나라도 바뀌면(대시보드, SQL 모두)
-- 트리거가 1씩 올립니다. 숨김 처리(is_visible) 변경도 foods 수정이라 같이 반영됩니다.

create table public.food_data_version (
  id         boolean primary key default true check (id),  -- 항상 한 행만
  version    bigint not null default 1,
  updated_at timestamptz not null default now()
);

insert into public.food_data_version (id) values (true);

alter table public.food_data_version enable row level security;

create policy "public read food data version" on public.food_data_version
  for select to anon, authenticated using (true);

-- 앱은 읽기만 (값은 트리거만 바꿈)
revoke all on table public.food_data_version from anon, authenticated;
grant select on table public.food_data_version to anon, authenticated;

-- 문장 단위 트리거라 1000행을 한 번에 고쳐도 한 번만 올라갑니다.
create function public.bump_food_data_version() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.food_data_version
     set version = version + 1, updated_at = now()
   where id;
  return null;
end;
$$;

-- 트리거로만 실행됨. API(rpc)로 직접 부르지 못하게 막음
revoke execute on function public.bump_food_data_version() from public, anon, authenticated;

create trigger foods_bump_version
  after insert or update or delete or truncate on public.foods
  for each statement execute function public.bump_food_data_version();
create trigger food_seasons_bump_version
  after insert or update or delete or truncate on public.food_seasons
  for each statement execute function public.bump_food_data_version();
create trigger food_regions_bump_version
  after insert or update or delete or truncate on public.food_regions
  for each statement execute function public.bump_food_data_version();
create trigger food_groups_bump_version
  after insert or update or delete or truncate on public.food_groups
  for each statement execute function public.bump_food_data_version();
create trigger regions_bump_version
  after insert or update or delete or truncate on public.regions
  for each statement execute function public.bump_food_data_version();
