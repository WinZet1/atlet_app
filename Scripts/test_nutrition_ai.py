import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BACKEND_DIR = os.path.join(ROOT, "server", "python-backend")
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

import app as backend


class NutritionAITests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.foods = backend.load_foods()
        assert len(cls.foods) >= 250, "Expected >= 250 seeded foods"

    def test_health_config_has_no_secret_leak(self):
        cfg = backend.get_config()
        self.assertIn("provider", cfg)
        self.assertIn("model", cfg)
        self.assertIn("hasVisionKey", cfg)
        self.assertNotIn("apiKey", cfg)
        self.assertNotIn("api_key", cfg)

    def test_reconcile_ingredient_shares_exact_sum(self):
        ings = [
            {"nameRu": "Куриная грудка", "estimatedSharePercent": 45, "state": "cooked"},
            {"nameRu": "Гречка варёная", "estimatedSharePercent": 40, "state": "cooked"},
            {"nameRu": "Овощи свежие", "estimatedSharePercent": 15, "state": "raw"},
        ]
        res = backend.reconcile_ingredient_shares(ings, 357)
        self.assertEqual(round(sum(x["grams"] for x in res)), 357)

    def test_match_food_raw_vs_cooked(self):
        cooked = backend.match_food_in_db("Гречка", state="cooked", foods=self.foods)
        raw = backend.match_food_in_db("Гречка", state="raw", foods=self.foods)
        self.assertIsNotNone(cooked)
        self.assertIsNotNone(raw)
        self.assertEqual(cooked.get("state"), "cooked")
        self.assertEqual(raw.get("state"), "raw")

    def test_analyze_photo_requires_consent(self):
        code, payload = backend.analyze_photo_request(
            {"consentGranted": False, "imageBase64": "abc", "totalGrams": 300},
            model_caller=lambda *a, **kw: {},
            foods=self.foods,
        )
        self.assertEqual(code, 403)
        self.assertIn("error", payload)

    def test_analyze_photo_requires_valid_total_grams(self):
        code, _ = backend.analyze_photo_request(
            {"consentGranted": True, "imageBase64": "abc", "totalGrams": 0},
            model_caller=lambda *a, **kw: {},
            foods=self.foods,
        )
        self.assertEqual(code, 400)

    def test_analyze_photo_multi_item_dish_verified(self):
        def fake_ai(*args, **kwargs):
            return {
                "dishName": "Куриная грудка с гречкой и брокколи",
                "dishCategory": "lunch",
                "cookingMethod": "boiled",
                "confidence": 0.88,
                "isBlurryOrUnreadable": False,
                "unreadableReason": "",
                "hasHiddenOilOrSauce": True,
                "ingredients": [
                    {"nameRu": "Куриная грудка варёная", "canonicalFoodIdHint": "курица грудка", "estimatedSharePercent": 45, "state": "cooked"},
                    {"nameRu": "Гречневая каша варёная", "canonicalFoodIdHint": "гречка", "estimatedSharePercent": 40, "state": "cooked"},
                    {"nameRu": "Брокколи на пару", "canonicalFoodIdHint": "брокколи", "estimatedSharePercent": 15, "state": "cooked"},
                ],
                "alternatives": ["Индейка с гречкой", "Куриное филе с рисом"],
                "clarifyingQuestions": ["Добавлялось ли масло при подаче?"],
            }

        code, res = backend.analyze_photo_request(
            {"consentGranted": True, "imageBase64": "ZmFrZQ==", "totalGrams": 420, "cookingMethodHint": "boiled"},
            model_caller=fake_ai,
            foods=self.foods,
        )
        self.assertEqual(code, 200)
        self.assertEqual(round(sum(x["grams"] for x in res["ingredients"])), 420)
        self.assertTrue(all(x.get("matchedFoodId") for x in res["ingredients"]))
        self.assertEqual(len(res["alternatives"]), 2)
        self.assertEqual(len(res["clarifyingQuestions"]), 1)

    def test_analyze_photo_blurry_handling(self):
        def blurry_ai(*args, **kwargs):
            return {
                "dishName": "Неизвестное блюдо",
                "dishCategory": "homeStyle",
                "cookingMethod": "unknown",
                "confidence": 0.25,
                "isBlurryOrUnreadable": True,
                "unreadableReason": "Изображение смазано, тарелка вне фокуса.",
                "hasHiddenOilOrSauce": False,
                "ingredients": [],
                "alternatives": [],
                "clarifyingQuestions": ["Сделайте фото при лучшем освещении"],
            }

        code, res = backend.analyze_photo_request(
            {"consentGranted": True, "imageBase64": "ZmFrZQ==", "totalGrams": 250},
            model_caller=blurry_ai,
            foods=self.foods,
        )
        self.assertEqual(code, 200)
        self.assertTrue(res["isBlurryOrUnreadable"])

    def test_analyze_label_and_text(self):
        code_l, res_l = backend.analyze_label_request(
            {"consentGranted": True, "imageBase64": "ZmFrZQ=="},
            model_caller=lambda *a, **kw: {
                "name": "Творог 5%",
                "brand": "Ферма",
                "kcalPer100g": 121,
                "proteinPer100g": 17.2,
                "fatPer100g": 5.0,
                "carbsPer100g": 1.8,
                "fiberPer100g": 0.0,
                "servingGrams": 180,
                "allergens": ["dairy"],
                "confidence": 0.94,
                "isUnreadable": False,
                "unreadableReason": "",
            },
        )
        self.assertEqual(code_l, 200)
        self.assertEqual(res_l["kcalPer100g"], 121)

        code_t, res_t = backend.analyze_text_request(
            {"consentGranted": True, "text": "курица 150г и рис 150г"},
            model_caller=lambda *a, **kw: {
                "dishName": "Курица с рисом",
                "cookingMethod": "boiled",
                "ingredients": [
                    {"nameRu": "Куриная грудка", "grams": 150, "state": "cooked"},
                    {"nameRu": "Рис белый варёный", "grams": 150, "state": "cooked"},
                ],
            },
        )
        self.assertEqual(code_t, 200)
        self.assertEqual(len(res_t["ingredients"]), 2)

    def test_offline_taxonomy_and_float16_prototypes(self):
        import json
        import math
        import struct

        tax_path = os.path.join(ROOT, "docs", "data", "food_taxonomy.json")
        meta_path = os.path.join(ROOT, "docs", "data", "food_prototypes_meta.json")
        bin_path = os.path.join(ROOT, "docs", "data", "food_prototypes_f16.bin")

        with open(tax_path, encoding="utf-8") as f1:
            tax = json.load(f1)
        with open(meta_path, encoding="utf-8") as f2:
            meta = json.load(f2)
        food_ids = {f["id"] for f in self.foods}

        self.assertGreaterEqual(len(tax["classes"]), 350)
        self.assertGreaterEqual(meta.get("version", 0), 3)
        cal = meta.get("calibration", {})
        for k in ("intercept", "wMargin", "wSim", "wAgree", "primaryWeight", "secondaryWeight"):
            self.assertIn(k, cal)
        self.assertEqual(len({c["id"] for c in tax["classes"]}), len(tax["classes"]))
        for cl in tax["classes"]:
            if "foodId" in cl:
                self.assertIn(cl["foodId"], food_ids)
            if "components" in cl:
                for comp in cl["components"]:
                    self.assertIn(comp["foodId"], food_ids)

        with open(os.path.join(ROOT, "Atlet", "Resources", "SeedData", "food_taxonomy.json"), encoding="utf-8") as native:
            self.assertEqual(json.load(native)["classes"], tax["classes"])
        self.assertEqual(meta["classIds"], [item["id"] for item in tax["classes"]])
        self.assertEqual(meta["specialProbeIds"], ["__packaged__", "__non_food__"])
        for path, dim in [
            (bin_path, meta["dim"]),
            (os.path.join(ROOT, "docs", "data", "food_prototypes_siglip2_f16.bin"), meta["secondaryEncoder"]["dim"]),
        ]:
            with open(path, "rb") as bf:
                raw_bytes = bf.read()
            self.assertEqual(len(raw_bytes), meta["rows"] * dim * 2)
            for row in struct.iter_unpack(f"<{dim}e", raw_bytes):
                self.assertAlmostEqual(math.sqrt(sum(x * x for x in row)), 1, delta=0.02)

        # Test hybrid cloud endpoint accepting localHypothesis
        captured_prompts = []
        def mock_hyp_caller(prompt, **kw):
            captured_prompts.append(prompt)
            return {
                "dishName": "Курица с гречкой",
                "dishCategory": "russian_home",
                "cookingMethod": "baked",
                "confidence": 0.91,
                "isBlurryOrUnreadable": False,
                "hasHiddenOilOrSauce": False,
                "ingredients": [
                    {"nameRu": "Куриная грудка", "canonicalFoodIdHint": "chicken_breast_cooked", "estimatedSharePercent": 50, "state": "cooked"},
                    {"nameRu": "Гречка отварная", "canonicalFoodIdHint": "buckwheat_cooked", "estimatedSharePercent": 50, "state": "cooked"},
                ],
                "alternatives": [],
                "clarifyingQuestions": [],
            }
        code_h, out_h = backend.analyze_photo_request(
            {
                "consentGranted": True,
                "imageBase64": "ZmFrZQ==",
                "totalGrams": 350,
                "localHypothesis": {"dishName": "Индейка с гречкой", "confidence": 0.61, "alternatives": ["Курица с гречкой"]},
            },
            model_caller=mock_hyp_caller,
            foods=self.foods,
        )
        self.assertEqual(code_h, 200)
        self.assertIn("Индейка с гречкой", captured_prompts[0])
        self.assertEqual(round(sum(x["grams"] for x in out_h["ingredients"])), 350)

    def test_cloud_profile_sync_and_pull(self):
        import hashlib
        import tempfile

        sync_key = hashlib.sha256(b"atlet_sync_v1:artem:pass1234").hexdigest()
        with tempfile.TemporaryDirectory() as tmpdir:
            code_no_consent, _ = backend.sync_profile_request(
                {"consentGranted": False, "syncKey": sync_key, "payload": {"profile": {"name": "Артём"}}},
                store_dir=tmpdir,
            )
            self.assertEqual(code_no_consent, 403)

            code_bad_key, _ = backend.sync_profile_request(
                {"consentGranted": True, "syncKey": "../evil", "payload": {"profile": {"name": "Артём"}}},
                store_dir=tmpdir,
            )
            self.assertEqual(code_bad_key, 400)

            code_push, res_push = backend.sync_profile_request(
                {
                    "consentGranted": True,
                    "syncKey": sync_key,
                    "username": "artem",
                    "displayName": "Артём",
                    "appVersion": "2.4.0",
                    "payload": {"profile": {"name": "Артём"}, "sessions": [{"id": "s1"}], "nutritionEntries": [{"id": "n1"}]},
                },
                store_dir=tmpdir,
            )
            self.assertEqual(code_push, 200)
            self.assertTrue(res_push["ok"])

            code_pull, res_pull = backend.pull_profile_request(
                {"consentGranted": True, "syncKey": sync_key},
                store_dir=tmpdir,
            )
            self.assertEqual(code_pull, 200)
            self.assertEqual(res_pull["payload"]["profile"]["name"], "Артём")
            self.assertEqual(len(res_pull["payload"]["sessions"]), 1)

            code_miss, _ = backend.pull_profile_request(
                {"consentGranted": True, "syncKey": "0" * 64},
                store_dir=tmpdir,
            )
            self.assertEqual(code_miss, 404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
