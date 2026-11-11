-- foods를 큰 분류(main_name, 예: 토마토)와 세부 품목(name, 예: 성주 토마토)으로 나눕니다.
-- 앱은 검색 결과를 main_name으로 묶습니다 (lib/models/food_spot.dart의 groupSearchResults).
alter table foods add column if not exists main_name text;
update foods set main_name = name where main_name is null;
alter table foods alter column main_name set not null;

create unique index if not exists foods_name_key on foods (name);
create index if not exists foods_main_name_idx on foods (main_name);
