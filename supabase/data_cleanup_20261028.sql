-- 2026-10-28 foods/regions 데이터 정제 기록 (이미 운영 DB에 반영됨, 다시 실행하지 마세요)
-- 실행 전 데이터는 backup_20261028 스키마에 복사해 두었습니다.
--
-- 1단계: 이름 공백 정리, 메론→멜론, not_food 162행 삭제, 빈 image_url → NULL,
--        옛 시도명(강원도/전라북도/전라남도)을 새 시도명으로 통합
-- 2단계: main_name 채우기(이름이 같은 그룹은 큰 분류, 지역·브랜드가 붙은 품목은 접미사로 매칭),
--        이름만 있던 중복 행은 "지역 + 품목"으로 개명 후 같은 이름끼리 병합,
--        그룹 안 카테고리 다수결 통일(토마토·방울토마토는 vegetable)
--
-- 결과: foods 1824 → 1655행, regions 155 → 134행, 큰 분류 그룹 116개

begin;
update foods set name = regexp_replace(trim(name),'\s+',' ','g') where name <> regexp_replace(trim(name),'\s+',' ','g');
update foods set name = '멜론' where name = '메론';
delete from foods where category = 'not_food';
update foods set image_url = null where image_url is not null and image_url !~ '^https?://';
create temp table rmap on commit drop as
  with m(old,new) as (values ('강원도','강원특별자치도'),('전라북도','전북특별자치도'),('전라남도','전남광주통합특별시'))
  select o.id old_id, n.id new_id from m join regions o on o.sido=m.old join regions n on n.sido=m.new and n.sigungu=o.sigungu;
insert into food_regions(food_id, region_id)
  select fr.food_id, rm.new_id from food_regions fr join rmap rm on fr.region_id=rm.old_id
  on conflict do nothing;
delete from regions where id in (select old_id from rmap);
update regions r set sido = m.new, name = m.new || ' > ' || r.sigungu
  from (values ('강원도','강원특별자치도'),('전라북도','전북특별자치도'),('전라남도','전남광주통합특별시')) m(old,new)
  where r.sido = m.old;
commit;

begin;
alter table foods add column if not exists main_name text;

create temp table f on commit drop as
  select id, name, replace(name,' ','') k, replace(regexp_replace(name,'\(.*?\)','','g'),' ','') pk from foods;
create temp table mk on commit drop as
  select k, mode() within group (order by name) main_name from f group by k having count(*)>1;
create temp table asg on commit drop as
  select f.id, mk.main_name, true is_plain from f join mk using(k)
  union all
  select id, main_name, false from (
    select f.id, mk.main_name, row_number() over (partition by f.id order by length(mk.k) desc) rk
    from f join mk on f.pk like '%'||mk.k and f.k<>mk.k
    where f.k not in (select k from mk) and f.name !~ '[,/·ㆍ&]' and f.name !~ '와 '
      and f.name not in ('기장다시마','눈개승마','율무','음나무','땅콩','여주땅콩','돼지감자','창원 진동 미더덕','양배추','산마늘','찰보리쌀','꽃송이버섯','양송이버섯')
      and not (f.name='논산딸기' and mk.k='산딸기')
  ) x where rk=1;

update foods set main_name = a.main_name from asg a where foods.id = a.id;
update foods set main_name = name where main_name is null;

with ss(sido,short) as (values ('강원특별자치도','강원'),('경기도','경기'),('경상남도','경남'),('경상북도','경북'),('대구광역시','대구'),('대전광역시','대전'),('부산광역시','부산'),('울산광역시','울산'),('인천광역시','인천'),('전남광주통합특별시','전남'),('전북특별자치도','전북'),('제주특별자치도','제주'),('충청남도','충남'),('충청북도','충북')),
rs as (select r.id, r.sido, case when r.sigungu='' then null when char_length(r.sigungu)>=3 then regexp_replace(r.sigungu,'(시|군)$','') else r.sigungu end s from regions r),
amb as (select s from rs where s is not null group by s having count(distinct sido)>1),
pref as (select rs.id, case when rs.s is null then coalesce(ss.short,rs.sido)
                            when rs.s in (select s from amb) then coalesce(ss.short,rs.sido)||' '||rs.s
                            else rs.s end p
         from rs left join ss on ss.sido=rs.sido),
one as (select fr.food_id, min(fr.region_id) rid from food_regions fr join asg a on a.id=fr.food_id and a.is_plain group by 1 having count(*)=1)
update foods f set name = pref.p||' '||f.main_name, updated_at = now()
from one join pref on pref.id = one.rid
where f.id = one.food_id;

create temp table dmap on commit drop as
  select f.id, first_value(f.id) over (partition by replace(f.name,' ','') order by coalesce(a.is_plain,false), f.id) keep_id
  from foods f left join asg a on a.id = f.id;
delete from dmap where id = keep_id;
insert into food_seasons(food_id, month, is_peak)
  select d.keep_id, s.month, bool_or(s.is_peak) from food_seasons s join dmap d on d.id = s.food_id group by 1,2
  on conflict (food_id, month) do update set is_peak = food_seasons.is_peak or excluded.is_peak;
insert into food_regions(food_id, region_id)
  select distinct d.keep_id, fr.region_id from food_regions fr join dmap d on d.id = fr.food_id
  on conflict do nothing;
update foods k set image_url = coalesce(k.image_url, x.img), description = coalesce(k.description, x.dsc),
                   cooking_tips = coalesce(k.cooking_tips, x.tip), updated_at = now()
from (select d.keep_id, max(f.image_url) img, max(f.description) dsc, max(f.cooking_tips) tip
      from dmap d join foods f on f.id = d.id group by 1) x
where k.id = x.keep_id;
delete from foods where id in (select id from dmap);

update foods f set category = g.cat, updated_at = now()
from (select main_name,
             case when main_name in ('토마토','방울토마토') then 'vegetable'::food_category
                  else mode() within group (order by category) end cat
      from foods group by main_name having count(*) > 1) g
where f.main_name = g.main_name and f.category is distinct from g.cat;

alter table foods alter column main_name set not null;
create unique index foods_name_key on foods (name);
create index foods_main_name_idx on foods (main_name);
commit;
