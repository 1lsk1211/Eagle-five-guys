-- 제철밥상 Supabase 스키마
-- Supabase Dashboard > SQL Editor에 붙여넣어 실행하세요.
-- 앱은 food_spots + foods를 한 번에 조회합니다 (lib/data/food_repository.dart).

create table if not exists foods (
  id bigint generated always as identity primary key,
  name text not null,
  category text not null check (category in ('과일', '채소', '수산물', '축산물')),
  emoji text,
  description text,
  image_url text
);

-- 지도 위 핀 하나 = 특정 지역에서 나는 제철 음식 하나
create table if not exists food_spots (
  id bigint generated always as identity primary key,
  food_id bigint not null references foods (id) on delete cascade,
  region text not null,
  latitude double precision not null,
  longitude double precision not null,
  -- 12월~2월처럼 해를 넘기는 제철도 표현할 수 있도록 월 목록으로 저장
  months int[] not null check (months <@ array[1,2,3,4,5,6,7,8,9,10,11,12])
);

create index if not exists food_spots_food_id_idx on food_spots (food_id);

-- 앱(publishable key)에는 읽기만 허용합니다. 데이터 입력은 대시보드/SQL로 합니다.
alter table foods enable row level security;
alter table food_spots enable row level security;

drop policy if exists "foods are readable by everyone" on foods;
create policy "foods are readable by everyone"
  on foods for select using (true);

drop policy if exists "food spots are readable by everyone" on food_spots;
create policy "food spots are readable by everyone"
  on food_spots for select using (true);

-- 시드 데이터 (lib/data/local_foods.dart와 같은 내용)
-- 실제 제철 시기는 데이터 구축 담당이 공식 자료로 검증해 주세요.
-- 아래 시드는 처음 한 번만 실행하세요. 다시 실행하면 데이터가 중복됩니다.
with inserted as (
  insert into foods (name, category, emoji, description) values
    ('고랭지 배추', '채소', '🥬', '일교차가 만든 단단하고 달큰한 맛'),
    ('송어', '수산물', '🐟', '맑은 물에서 자란 담백한 고단백 민물고기'),
    ('대추', '과일', '🍎', '햇살을 가득 머금은 달콤한 가을 과일'),
    ('한우', '축산물', '🥩', '풍부한 육즙과 깊은 풍미를 자랑하는 한우'),
    ('전복', '수산물', '🐚', '바다의 향과 쫀득한 식감이 살아있는 전복'),
    ('고등어', '수산물', '🐟', '기름이 올라 고소한 제철 고등어'),
    ('딸기', '과일', '🍓', '새콤달콤한 향이 가득한 겨울·봄 딸기'),
    ('주꾸미', '수산물', '🐙', '알이 꽉 차 쫄깃한 봄 주꾸미'),
    ('참외', '과일', '🍈', '아삭하고 달콤한 성주 참외'),
    ('대게', '수산물', '🦀', '살이 꽉 찬 겨울 동해 대게'),
    ('감귤', '과일', '🍊', '햇볕을 듬뿍 받은 새콤달콤 제주 감귤')
  returning id, name
)
insert into food_spots (food_id, region, latitude, longitude, months)
select inserted.id, spot.region, spot.latitude, spot.longitude, spot.months
from inserted
join (values
  ('고랭지 배추', '태백', 37.164, 128.985, array[7,8,9]),
  ('송어', '평창', 37.3708, 128.3903, array[10,11,12,1,2]),
  ('대추', '괴산', 36.8153, 127.7867, array[9,10]),
  ('한우', '안동', 36.5684, 128.7294, array[1,2,3,4,5,6,7,8,9,10,11,12]),
  ('전복', '완도', 34.3109, 126.7551, array[6,7,8,9,10]),
  ('고등어', '여수', 34.7604, 127.6622, array[9,10,11,12]),
  ('딸기', '논산', 36.1872, 127.0987, array[1,2,3,4]),
  ('주꾸미', '서천', 36.0803, 126.6919, array[3,4,5]),
  ('참외', '성주', 35.9192, 128.2829, array[4,5,6,7]),
  ('대게', '영덕', 36.4153, 129.3654, array[12,1,2,3]),
  ('감귤', '서귀포', 33.2541, 126.5601, array[11,12,1,2])
) as spot (name, region, latitude, longitude, months)
  on spot.name = inserted.name;
