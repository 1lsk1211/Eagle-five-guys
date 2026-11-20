-- 회원가입 후 입력받는 신체 정보 (본인만 읽기/쓰기 가능)
-- 2026-11-17 Supabase에 이미 적용됨 (마이그레이션 이름: create_user_body). 다시 실행할 필요 없음, 기록용.
-- 이후 바뀐 점(운영 DB 기준): 키 60~250cm, 몸무게 8~300kg로 범위를 넓히고 activity_level 칸을 추가함.
-- 아래는 지금 운영 DB와 같은 모양으로 고쳐 둔 것.
-- profiles는 아이디 중복 확인 때문에 누구나 읽을 수 있어서, 건강 정보는 따로 이 테이블에 둠.

create table public.user_body (
  user_id     uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  sex         text not null check (sex in ('M', 'F')),
  birth_year  int  not null check (birth_year between 1900 and 2100),
  height_cm   numeric(5,1) not null check (height_cm between 60 and 250),
  weight_kg   numeric(5,1) not null check (weight_kg between 8 and 300),
  activity_level text check (activity_level in ('sedentary', 'low', 'active', 'very_active')),
  updated_at  timestamptz not null default now()
);

alter table public.user_body enable row level security;

create policy "본인 신체 정보 조회" on public.user_body
  for select to authenticated using (auth.uid() = user_id);
create policy "본인 신체 정보 저장" on public.user_body
  for insert to authenticated with check (auth.uid() = user_id);
create policy "본인 신체 정보 수정" on public.user_body
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "본인 신체 정보 삭제" on public.user_body
  for delete to authenticated using (auth.uid() = user_id);

create function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger user_body_touch before update on public.user_body
  for each row execute function public.touch_updated_at();
