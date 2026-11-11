-- 지역 정보가 없던 품목을 이름 앞부분(고흥 낙지 → 고흥군)으로 지역과 연결하고,
-- 그래도 제철 또는 지역 정보가 없는 품목은 삭제합니다. (이미 운영 DB에 반영됨, 다시 실행하지 마세요)
-- 결과: 53개 지역 연결, 84개 삭제(제철 없음 75 + 지역 매칭 실패 9), foods 1655 → 1571행
-- 근사치: '제주 ○○'는 제주시로, '고성 저도어장 성게'는 경남 고성으로 연결됨

begin;
with nr as (select f.id, f.name from foods f where not exists (select 1 from food_regions r where r.food_id = f.id)),
rs as (select id, sido, sigungu,
  case when sigungu = '' then regexp_replace(sido, '(광역시|특별시|특별자치도|통합특별시|도)$', '')
       when char_length(sigungu) >= 3 then regexp_replace(sigungu, '(시|군)$', '')
       else sigungu end s from regions),
m as (select nr.id, rs.id rid, row_number() over (partition by nr.id order by length(rs.s) desc, rs.sigungu <> '' desc) rk
      from nr join rs on replace(nr.name, ' ', '') like rs.s || '%')
insert into food_regions (food_id, region_id)
select id, rid from m where rk = 1
on conflict do nothing;

delete from foods f
where not exists (select 1 from food_seasons s where s.food_id = f.id)
   or not exists (select 1 from food_regions r where r.food_id = f.id);
commit;
