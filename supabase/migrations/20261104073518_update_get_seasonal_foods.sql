-- 반환 컬럼이 바뀌므로 create or replace 불가 -> drop 후 재생성
drop function if exists public.get_seasonal_foods(smallint);

create function public.get_seasonal_foods(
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
    and f.is_visible is not false
  order by s.is_peak desc, g.name, f.name;
$$;

grant execute on function public.get_seasonal_foods(smallint) to anon, authenticated;
