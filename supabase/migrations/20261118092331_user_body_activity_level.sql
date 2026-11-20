-- 하루 활동량 (meal-recommend가 키·몸무게와 함께 한 끼 칼로리 목표를 계산할 때 씀)
-- 원격 DB에 이미 적용됨. 기록용으로 저장소에 추가
alter table public.user_body
  add column if not exists activity_level text not null default 'low'
  check (activity_level in ('sedentary', 'low', 'active', 'very_active'));
comment on column public.user_body.activity_level is
  '신체활동 수준: sedentary(거의 앉아서 지냄) / low(가벼운 활동, 기본값) / active(활동적) / very_active(매우 활동적). 2020 한국인 영양소 섭취기준 신체활동계수(PA)에 대응';
