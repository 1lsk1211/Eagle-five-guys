"""
제철 음식 AI 추천 서버
  설치: pip install flask requests numpy scikit-learn sentence-transformers
  실행: python server.py          (http://127.0.0.1:5001)

  POST /recommend/interests  {"interests": ["마늘", "해산물"], "month": 11(생략 시 이번 달), "k": 10}
  POST /nearby               {"sido": "충청북도", "sigungu": "청주시 상당구", "interests": [...선택], "month": 11}
  POST /reload               DB가 바뀌었을 때 데이터 다시 불러오기
"""
import datetime
import os

import requests
from flask import Flask, jsonify, request

from seasonal_ai import SeasonalAI

# publishable 키(공개 가능)만 사용. secret 키는 필요 없음 (음식 테이블은 공개 읽기 정책이 있음)
SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://wnvohzaucqepyhnrzpsl.supabase.co")
SUPABASE_KEY = os.environ.get("SUPABASE_KEY", "sb_publishable_NRNYV87QRaZjISme4SEgQA_07T-pGN2")

app = Flask(__name__)
ai = None


def load_foods():
    """Supabase REST API로 음식 + 제철 + 산지를 한 번에 불러옴 (1000개씩 나눠서)"""
    select = "id,name,category,description,group_id,food_seasons(month,is_peak),food_regions(regions(sido,sigungu))"
    url = f"{SUPABASE_URL}/rest/v1/foods?select={select}&is_visible=is.true&order=id"
    rows, start, size = [], 0, 1000
    while True:
        r = requests.get(url, headers={"apikey": SUPABASE_KEY, "Range-Unit": "items",
                                       "Range": f"{start}-{start + size - 1}"}, timeout=30)
        r.raise_for_status()
        page = r.json()
        rows += page
        if len(page) < size:
            break
        start += size
    foods = []
    for row in rows:
        seasons = row.get("food_seasons") or []
        regions = [((fr.get("regions") or {}).get("sido", ""), (fr.get("regions") or {}).get("sigungu", ""))
                   for fr in row.get("food_regions") or []]
        foods.append({"id": row["id"], "name": row["name"], "category": row.get("category"),
                      "description": row.get("description"), "group_id": row.get("group_id"),
                      "months": {s["month"] for s in seasons},
                      "peak_months": {s["month"] for s in seasons if s.get("is_peak")},
                      "regions": regions})
    print(f"[알림] 음식 {len(foods)}개 불러옴")
    return foods


def get_ai():
    global ai
    if ai is None:
        ai = SeasonalAI(load_foods())
    return ai


def body():
    data = request.get_json(silent=True) or {}
    month = int(data.get("month") or datetime.date.today().month)
    return data, month


@app.after_request
def cors(resp):  # 지도 화면(다른 주소)에서 호출할 수 있게 허용
    resp.headers["Access-Control-Allow-Origin"] = "*"
    resp.headers["Access-Control-Allow-Headers"] = "Content-Type"
    resp.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    return resp


@app.route("/health")
def health():
    a = get_ai()
    return jsonify(ok=True, foods=len(a.foods), encoder=a.encoder)


@app.route("/recommend/interests", methods=["POST", "OPTIONS"])
def recommend_interests():
    if request.method == "OPTIONS":
        return "", 204
    data, month = body()
    interests = data.get("interests") or []
    if not interests:
        return jsonify(error="관심 식재료를 하나 이상 입력해 주세요."), 400
    items = get_ai().recommend_by_interests(interests, month, k=int(data.get("k", 10)))
    return jsonify(month=month, items=items)


@app.route("/nearby", methods=["POST", "OPTIONS"])
def nearby():
    if request.method == "OPTIONS":
        return "", 204
    data, month = body()
    if not data.get("sido"):
        return jsonify(error="위치(시/도)가 필요합니다."), 400
    result = get_ai().nearby(data["sido"], data.get("sigungu", ""), month,
                             interests=data.get("interests"), k=int(data.get("k", 20)))
    return jsonify(month=month, **result)


@app.route("/reload", methods=["POST"])
def reload_data():
    global ai
    ai = None
    return jsonify(ok=True, foods=len(get_ai().foods))


if __name__ == "__main__":
    get_ai()                      # 시작할 때 미리 불러오기
    app.run(port=5001, debug=False)
