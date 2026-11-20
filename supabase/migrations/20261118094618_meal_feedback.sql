-- 추천 메뉴에 대한 👍/👎 (취향 학습용). 사용자당 메뉴 이름 하나에 평가 하나 (다시 누르면 덮어씀)
-- 원격 DB에 이미 적용됨. 기록용으로 저장소에 추가. 앱: lib/data/feedback_uploader.dart, 서버: meal-recommend/prefs.ts
create table if not exists public.meal_feedback (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  menu_name text not null check (char_length(menu_name) between 1 and 40),
  ingredients jsonb not null default '[]'::jsonb check (jsonb_typeof(ingredients) = 'array' and jsonb_array_length(ingredients) <= 20),
  rating smallint not null check (rating in (-1, 1)),
  created_at timestamptz not null default now(),
  primary key (user_id, menu_name)
);
create index if not exists meal_feedback_user_recent on public.meal_feedback (user_id, created_at desc);

alter table public.meal_feedback enable row level security;

create policy "meal_feedback_select_own" on public.meal_feedback
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "meal_feedback_insert_own" on public.meal_feedback
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "meal_feedback_update_own" on public.meal_feedback
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "meal_feedback_delete_own" on public.meal_feedback
  for delete to authenticated using ((select auth.uid()) = user_id);

comment on table public.meal_feedback is '추천 메뉴 👍(1)/👎(-1). meal-recommend가 재료별 선호 점수를 계산해 다음 추천에 반영. 본인만 읽기/쓰기';
