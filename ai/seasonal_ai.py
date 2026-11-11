"""
제철 음식 AI 모듈 (팀 Supabase 구조에 맞춤)
  foods + food_seasons(month, is_peak) + food_regions -> regions(sido, sigungu) + food_groups

기능
  1) recommend_by_interests : 관심 식재료 -> 한국어 사전학습 모델(ko-sroberta)로 의미가 비슷한 이번 달 제철 음식 추천
  2) nearby                 : 내 시/도, 시/군/구 -> 근처(같은 시군구 -> 같은 시도) 이번 달 제철 음식
"""
import hashlib
import os
import numpy as np

SBERT_MODEL = "jhgan/ko-sroberta-multitask"   # Hugging Face 공개 한국어 문장 임베딩 모델 (무료)
CATEGORY_KO = {"vegetable": "채소", "fruit": "과일", "grain": "곡물", "mushroom": "버섯",
               "seafood": "수산물", "livestock": "축산물", "etc": "가공식품 기타"}

# 카카오가 돌려주는 시도 이름 -> 우리 DB의 시도 이름
SIDO_ALIAS = {"전라남도": "전남광주통합특별시", "광주광역시": "전남광주통합특별시",
              "전라북도": "전북특별자치도", "강원도": "강원특별자치도"}
# DB에 데이터가 없는 시도는 가까운 시도로 대신 보여줌
SIDO_NEIGHBOR = {"서울특별시": ["경기도", "인천광역시"], "세종특별자치시": ["충청남도", "충청북도", "대전광역시"]}


class SeasonalAI:
    def __init__(self, foods, encoder="sbert", cache_dir="."):
        """foods: [{"id","name","category","description","group_id","months":set,"peak_months":set,"regions":[(sido,sigungu)]}]"""
        self.foods = foods
        self.docs = [f"{f['name']} ({CATEGORY_KO.get(f['category'], '')}) {f.get('description') or ''}" for f in foods]
        self._load_encoder(encoder)
        self.X = self._encode_cached(self.docs, cache_dir)

    # ---------- 임베딩 ----------
    def _load_encoder(self, encoder):
        if encoder == "sbert":
            try:
                from sentence_transformers import SentenceTransformer
                model = SentenceTransformer(SBERT_MODEL)
                self.encode = lambda t: model.encode(t, normalize_embeddings=True, batch_size=64)
                self.encoder = "sbert"
                return
            except Exception as e:
                print(f"[알림] 사전학습 모델을 불러오지 못해 TF-IDF로 대체합니다: {e}")
        from sklearn.feature_extraction.text import TfidfVectorizer
        vec = TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 3)).fit(self.docs)
        def enc(t):
            m = vec.transform(t).toarray()
            n = np.linalg.norm(m, axis=1, keepdims=True)
            return m / np.where(n == 0, 1, n)
        self.encode = enc
        self.encoder = "tfidf"

    def _encode_cached(self, docs, cache_dir):
        """음식 설명 벡터를 파일로 저장해 두고, 데이터가 안 바뀌었으면 다시 계산하지 않음"""
        key = hashlib.md5(("\n".join(docs) + self.encoder).encode()).hexdigest()[:12]
        path = os.path.join(cache_dir, f"food_vectors_{self.encoder}_{key}.npy")
        if os.path.exists(path):
            return np.load(path)
        print(f"[알림] 음식 {len(docs)}개를 벡터로 변환 중... (처음 한 번만)")
        X = np.asarray(self.encode(docs), dtype=np.float32)
        np.save(path, X)
        return X

    # ---------- 공통 ----------
    def _in_season(self, f, month):
        return month in f["months"]

    def _item(self, f, score, reason):
        return {"id": f["id"], "name": f["name"], "category": CATEGORY_KO.get(f["category"], f["category"]),
                "description": f.get("description"), "regions": [f"{s} {g}".strip() for s, g in f["regions"]],
                "peak_months": sorted(f["peak_months"]), "score": round(float(score), 4), "reason": reason}

    @staticmethod
    def _dedupe_by_group(ranked, k):
        """같은 음식 그룹(예: 여러 지역의 '배')은 가장 점수 높은 것 하나만"""
        seen, out = set(), []
        for f, score, reason in ranked:
            g = f.get("group_id") or f"id{f['id']}"
            if g in seen:
                continue
            seen.add(g)
            out.append((f, score, reason))
            if len(out) == k:
                break
        return out

    def _interest_scores(self, interests):
        """각 음식이 관심 식재료들과 얼마나 비슷한지 (관심사별 최고 유사도) + 이름 직접 일치 보너스"""
        Q = np.asarray(self.encode(interests), dtype=np.float32)        # (관심사 수, 차원)
        sims = self.X @ Q.T                                               # 코사인 유사도 (정규화됨)
        for j, word in enumerate(interests):
            for i, f in enumerate(self.foods):
                if word and word in f["name"]:
                    sims[i, j] += 0.15
        best = sims.argmax(axis=1)
        return sims.max(axis=1), best, sims

    # ---------- 1) 관심 식재료 기반 추천 ----------
    def recommend_by_interests(self, interests, month, k=10):
        interests = [w.strip() for w in interests if w and w.strip()]
        if not interests:
            return []
        scores, best, sims = self._interest_scores(interests)
        cand = [i for i, f in enumerate(self.foods) if self._in_season(f, month)]
        if not cand:
            return []
        # 관심사별 최고 유사도의 절반도 안 되는 음식은 관련 없다고 보고 제외
        top_per_interest = sims[cand].max(axis=0)
        ranked = []
        for i in cand:
            f, j = self.foods[i], best[i]
            if scores[i] <= 0 or scores[i] < 0.5 * top_per_interest[j]:
                continue
            s = scores[i] + (0.05 if month in f["peak_months"] else 0)
            reason = f"'{interests[j]}'와(과) 비슷한 이번 달 제철 음식" + (" · 지금이 가장 맛있는 달" if month in f["peak_months"] else "")
            ranked.append((f, s, reason))
        ranked.sort(key=lambda x: -x[1])
        return [self._item(*r) for r in self._dedupe_by_group(ranked, k)]

    # ---------- 2) 내 위치 근처 제철 음식 ----------
    @staticmethod
    def normalize_location(sido, sigungu):
        sido = SIDO_ALIAS.get((sido or "").strip(), (sido or "").strip())
        sigungu = (sigungu or "").strip().split(" ")[0]   # '청주시 상당구' -> '청주시'
        return sido, sigungu

    def nearby(self, sido, sigungu, month, interests=None, k=20):
        sido, sigungu = self.normalize_location(sido, sigungu)
        sidos_in_db = {s for f in self.foods for s, _ in f["regions"]}
        search_sidos = [sido] if sido in sidos_in_db else SIDO_NEIGHBOR.get(sido, [])

        pref = None
        if interests:
            pref, _, _ = self._interest_scores([w for w in interests if w.strip()] or [""])

        same_city, same_province = [], []
        for i, f in enumerate(self.foods):
            if not self._in_season(f, month):
                continue
            peak = month in f["peak_months"]
            base = (1.0 if peak else 0.5) + (float(pref[i]) if pref is not None else 0)
            if sigungu and (sido, sigungu) in f["regions"]:
                same_city.append((f, base + 1.0, f"{sigungu} 산지" + (" · 지금이 가장 맛있는 달" if peak else "")))
            elif any(s in search_sidos for s, _ in f["regions"]):
                where = sido if sido in search_sidos else "인근 " + "/".join(search_sidos)
                same_province.append((f, base, f"{where} 산지" + (" · 지금이 가장 맛있는 달" if peak else "")))
        ranked = sorted(same_city, key=lambda x: -x[1]) + sorted(same_province, key=lambda x: -x[1])
        return {"location": {"sido": sido, "sigungu": sigungu, "searched_sidos": search_sidos},
                "items": [self._item(*r) for r in self._dedupe_by_group(ranked, k)]}
