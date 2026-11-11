-- 숨김 처리(foods.is_visible = false)를 앱 필터가 아니라 DB(RLS)에서 강제합니다.
-- 전에는 API를 직접 부르면 숨긴 품목도 보였고, 앱(= true)과 get_seasonal_foods(is not false)의
-- NULL 처리 기준도 달랐음. NULL을 없애고 기준을 is_visible 하나로 맞춥니다.
-- 대시보드/SQL Editor(postgres 권한)에서는 숨긴 품목도 그대로 보입니다.
update public.foods set is_visible = true where is_visible is null;
alter table public.foods alter column is_visible set not null;

drop policy if exists "public read foods" on public.foods;
create policy "public read foods" on public.foods
  for select using (is_visible);

create or replace function public.get_seasonal_foods(
  p_month smallint default extract(month from (now() at time zone 'Asia/Seoul'))::smallint
)
returns table (
  id bigint,
  name text,
  category public.food_category,
  is_peak boolean,
  group_id bigint,
  group_name text
)
language sql
stable
set search_path = ''
as $$
  select f.id, f.name, f.category, s.is_peak, g.id, g.name
  from public.foods f
  join public.food_seasons s on s.food_id = f.id
  join public.food_groups g on g.id = f.group_id
  where s.month = p_month
    and f.is_visible
  order by s.is_peak desc, g.name, f.name;
$$;
