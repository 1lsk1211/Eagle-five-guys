-- 영양 성분표·섭취기준·제철 음식 그룹 ↔ 성분표 연결·재료 별명 (식약처 성분표, 2025 한국인 영양소 섭취기준)
-- 원격 DB에 이미 적용됨 (MCP apply_migration). 기록용으로 저장소에 추가
create table public.nutrition_items (
  code text primary key, name text not null, rep_name text, category text, waste_rate numeric,
  energy_kcal numeric, carb_g numeric, protein_g numeric, fat_g numeric, sat_fat_g numeric,
  sugar_g numeric, fiber_g numeric, sodium_mg numeric, potassium_mg numeric, calcium_mg numeric,
  iron_mg numeric, vit_a_ug_rae numeric, thiamin_mg numeric, riboflavin_mg numeric, vit_c_mg numeric,
  source text
);
create table public.nutrient_targets (
  id bigint generated always as identity primary key,
  sex text not null check (sex in ('M','F')),
  age_min int not null, age_max int not null,
  nutrient text not null,
  kind text not null check (kind in ('EER','RNI','AI','UL','CDRR')),
  value numeric not null,
  unique (sex, age_min, nutrient, kind)
);
create table public.food_group_nutrition (
  group_id bigint primary key references public.food_groups(id),
  code text not null references public.nutrition_items(code),
  checked boolean not null default false,
  note text
);
create table public.ingredient_aliases (
  alias text primary key,
  code text not null references public.nutrition_items(code)
);
alter table public.nutrition_items enable row level security;
alter table public.nutrient_targets enable row level security;
alter table public.food_group_nutrition enable row level security;
alter table public.ingredient_aliases enable row level security;
create policy "public read nutrition_items" on public.nutrition_items for select using (true);
create policy "public read nutrient_targets" on public.nutrient_targets for select using (true);
create policy "public read food_group_nutrition" on public.food_group_nutrition for select using (true);
create policy "public read ingredient_aliases" on public.ingredient_aliases for select using (true);
