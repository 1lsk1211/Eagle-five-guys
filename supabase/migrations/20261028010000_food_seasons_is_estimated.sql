-- 같은 큰 분류(main_name)의 다른 품목에서 추정해 채운 제철 월을 구분합니다.
-- 공식 자료로 검증한 값으로 바꿀 때는 is_estimated = true인 행만 지우고 다시 넣으면 됩니다.
alter table food_seasons add column if not exists is_estimated boolean not null default false;
