SET local check_function_bodies = off;

CREATE TABLE "public"."food_regions" (
  "food_id"   bigint   NOT NULL,
  "region_id" smallint NOT NULL,
  CONSTRAINT "food_regions_pkey" PRIMARY KEY (food_id, region_id)
);

ALTER TABLE "public"."food_regions"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."food_seasons" (
  "food_id" bigint   NOT NULL,
  "month"   smallint NOT NULL,
  "is_peak" boolean  NOT NULL DEFAULT false,
  CONSTRAINT "food_seasons_month_check" CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT "food_seasons_pkey" PRIMARY KEY (food_id, month)
);

ALTER TABLE "public"."food_seasons"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."foods" (
  "id"           bigint                   NOT NULL,
  "name"         text                     NOT NULL,
  "description"  text,
  "cooking_tips" text,
  "image_url"    text,
  "created_at"   timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"   timestamp with time zone NOT NULL DEFAULT now(),
  "is_visible"   boolean                  DEFAULT true,
  CONSTRAINT "foods_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."foods"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."profiles" (
  "id"         uuid                     NOT NULL,
  "username"   text                     NOT NULL,
  "created_at" timestamp with time zone DEFAULT now(),
  CONSTRAINT "profiles_pkey" PRIMARY KEY (id),
  CONSTRAINT "profiles_username_key" UNIQUE (username)
);

ALTER TABLE "public"."profiles"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."regions" (
  "id"         smallint                 GENERATED ALWAYS AS IDENTITY NOT NULL,
  "name"       text                     NOT NULL,
  "code"       text,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  "sido"       text                     NOT NULL,
  "sigungu"    text                     NOT NULL DEFAULT ''::text,
  CONSTRAINT "regions_code_key" UNIQUE (code),
  CONSTRAINT "regions_name_key" UNIQUE (name),
  CONSTRAINT "regions_pkey" PRIMARY KEY (id),
  CONSTRAINT "uq_regions_sido_sigungu" UNIQUE (sido, sigungu)
);

ALTER TABLE "public"."regions"
  ENABLE ROW LEVEL SECURITY;

CREATE TYPE "public"."food_category" AS ENUM (
  'vegetable',
  'fruit',
  'grain',
  'mushroom',
  'seafood',
  'livestock',
  'etc'
);

ALTER TABLE "public"."foods"
  ADD COLUMN "category" public.food_category;

CREATE OR REPLACE FUNCTION public.get_seasonal_foods (
  p_month smallint DEFAULT (EXTRACT(month FROM (now() AT TIME ZONE 'Asia/Seoul'::text)))::smallint
)
  RETURNS TABLE (
    id        bigint,
    name      text,
    category  public.food_category,
    image_url text,
    is_peak   boolean
  )
  LANGUAGE sql
  STABLE
  AS $function$
  select f.id, f.name, f.category, f.image_url, s.is_peak
  from foods f
  join food_seasons s on s.food_id = f.id
  where s.month = p_month
  order by s.is_peak desc, f.name;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
begin
  insert into public.profiles (id, username)
  values (new.id, new.raw_user_meta_data->>'username');
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_updated_at()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$;

ALTER TABLE "public"."food_regions"
  ADD CONSTRAINT "food_regions_food_id_fkey" FOREIGN KEY (food_id) REFERENCES public.foods(id) ON DELETE CASCADE;

ALTER TABLE "public"."food_seasons"
  ADD CONSTRAINT "food_seasons_food_id_fkey" FOREIGN KEY (food_id) REFERENCES public.foods(id) ON DELETE CASCADE;

ALTER TABLE "public"."profiles"
  ADD CONSTRAINT "profiles_id_fkey" FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."food_regions"
  ADD CONSTRAINT "food_regions_region_id_fkey" FOREIGN KEY (region_id) REFERENCES public.regions(id) ON DELETE CASCADE;

CREATE INDEX idx_food_regions_region ON public.food_regions USING btree (region_id);

CREATE INDEX idx_food_seasons_month ON public.food_seasons USING btree (month);

CREATE INDEX idx_foods_category ON public.foods USING btree (category);

CREATE INDEX idx_regions_sido ON public.regions USING btree (sido);

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

CREATE TRIGGER trg_foods_updated_at
  BEFORE UPDATE ON public.foods
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE POLICY "public read food_regions" ON "public"."food_regions"
  FOR SELECT
  TO PUBLIC
  USING (true);

CREATE POLICY "public read food_seasons" ON "public"."food_seasons"
  FOR SELECT
  TO PUBLIC
  USING (true);

CREATE POLICY "public read foods" ON "public"."foods"
  FOR SELECT
  TO PUBLIC
  USING (true);

CREATE POLICY "본인 프로필 수정" ON "public"."profiles"
  FOR UPDATE
  TO PUBLIC
  USING ((auth.uid() = id));

CREATE POLICY "프로필 조회" ON "public"."profiles"
  FOR SELECT
  TO PUBLIC
  USING (true);

CREATE POLICY "public read regions" ON "public"."regions"
  FOR SELECT
  TO PUBLIC
  USING (true);

GRANT EXECUTE ON FUNCTION "public"."get_seasonal_foods"(smallint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."get_seasonal_foods"(smallint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_seasonal_foods"(smallint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_seasonal_foods"(smallint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."handle_new_user"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."set_updated_at"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."set_updated_at"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_updated_at"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_updated_at"() TO "service_role";

REVOKE ALL ON SEQUENCE "public"."regions_id_seq" FROM "anon";

GRANT SELECT, UPDATE, USAGE ON SEQUENCE "public"."regions_id_seq" TO "anon";

REVOKE ALL ON SEQUENCE "public"."regions_id_seq" FROM "authenticated";

GRANT SELECT, UPDATE, USAGE ON SEQUENCE "public"."regions_id_seq" TO "authenticated";

REVOKE ALL ON SEQUENCE "public"."regions_id_seq" FROM "postgres";

GRANT SELECT, UPDATE, USAGE ON SEQUENCE "public"."regions_id_seq" TO "postgres";

REVOKE ALL ON SEQUENCE "public"."regions_id_seq" FROM "service_role";

GRANT SELECT, UPDATE, USAGE ON SEQUENCE "public"."regions_id_seq" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_regions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."food_regions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_regions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_regions" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_seasons" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."food_seasons" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_seasons" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."food_seasons" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."foods" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."foods" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."foods" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."foods" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."profiles" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."regions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."regions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."regions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."regions" TO "service_role";
