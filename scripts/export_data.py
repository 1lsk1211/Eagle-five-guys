"""Supabase 데이터를 CSV와 seed.sql로 내보낸다.

사용법 (레포 루트에서):
    python scripts/export_data.py

env.json 의 SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY 를 읽어서
공개 읽기(RLS select) 가능한 테이블을 REST API로 받아온다.
표준 라이브러리만 쓰므로 pip install 은 필요 없다.

결과물:
    supabase/data/<table>.csv   테이블별 원본 데이터 (UTF-8 with BOM, 엑셀에서 바로 열림)
    supabase/seed.sql           `supabase db reset` 때 마이그레이션 다음에 자동 적용되는 INSERT문

profiles 는 개인정보(auth 사용자)라서 내보내지 않는다.
"""

import csv
import json
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = 1000  # PostgREST 기본 max-rows

# FK 의존 순서대로. (테이블, 정렬 기준, identity 컬럼이 'generated always' 인지)
TABLES = [
    ("regions", "id", True),
    ("food_groups", "id", True),
    ("foods", "id", False),
    ("food_seasons", "food_id,month", False),
    ("food_regions", "food_id,region_id", False),
]
# 시퀀스를 max(id)로 맞춰야 하는 테이블
IDENTITY_TABLES = ["regions", "food_groups", "foods"]


def load_env():
    path = ROOT / "env.json"
    if not path.exists():
        sys.exit("env.json 이 없어. README대로 env.example.json 복사해서 키부터 채워.")
    env = json.loads(path.read_text(encoding="utf-8"))
    url = env.get("SUPABASE_URL", "").rstrip("/")
    key = env.get("SUPABASE_PUBLISHABLE_KEY") or env.get("SUPABASE_ANON_KEY", "")
    if not url or not key:
        sys.exit("env.json 에 SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY 가 비어 있어.")
    return url, key


def fetch_all(base, key, table, order):
    rows, offset = [], 0
    while True:
        qs = urllib.parse.urlencode(
            {"select": "*", "order": ",".join(f"{c}.asc" for c in order.split(",")),
             "limit": PAGE, "offset": offset}
        )
        req = urllib.request.Request(
            f"{base}/rest/v1/{table}?{qs}",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
        )
        with urllib.request.urlopen(req) as res:
            page = json.loads(res.read().decode("utf-8"))
        rows.extend(page)
        if len(page) < PAGE:
            return rows
        offset += PAGE


def sql_literal(v):
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    return "'" + str(v).replace("'", "''") + "'"


def main():
    base, key = load_env()
    data_dir = ROOT / "supabase" / "data"
    data_dir.mkdir(parents=True, exist_ok=True)

    seed = [
        "-- 자동 생성 파일: python scripts/export_data.py",
        "-- 직접 고치지 말고 DB를 고친 다음 스크립트를 다시 돌릴 것.",
        "begin;",
        "",
    ]

    for table, order, always_identity in TABLES:
        rows = fetch_all(base, key, table, order)
        print(f"{table}: {len(rows)} rows")
        if not rows:
            continue
        cols = list(rows[0].keys())

        with open(data_dir / f"{table}.csv", "w", encoding="utf-8-sig", newline="") as f:
            w = csv.DictWriter(f, fieldnames=cols)
            w.writeheader()
            w.writerows(
                {c: (str(v).lower() if isinstance(v, bool) else v) for c, v in r.items()}
                for r in rows
            )

        overriding = " overriding system value" if always_identity else ""
        col_list = ", ".join(cols)
        seed.append(f"-- {table} ({len(rows)} rows)")
        for i in range(0, len(rows), 500):
            chunk = rows[i:i + 500]
            values = ",\n".join(
                "  (" + ", ".join(sql_literal(r[c]) for c in cols) + ")" for r in chunk
            )
            seed.append(f"insert into {table} ({col_list}){overriding} values\n{values};")
        seed.append("")

    for table in IDENTITY_TABLES:
        seed.append(
            f"select setval(pg_get_serial_sequence('{table}', 'id'), "
            f"coalesce((select max(id) from {table}), 1));"
        )
    seed += ["", "commit;", ""]

    (ROOT / "supabase" / "seed.sql").write_text("\n".join(seed), encoding="utf-8")
    print(f"완료: {data_dir.relative_to(ROOT)}/*.csv, supabase/seed.sql")


if __name__ == "__main__":
    main()
