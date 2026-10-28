-- 이미지 품질이 낮아 앱에서 이미지를 쓰지 않기로 해 foods.image_url을 지웁니다.
-- get_seasonal_foods가 image_url을 돌려주고 있어 반환 형식을 바꿔 다시 만듭니다
-- (SQL 함수 본문은 의존성 추적이 안 돼서 컬럼만 지우면 호출할 때 에러가 납니다).
drop function if exists public.get_seasonal_foods(smallint);
alter table foods drop column if exists image_url;

create function public.get_seasonal_foods(
  p_month smallint default (extract(month from (now() at time zone 'Asia/Seoul')))::smallint
)
returns table (id bigint, name text, category food_category, is_peak boolean)
language sql
stable
as $$
  select f.id, f.name, f.category, s.is_peak
  from foods f
  join food_seasons s on s.food_id = f.id
  where s.month = p_month
  order by s.is_peak desc, f.name;
$$;

grant execute on function public.get_seasonal_foods(smallint) to anon, authenticated;
