-- 큰 분류(딸기, 토마토 …)를 foods.main_name 문자열에서 food_groups 테이블로 분리합니다.
-- 검색 폴더에 보여줄 대표 이미지(image_url)와 설명(description)은 그룹 단위로 관리합니다.
create table if not exists food_groups (
  id bigint generated always as identity primary key,
  name text not null unique,
  image_url text,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table food_groups enable row level security;
drop policy if exists "public read food_groups" on food_groups;
create policy "public read food_groups" on food_groups for select using (true);
grant select on food_groups to anon, authenticated;

insert into food_groups (name)
select distinct main_name from foods
on conflict (name) do nothing;

alter table foods add column if not exists group_id bigint references food_groups (id) on delete restrict;
update foods f set group_id = g.id from food_groups g where g.name = f.main_name and f.group_id is null;
alter table foods alter column group_id set not null;
create index if not exists foods_group_id_idx on foods (group_id);

-- 그룹 이름은 food_groups.name 하나만 남깁니다 (foods_main_name_idx도 같이 지워짐).
alter table foods drop column main_name;
