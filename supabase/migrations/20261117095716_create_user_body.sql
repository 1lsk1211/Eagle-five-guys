-- 회원가입 후 입력받는 신체 정보 (본인만 읽기/쓰기 가능)
-- 원격 DB에 이미 적용됨. 기록용으로 저장소에 추가
create table public.user_body (
  user_id     uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  sex         text not null check (sex in ('M', 'F')),
  birth_year  int  not null check (birth_year between 1900 and 2100),
  height_cm   numeric(5,1) not null check (height_cm between 100 and 250),
  weight_kg   numeric(5,1) not null check (weight_kg between 20 and 300),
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
