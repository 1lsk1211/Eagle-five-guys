-- 10/14 remote_schema 이후 대시보드에서 추가된 food_groups 구조를 마이그레이션으로 기록 (기존 DB에서는 no-op)
create table if not exists public.food_groups (
  id bigint generated always as identity primary key,
  name text not null unique,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.food_groups enable row level security;

drop policy if exists "public read food_groups" on public.food_groups;
create policy "public read food_groups" on public.food_groups
  for select using (true);

drop trigger if exists trg_food_groups_updated_at on public.food_groups;
create trigger trg_food_groups_updated_at
  before update on public.food_groups
  for each row execute function public.set_updated_at();

alter table public.foods add column if not exists group_id bigint;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'foods_group_id_fkey') then
    alter table public.foods
      add constraint foods_group_id_fkey
      foreign key (group_id) references public.food_groups(id) on delete restrict;
  end if;
end $$;

create index if not exists foods_group_id_idx on public.foods (group_id);

alter table public.foods alter column group_id set not null;
