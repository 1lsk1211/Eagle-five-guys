-- Supabase 대시보드 > SQL Editor 에 붙여넣고 Run 하세요. (한 번만 실행)

-- 1) 아이디(username)를 저장하는 프로필 테이블. UNIQUE 로 아이디 중복 방지
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique,
  created_at timestamptz default now()
);

-- 2) 보안 설정(RLS): 누구나 조회 가능(중복 확인용), 수정은 본인만
alter table public.profiles enable row level security;

create policy "프로필 조회" on public.profiles
  for select using (true);

create policy "본인 프로필 수정" on public.profiles
  for update using (auth.uid() = id);

-- 3) 회원가입 시 프로필 행을 자동 생성
create function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, username)
  values (new.id, new.raw_user_meta_data->>'username');
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
