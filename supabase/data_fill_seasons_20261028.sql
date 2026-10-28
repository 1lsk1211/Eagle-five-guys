-- 제철 월이 없는 품목을 같은 큰 분류(main_name) 품목들의 제철로 채웁니다.
-- 그룹 안에서 절반 이상이 가진 달을 제철로, 절반 이상이 peak로 표시한 달을 peak로 씁니다.
-- 절반을 넘는 달이 없으면 가장 많이 겹치는 달을 씁니다.
-- 채운 행은 is_estimated = true입니다. 되돌리기: delete from food_seasons where is_estimated;

begin;
alter table food_seasons add column if not exists is_estimated boolean not null default false;

with has as (select f.id, f.main_name from foods f where exists (select 1 from food_seasons s where s.food_id = f.id)),
gsize as (select main_name, count(*) n from has group by 1),
freq as (select h.main_name, s.month, count(*) c, count(*) filter (where s.is_peak) pc
         from has h join food_seasons s on s.food_id = h.id group by 1, 2),
pick as (select fr.main_name, fr.month, fr.pc * 2 >= g.n is_peak
         from freq fr join gsize g using (main_name)
         where fr.c * 2 >= g.n
            or (not exists (select 1 from freq x where x.main_name = fr.main_name and x.c * 2 >= g.n)
                and fr.c = (select max(c) from freq x where x.main_name = fr.main_name))),
missing as (select f.id, f.main_name from foods f where not exists (select 1 from food_seasons s where s.food_id = f.id))
insert into food_seasons (food_id, month, is_peak, is_estimated)
select m.id, p.month, p.is_peak, true
from missing m join pick p using (main_name);
commit;

select count(*) filter (where is_estimated) estimated_rows,
       count(distinct food_id) filter (where is_estimated) estimated_foods
from food_seasons;
