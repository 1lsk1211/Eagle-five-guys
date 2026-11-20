-- 만 3세 이상도 받을 수 있게 키/몸무게 범위 넓히기
-- 원격 DB에 이미 적용됨. 기록용으로 저장소에 추가
alter table public.user_body drop constraint user_body_height_cm_check;
alter table public.user_body add constraint user_body_height_cm_check check (height_cm between 60 and 250);
alter table public.user_body drop constraint user_body_weight_kg_check;
alter table public.user_body add constraint user_body_weight_kg_check check (weight_kg between 8 and 300);

-- 나이(만 3세 이상, 미래 연도 불가)는 날짜에 따라 바뀌어서 CHECK 대신 트리거로 검사
create function public.check_user_body_age() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.birth_year > extract(year from now())::int - 3 then
    raise exception '만 3세 이상만 입력할 수 있어요.' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

create trigger user_body_check_age before insert or update on public.user_body
  for each row execute function public.check_user_body_age();
