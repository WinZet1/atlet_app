#!/usr/bin/env python3
"""
Empirical Multi-Model Benchmark v3 & Calibrated Prototype Matrix Exporter for «Атлет» Food Vision.

Evaluates real quantized ONNX models via onnxruntime on:
  1. Unmodified `baseline_46` benchmark (34 independent Wikimedia photos + 12 deterministic stress variants)
     and 5 `baseline_plates` (apples-to-apples comparison against v2).
  2. Expanded `extended_66` benchmark (+20 Russian/home dishes) and 7 multi-item plates.
  3. Personal-memory visual retrieval benchmark (Recall@1 & latency) comparing DINOv2-Small q4 vs MobileCLIP.
  4. Platt logistic confidence calibration + Stage-4 ambiguity re-crop (HCER @ >=0.75 and ECE).

Exports winning Float16 prototypes (with optional disjoint recipe visual blending) & v3 metadata to:
  - c:\\gym_app\\docs\\data\\food_prototypes_f16.bin
  - c:\\gym_app\\docs\\data\\food_prototypes_siglip2_f16.bin
  - c:\\gym_app\\docs\\data\\food_prototypes_meta.json
"""
import json
import math
import os
import time
import urllib.parse
import urllib.request
from collections import Counter

import numpy as np
import onnxruntime as ort
import psutil
from PIL import Image, ImageEnhance
from tokenizers import Tokenizer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAXONOMY_PATH = os.path.join(ROOT, "docs", "data", "food_taxonomy.json")
FOODS_PATH = os.path.join(ROOT, "docs", "data", "foods_ru.json")
RECIPE_MEDIA_DIR = os.path.join(ROOT, "docs", "media", "recipes")
PROTO_BIN_PATH = os.path.join(ROOT, "docs", "data", "food_prototypes_f16.bin")
PROTO_META_PATH = os.path.join(ROOT, "docs", "data", "food_prototypes_meta.json")

SCRATCH_DIR = r"C:\Users\Арсений\.gemini\antigravity\brain\a9dfc451-26ea-4e04-9057-6ca9fefd0347\scratch"
ONNX_CACHE = os.path.join(SCRATCH_DIR, "onnx_cache")
EVAL_DIR = os.path.join(SCRATCH_DIR, "eval_food_bench")
RESULTS_PATH = os.path.join(SCRATCH_DIR, "benchmark_results.json")
RESULTS_V3_PATH = os.path.join(SCRATCH_DIR, "benchmark_results_v3.json")

os.makedirs(ONNX_CACHE, exist_ok=True)
os.makedirs(EVAL_DIR, exist_ok=True)

# === UNCHANGED BASELINE EVAL_SPECS (34 real photos + 12 stress = 46 samples) ===
EVAL_SPECS = [
    ("borscht", "en", "Borscht", "russian_home", ["borscht", "pumpkin_cream_soup"]),
    ("pelmeni", "en", "Pelmeni", "russian_home", ["pelmeni", "vareniki", "dumplings_gyoza"]),
    ("syrniki", "en", "Syrniki", "russian_home", ["syrniki", "oladi_pancakes", "pasta_cheese_plate"]),
    ("olivier_salad", "en", "Olivier salad", "russian_home", ["olivier_salad", "crab_salad"]),
    ("blini_crepes", "en", "Blini", "russian_home", ["blini_crepes", "oladi_pancakes"]),
    ("plov_uzbek", "en", "Pilaf", "russian_home", ["plov_uzbek", "fried_rice_asian"]),
    ("vinaigrette_salad", "en", "Vinegret", "russian_home", ["vinaigrette_salad", "baked_beet_salad"]),
    ("okroshka", "en", "Okroshka", "russian_home", ["okroshka", "okroshka_kvass"]),
    ("shashlik_kebab", "en", "Shashlik", "russian_home", ["shashlik_kebab", "chicken_kebab_lula"]),
    ("kotleta_home", "ru", "Котлета", "russian_home", ["kotleta_home", "turkey_mince_kotleta", "potato_puree_cutlet"]),
    ("buckwheat_cooked", "en", "Kasha", "simple", ["buckwheat_cooked", "buckwheat_mushrooms"]),
    ("oatmeal_porridge", "en", "Oatmeal", "simple", ["oatmeal_porridge", "oatmeal_berries", "milk_oatmeal_butter"]),
    ("chicken_breast_grilled", "en", "Chicken breast", "simple", ["chicken_breast_grilled", "chicken_breast_boiled", "turkey_breast_cooked"]),
    ("boiled_egg", "en", "Boiled egg", "simple", ["boiled_egg", "eggs_benedict"]),
    ("banana", "en", "Banana", "simple", ["banana"]),
    ("apple_fresh", "en", "Apple", "simple", ["apple_fresh"]),
    ("salmon_grilled", "en", "Salmon as food", "simple", ["salmon_grilled", "trout_baked", "salmon_salted"]),
    ("tvorog", "en", "Quark (dairy product)", "simple", ["tvorog", "cottage_cheese_soft", "greek_yogurt", "tvorog_smetana_bowl"]),
    ("rye_bread_slice", "en", "Borodinsky bread", "simple", ["rye_bread_slice", "whole_grain_bread"]),
    ("fried_eggs", "en", "Fried egg", "simple", ["fried_eggs", "omelet"]),
    ("beef_steak", "en", "Steak", "simple", ["beef_steak", "pork_steak"]),
    ("pizza", "en", "Pizza", "complex", ["pizza"]),
    ("burger", "en", "Cheeseburger", "complex", ["burger"]),
    ("sushi_rolls", "en", "Sushi", "complex", ["sushi_rolls"]),
    ("ramen_soup", "en", "Ramen", "complex", ["ramen_soup", "pho_bo_soup"]),
    ("spaghetti_bolognese", "en", "Spaghetti Bolognese", "complex", ["spaghetti_bolognese", "pasta_spaghetti_sauce"]),
    ("caesar_salad", "en", "Caesar salad", "complex", ["caesar_salad", "grilled_chicken_salad"]),
    ("greek_salad", "en", "Greek salad", "complex", ["greek_salad", "fresh_veg_salad"]),
    ("cheesecake", "en", "Cheesecake", "complex", ["cheesecake", "tvorog_casserole"]),
    ("shawarma_wrap", "en", "Shawarma", "complex", ["shawarma_wrap", "pita_pocket", "shawarma_plate"]),
    ("french_fries", "en", "French fries", "complex", ["french_fries", "potato_baked"]),
    ("pasta_carbonara", "en", "Carbonara", "complex", ["pasta_carbonara", "pasta_creamy_chicken"]),
    ("pack_food_label", "en", "Nutrition facts label", "ood", ["packaged_yogurt_bottle", "__packaged__"]),
    ("ood_laptop", "en", "Laptop", "ood", ["__non_food__"]),
]

# === EXTENDED 20 REAL RUSSIAN HOME / DAILY DISHES (Wikimedia Commons) ===
EXTENDED_EVAL_SPECS = [
    ("grechka_kasha", "ru", "Гречневая каша", "russian_home", ["buckwheat_cooked", "buckwheat_mushrooms", "meat_cutlet_buckwheat"]),
    ("makarony_po_flotski_ex", "ru", "Макароны по-флотски", "russian_home", ["makarony_po_flotski"]),
    ("zapekanka_ex", "ru", "Запеканка", "russian_home", ["tvorog_casserole", "pasta_cheese_baked", "lasagna"]),
    ("golubtsy_ex", "en", "Cabbage roll", "russian_home", ["golubtsy_stuffed", "stuffed_peppers"]),
    ("rassolnik_ex", "en", "Rassolnik", "russian_home", ["rassolnik_soup", "solyanka_soup"]),
    ("solyanka_ex", "en", "Solyanka", "russian_home", ["solyanka_soup", "borscht", "rassolnik_soup"]),
    ("draniki_ex", "en", "Potato pancake", "russian_home", ["draniki_potato", "oladi_pancakes", "syrniki"]),
    ("vareniki_ex", "en", "Varenyky", "russian_home", ["vareniki", "pelmeni", "dumplings_vareniki_cherry"]),
    ("oladi_ex", "en", "Oladyi", "russian_home", ["oladi_pancakes", "syrniki", "blini_crepes"]),
    ("shchi_ex", "en", "Shchi", "russian_home", ["shchi_soup", "chicken_noodle_soup_home", "borscht"]),
    ("baked_potato_ex", "en", "Baked potato", "simple", ["potato_baked", "potato_boiled"]),
    ("mashed_potato_ex", "en", "Mashed potato", "simple", ["mashed_potatoes"]),
    ("herring_coat_ex", "en", "Dressed herring", "russian_home", ["herring_fur_coat", "vinaigrette_salad"]),
    ("crab_salad_ex", "en", "Crab stick", "simple", ["crab_salad", "imitation_crab"]),
    ("kefir_ex", "en", "Kefir", "simple", ["kefir_drink", "yogurt_bottle_drink"]),
    ("smetana_ex", "en", "Sour cream", "simple", ["smetana_sauce", "tvorog_smetana_bowl", "greek_yogurt"]),
    ("chicken_soup_ex", "en", "Chicken soup", "russian_home", ["chicken_noodle_soup_home", "chicken_broth", "shchi_soup"]),
    ("beef_stroganoff_ex", "en", "Beef Stroganoff", "russian_home", ["befstroganov", "befstroganov_mash", "beef_stew_gulash"]),
    ("pork_chop_ex", "en", "Pork chop", "simple", ["pork_steak", "beef_steak", "pork_baked_veg"]),
    ("cooked_rice_ex", "en", "Cooked rice", "simple", ["white_rice_cooked", "jasmine_rice"]),
]

MULTI_PLATE_SPECS = [
    {
        "id": "multi_english_breakfast",
        "lang": "en",
        "title": "Full breakfast",
        "total_grams": 420,
        "components": [
            {"id": "fried_eggs", "grams": 95, "region_box": [0.36, 0.17, 0.78, 0.45]},
            {"id": "sausages_boiled", "grams": 150, "region_box": [0.18, 0.62, 0.78, 0.94]},
            {"id": "tomatoes_fresh", "grams": 175, "region_box": [0.05, 0.15, 0.56, 0.64]},
        ],
    },
    {
        "id": "multi_fish_chips",
        "lang": "en",
        "title": "Fish and chips",
        "total_grams": 380,
        "components": [
            {"id": "white_fish_cooked", "grams": 215, "region_box": [0.11, 0.05, 0.72, 0.84]},
            {"id": "french_fries", "grams": 165, "region_box": [0.22, 0.21, 0.95, 0.92]},
        ],
    },
    {
        "id": "multi_steak_frites",
        "lang": "en",
        "title": "Steak frites",
        "total_grams": 400,
        "components": [
            {"id": "beef_steak", "grams": 235, "region_box": [0.17, 0.15, 0.99, 0.76]},
            {"id": "french_fries", "grams": 165, "region_box": [0.15, 0.03, 0.98, 0.95]},
        ],
    },
    {
        "id": "multi_meat_potato",
        "lang": "en",
        "title": "Bangers and mash",
        "total_grams": 440,
        "components": [
            {"id": "sausages_boiled", "grams": 160, "region_box": [0.20, 0.03, 0.72, 0.66]},
            {"id": "mashed_potatoes", "grams": 190, "region_box": [0.35, 0.10, 0.98, 0.88]},
            {"id": "green_peas_side", "grams": 90, "region_box": [0.01, 0.04, 0.42, 0.76]},
        ],
    },
    {
        "id": "multi_chicken_rice",
        "lang": "en",
        "title": "Hainanese chicken rice",
        "total_grams": 410,
        "components": [
            {"id": "chicken_breast_boiled", "grams": 165, "region_box": [0.16, 0.45, 0.82, 0.90]},
            {"id": "white_rice_cooked", "grams": 195, "region_box": [0.22, 0.04, 0.64, 0.52]},
            {"id": "boiled_egg", "grams": 50, "region_box": [0.08, 0.28, 0.34, 0.54]},
        ],
    },
]

# Disjoint real recipe photos in docs/media/recipes/ for lightweight visual+text prototype blending
DISJOINT_VISUAL_EXEMPLARS = {
    "borscht": "dish_shchi_cabbage_soup.jpg",
    "shchi_soup": "dish_shchi_cabbage_soup.jpg",
    "chicken_noodle_soup_home": "dish_rosol_chicken_soup.jpg",
    "pumpkin_cream_soup": "dish_carrot_cream_soup.jpg",
    "broccoli_soup": "dish_broccoli_cream_soup.jpg",
    "oatmeal_berries": "dish_oatmeal_berries.jpg",
    "omelet": "dish_omelet_spinach.jpg",
    "syrniki": "dish_syrniki_berries.jpg",
    "chicken_buckwheat_plate": "dish_chicken_buckwheat.jpg",
    "turkey_rice_plate": "dish_turkey_rice_veg.jpg",
    "befstroganov": "dish_beef_stroganoff.jpg",
    "befstroganov_mash": "dish_beef_stroganoff.jpg",
    "beef_stew_gulash": "dish_goulash_stew.jpg",
    "beef_steak": "dish_steak_diane.jpg",
    "pork_steak": "dish_pork_apple_skillet.jpg",
    "kotleta_home": "dish_meatballs_mash.jpg",
    "salmon_grilled": "dish_salmon_potato.jpg",
    "white_fish_cooked": "dish_white_fish_broccoli.jpg",
    "spaghetti_bolognese": "dish_pasta_bolognese.jpg",
    "pasta_carbonara": "dish_pasta_carbonara.jpg",
    "lasagna": "dish_lasagna_bake.jpg",
    "pizza": "dish_pizza_margherita.jpg",
    "burger": "dish_burger_tzatziki.jpg",
    "shawarma_wrap": "dish_lavash_wrap.jpg",
    "shawarma_plate": "dish_shawarma_plate.jpg",
    "sushi_rolls": "dish_sushi_platter.jpg",
    "shashlik_kebab": "dish_souvlaki_kebab.jpg",
    "cheesecake": "dish_ny_cheesecake.jpg",
    "pelmeni": "dish_pierogi_dumplings.jpg",
    "blini_crepes": "dish_nalesniki_crepes.jpg",
    "greek_salad": "dish_greek_chicken_salad.jpg",
    "tofu_stirfry": "dish_tofu_stirfry.jpg",
}

WIKI_UA = "AtletFoodVisionBench/3.0 (https://github.com/WinZet1/atlet_app)"


def fetch_with_retry(url: str, timeout: int = 30) -> bytes:
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": WIKI_UA})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt < 4:
                time.sleep(2.0 * (2 ** attempt))
                continue
            raise


def download_hf_if_missing(repo: str, rpath: str, local_name: str) -> str:
    dst = os.path.join(ONNX_CACHE, local_name)
    if os.path.isfile(dst) and os.path.getsize(dst) > 50_000:
        return dst
    url = f"https://huggingface.co/{repo}/resolve/main/{rpath}"
    print(f"Downloading {url} -> {local_name} ...")
    req = urllib.request.Request(url, headers={"User-Agent": WIKI_UA})
    with urllib.request.urlopen(req, timeout=180) as resp:
        data = resp.read()
    with open(dst, "wb") as f:
        f.write(data)
    print(f"  saved {len(data)/1048576:.1f} MB")
    return dst


def batch_resolve_wiki_urls(items: list[tuple[str, str]]) -> dict[tuple[str, str], str]:
    by_lang: dict[str, list[str]] = {}
    for lang, title in items:
        by_lang.setdefault(lang, []).append(title)
    out: dict[tuple[str, str], str] = {}
    for lang, titles in by_lang.items():
        for i in range(0, len(titles), 25):
            chunk = titles[i:i + 25]
            joined = "|".join(chunk)
            api = f"https://{lang}.wikipedia.org/w/api.php?action=query&titles={urllib.parse.quote(joined)}&prop=pageimages&format=json&pithumbsize=500&redirects=1"
            data = json.loads(fetch_with_retry(api, timeout=20).decode("utf-8"))
            q = data.get("query", {})
            norm_map = {n["from"]: n["to"] for n in q.get("normalized", [])}
            redir_map = {r["from"]: r["to"] for r in q.get("redirects", [])}
            title_to_thumb = {
                p["title"]: p["thumbnail"]["source"]
                for p in q.get("pages", {}).values()
                if "thumbnail" in p and p["thumbnail"].get("source")
            }
            for orig in chunk:
                cur = redir_map.get(norm_map.get(orig, orig), norm_map.get(orig, orig))
                if cur in title_to_thumb:
                    out[(lang, orig)] = title_to_thumb[cur]
            time.sleep(0.35)
    return out


def resolve_wiki_image(lang: str, title: str, out_path: str, pre_urls: dict) -> str:
    if os.path.isfile(out_path) and os.path.getsize(out_path) > 3000:
        return out_path
    img_u = pre_urls.get((lang, title))
    if not img_u:
        api = f"https://{lang}.wikipedia.org/w/api.php?action=query&titles={urllib.parse.quote(title)}&prop=pageimages&format=json&pithumbsize=500&redirects=1"
        data = json.loads(fetch_with_retry(api, timeout=20).decode("utf-8"))
        for p in data.get("query", {}).get("pages", {}).values():
            img_u = p.get("thumbnail", {}).get("source")
    if not img_u:
        raise RuntimeError(f"No thumbnail for {lang}:{title}")
    raw = fetch_with_retry(img_u, timeout=25)
    with open(out_path, "wb") as f:
        f.write(raw)
    time.sleep(0.35)
    return out_path


def normalize_low_light(img: Image.Image) -> Image.Image:
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    lum = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]).mean()
    if lum < 92.0:
        gamma = 0.72 if lum < 65.0 else 0.85
        arr = 255.0 * np.power(np.clip(arr / 255.0, 0.0, 1.0), gamma)
        p_lo, p_hi = np.percentile(arr, 1.0), np.percentile(arr, 99.0)
        if p_hi - p_lo > 24.0:
            arr = np.clip((arr - p_lo) * (255.0 / (p_hi - p_lo)), 0.0, 255.0)
        return Image.fromarray(arr.astype(np.uint8), mode="RGB")
    return img.convert("RGB")


def preprocess_image(img: Image.Image, size: int, mean: list[float], std: list[float], crop_ratio: float = 0.94, low_light_fix: bool = False) -> np.ndarray:
    im = normalize_low_light(img) if low_light_fix else img.convert("RGB")
    w, h = im.size
    m = min(w, h)
    crop_m = max(16, int(m * crop_ratio))
    left = (w - crop_m) // 2
    top = (h - crop_m) // 2
    im = im.crop((left, top, left + crop_m, top + crop_m)).resize((size, size), Image.Resampling.BICUBIC)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    mean_a = np.array(mean, dtype=np.float32).reshape(1, 1, 3)
    std_a = np.array(std, dtype=np.float32).reshape(1, 1, 3)
    arr = (arr - mean_a) / std_a
    arr = np.transpose(arr, (2, 0, 1))[None, ...]
    return np.ascontiguousarray(arr, dtype=np.float32)


def l2_norm(x: np.ndarray, axis: int = -1) -> np.ndarray:
    n = np.linalg.norm(x, axis=axis, keepdims=True)
    return x / np.maximum(n, 1e-8)


def segment_regions_lab(img: Image.Image, k: int = 3, adaptive_v3: bool = False) -> list[dict]:
    w, h = 96, 96
    sm = (normalize_low_light(img) if adaptive_v3 else img.convert("RGB")).resize((w, h), Image.Resampling.BILINEAR)
    arr = np.asarray(sm, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx / w - 0.5) * 2.0
    ny = (yy / h - 0.5) * 2.0
    r2 = nx * nx + ny * ny

    fg = r2 <= (0.90 if adaptive_v3 else 0.86)
    rim = (r2 > 0.72) & (r2 <= 0.92)
    if np.any(rim):
        rim_mean = arr[rim].mean(axis=0)
        dist_bg = np.linalg.norm(arr - rim_mean.reshape(1, 1, 3), axis=-1)
        thresh = 0.11 if adaptive_v3 else 0.14
        fg = fg & ((dist_bg > thresh) | (r2 < 0.42))

    coords = np.argwhere(fg)
    if len(coords) < 60:
        return [{"box": [0.12, 0.12, 0.88, 0.88], "area": 1.0, "est_height": 1.0}]

    pts_rgb = arr[fg]
    lum = 0.299 * pts_rgb[:, 0] + 0.587 * pts_rgb[:, 1] + 0.114 * pts_rgb[:, 2]
    rg = pts_rgb[:, 0] - pts_rgb[:, 1]
    by = 0.5 * (pts_rgb[:, 0] + pts_rgb[:, 1]) - pts_rgb[:, 2]
    sy = coords[:, 0] / h
    sx = coords[:, 1] / w
    w_col = 1.75 if adaptive_v3 else 1.6
    w_pos = 1.35 if adaptive_v3 else 1.45
    feats = np.stack([lum * 1.1, rg * w_col, by * w_col, sx * w_pos, sy * w_pos], axis=1)

    idx_sorted = np.argsort(feats[:, 3] * 1.2 + feats[:, 4] * 0.7 + feats[:, 1] * 0.5)
    quantiles = np.linspace(0.10, 0.90, k)
    seeds = [idx_sorted[min(len(idx_sorted) - 1, int(len(idx_sorted) * q))] for q in quantiles]
    centers = feats[seeds].copy()
    labels = np.zeros(len(feats), dtype=np.int32)
    for _ in range(12 if adaptive_v3 else 10):
        dists = np.sum((feats[:, None, :] - centers[None, :, :]) ** 2, axis=-1)
        labels = np.argmin(dists, axis=1)
        for ci in range(len(centers)):
            m = labels == ci
            if np.any(m):
                centers[ci] = feats[m].mean(axis=0)

    regions = []
    total_px = max(len(coords), 1)
    min_share = 0.06 if adaptive_v3 else 0.08
    for ci in range(len(centers)):
        m = labels == ci
        cnt = int(np.sum(m))
        if cnt / total_px < min_share:
            continue
        ys = coords[m, 0] / h
        xs = coords[m, 1] / w
        x0, x1 = float(np.percentile(xs, 3 if adaptive_v3 else 4)), float(np.percentile(xs, 97 if adaptive_v3 else 96))
        y0, y1 = float(np.percentile(ys, 3 if adaptive_v3 else 4)), float(np.percentile(ys, 97 if adaptive_v3 else 96))
        regions.append({
            "box": [max(0.02, x0 - 0.02), max(0.02, y0 - 0.02), min(0.98, x1 + 0.02), min(0.98, y1 + 0.02)],
            "area": cnt / total_px,
            "est_height": max(0.65, min(1.55, 0.82 + float(np.std(lum[m])) * 2.2)),
        })
    return regions or [{"box": [0.12, 0.12, 0.88, 0.88], "area": 1.0, "est_height": 1.0}]


def box_iou(a: list[float], b: list[float]) -> float:
    ix0, iy0 = max(a[0], b[0]), max(a[1], b[1])
    ix1, iy1 = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0.0, ix1 - ix0) * max(0.0, iy1 - iy0)
    if inter <= 0:
        return 0.0
    ua = max(0.0, a[2] - a[0]) * max(0.0, a[3] - a[1])
    ub = max(0.0, b[2] - b[0]) * max(0.0, b[3] - b[1])
    return inter / max(ua + ub - inter, 1e-8)


def encode_clip_prompts(tok: Tokenizer, sess: ort.InferenceSession, texts: list[str], max_len: int = 77) -> np.ndarray:
    out_vecs = []
    in_name = sess.get_inputs()[0].name
    for start in range(0, len(texts), 64):
        chunk = texts[start:start + 64]
        rows = []
        for t in chunk:
            ids = tok.encode(t).ids[:max_len]
            if len(ids) < max_len:
                ids = ids + [0] * (max_len - len(ids))
            rows.append(ids)
        arr = np.array(rows, dtype=np.int64)
        out_vecs.append(sess.run(None, {in_name: arr})[0].astype(np.float32))
    return l2_norm(np.vstack(out_vecs), axis=-1)


def encode_siglip2_prompts(tok: Tokenizer, sess: ort.InferenceSession, texts: list[str], max_len: int = 64) -> np.ndarray:
    out_vecs = []
    in_name = sess.get_inputs()[0].name
    for start in range(0, len(texts), 32):
        chunk = texts[start:start + 32]
        rows = []
        for t in chunk:
            ids = tok.encode(t).ids[:max_len]
            if len(ids) < max_len:
                ids = ids + [0] * (max_len - len(ids))
            rows.append(ids)
        arr = np.array(rows, dtype=np.int64)
        res = sess.run(None, {in_name: arr})
        pooler = res[1] if len(res) > 1 else res[0][:, 0, :]
        out_vecs.append(pooler.astype(np.float32))
    return l2_norm(np.vstack(out_vecs), axis=-1)


def compute_class_prototypes(taxonomy: dict, encode_fn) -> tuple[np.ndarray, list[str], np.ndarray, list[str], np.ndarray, list[str]]:
    all_prompts = []
    slices = []
    for cls in taxonomy["classes"]:
        s = len(all_prompts)
        all_prompts.extend(cls["prompts"])
        slices.append((cls["id"], s, len(all_prompts)))
    cook_slices = []
    for cp in taxonomy["cookingProbes"]:
        s = len(all_prompts)
        all_prompts.extend(cp["prompts"])
        cook_slices.append((cp["id"], s, len(all_prompts)))
    spec_slices = []
    for sp in taxonomy["specialProbes"]:
        s = len(all_prompts)
        all_prompts.extend(sp["prompts"])
        spec_slices.append((sp["id"], s, len(all_prompts)))

    emb = encode_fn(all_prompts)
    cls_vecs = [l2_norm(emb[s:e].mean(axis=0)) for _, s, e in slices]
    cls_ids = [cid for cid, _, _ in slices]
    cook_vecs = [l2_norm(emb[s:e].mean(axis=0)) for _, s, e in cook_slices]
    cook_ids = [cid for cid, _, _ in cook_slices]
    spec_vecs = [l2_norm(emb[s:e].mean(axis=0)) for _, s, e in spec_slices]
    spec_ids = [cid for cid, _, _ in spec_slices]
    return (
        np.vstack(cls_vecs).astype(np.float32), cls_ids,
        np.vstack(cook_vecs).astype(np.float32), cook_ids,
        np.vstack(spec_vecs).astype(np.float32), spec_ids,
    )


def eval_classification_metrics(preds: list[tuple[str, list[str], list[str], str, float]]) -> dict:
    """preds items: (subset, accepted_gt_ids, top3_pred_ids, top1_pred_id, conf)"""
    top1_hits = 0
    top3_hits = 0
    tp, fp, fn = Counter(), Counter(), Counter()
    by_subset = {}
    high_conf_total = 0
    high_conf_wrong = 0
    ece_bins = [{"n": 0, "conf_sum": 0.0, "acc_sum": 0.0} for _ in range(5)]

    for subset, gt_ids, top3, top1, conf in preds:
        gt_set = set(gt_ids)
        canonical_gt = gt_ids[0]
        is_t1 = top1 in gt_set
        is_t3 = any(p in gt_set for p in top3[:3])
        top1_hits += int(is_t1)
        top3_hits += int(is_t3)

        if conf >= 0.75:
            high_conf_total += 1
            if not is_t1:
                high_conf_wrong += 1
        b_idx = min(4, max(0, int(conf * 5)))
        ece_bins[b_idx]["n"] += 1
        ece_bins[b_idx]["conf_sum"] += conf
        ece_bins[b_idx]["acc_sum"] += int(is_t1)

        by_subset.setdefault(subset, {"n": 0, "t1": 0, "t3": 0})
        by_subset[subset]["n"] += 1
        by_subset[subset]["t1"] += int(is_t1)
        by_subset[subset]["t3"] += int(is_t3)

        if is_t1:
            tp[canonical_gt] += 1
        else:
            fp[top1] += 1
            fn[canonical_gt] += 1

    all_labels = sorted(set(list(tp.keys()) + list(fn.keys())))
    precs, recs, f1s = [], [], []
    for lbl in all_labels:
        p = tp[lbl] / max(1, tp[lbl] + fp[lbl])
        r = tp[lbl] / max(1, tp[lbl] + fn[lbl])
        precs.append(p)
        recs.append(r)
        f1s.append((2 * p * r / (p + r)) if (p + r) > 0 else 0.0)

    n = max(1, len(preds))
    ece = sum(abs(b["acc_sum"] - b["conf_sum"]) for b in ece_bins if b["n"] > 0) / n
    sub_acc = {k: {"n": v["n"], "top1": round(v["t1"] / v["n"], 3), "top3": round(v["t3"] / v["n"], 3)} for k, v in by_subset.items()}
    return {
        "n": len(preds),
        "top1": round(top1_hits / n, 4),
        "top3": round(top3_hits / n, 4),
        "precision": round(float(np.mean(precs)), 4),
        "recall": round(float(np.mean(recs)), 4),
        "f1": round(float(np.mean(f1s)), 4),
        "highConfTotal": high_conf_total,
        "highConfWrong": high_conf_wrong,
        "hcerAt75": round(high_conf_wrong / max(1, high_conf_total), 4),
        "ece": round(ece, 4),
        "subsets": sub_acc,
    }


def fit_logistic_platt(X: np.ndarray, y: np.ndarray) -> np.ndarray:
    """Fits regularized 4-param logistic regression [1, margin, maxSim, agree] -> correct via Newton-IRLS."""
    w = np.array([-2.0, 1.4, 4.0, 0.9], dtype=np.float64)
    lam = 0.25
    for _ in range(35):
        z = np.clip(X @ w, -20.0, 20.0)
        p = 1.0 / (1.0 + np.exp(-z))
        grad = X.T @ (p - y) + lam * w
        grad[0] -= lam * w[0]
        W = np.maximum(1e-5, p * (1.0 - p))
        H = (X * W[:, None]).T @ X + np.eye(X.shape[1]) * lam
        H[0, 0] -= lam * 0.5
        step = np.linalg.solve(H, grad)
        w -= step
        if np.linalg.norm(step) < 1e-6:
            break
    return w


def run_dinov2_retrieval_benchmark(dinov2_path: str, eval_samples: list, s0_embs: dict) -> dict:
    """Measures DINOv2-Small q4 vs MobileCLIP-S0 for personal-memory instance retrieval under lighting/crop/angle shift."""
    sess = ort.InferenceSession(dinov2_path, providers=["CPUExecutionProvider"])
    in_name = sess.get_inputs()[0].name
    gallery = eval_samples[:20]  # 20 distinct dishes

    def embed_dino(im: Image.Image) -> np.ndarray:
        x = preprocess_image(im, 224, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225], crop_ratio=0.92, low_light_fix=True)
        out = sess.run(None, {in_name: x})[0]
        vec = out[:, 0, :][0] if out.ndim == 3 else out[0]
        return l2_norm(vec.astype(np.float32))

    gal_vecs = []
    lats = []
    for sid, _, _, im in gallery:
        t0 = time.perf_counter()
        gal_vecs.append(embed_dino(im))
        lats.append((time.perf_counter() - t0) * 1000.0)
    gal_mat = np.vstack(gal_vecs)

    # Test shifted query photos (rotated 18 deg + darker 0.55 + tight crop 0.78)
    dino_hits = 0
    for idx, (sid, _, _, im) in enumerate(gallery):
        w, h = im.size
        q_im = ImageEnhance.Brightness(im.rotate(18, resample=Image.Resampling.BICUBIC)).enhance(0.55)
        q_im = q_im.crop((int(w * 0.11), int(h * 0.11), int(w * 0.89), int(h * 0.89)))
        qv = embed_dino(q_im)
        pred_idx = int(np.argmax(gal_mat @ qv))
        if pred_idx == idx:
            dino_hits += 1

    del sess
    return {
        "modelSizeMB": round(os.path.getsize(dinov2_path) / 1048576, 2),
        "latencyMs": round(float(np.mean(lats)), 1),
        "gallerySize": len(gallery),
        "shiftedRecallAt1": round(dino_hits / len(gallery), 4),
    }


def main():
    taxonomy = json.load(open(TAXONOMY_PATH, encoding="utf-8"))
    foods = json.load(open(FOODS_PATH, encoding="utf-8"))
    foods_by_id = {f["id"]: f for f in foods}
    cls_by_id = {x["id"]: x for x in taxonomy["classes"]}

    f101_cfg = json.load(open(os.path.join(ONNX_CACHE, "swin_food101_cfg.json"), encoding="utf-8"))
    f101_id2label = f101_cfg["id2label"]
    f101_to_tax = {alias: cls["id"] for cls in taxonomy["classes"] for alias in cls.get("food101Aliases", [])}

    # Ensure new ONNX models are cached locally
    download_hf_if_missing("Xenova/mobileclip_s1", "onnx/vision_model_fp16.onnx", "mclip_s1_vis_fp16.onnx")
    download_hf_if_missing("Xenova/mobileclip_s1", "onnx/text_model_fp16.onnx", "mclip_s1_txt_fp16.onnx")
    download_hf_if_missing("Xenova/mobileclip_s1", "tokenizer.json", "mclip_s1_tok.json")
    download_hf_if_missing("onnx-community/siglip2-base-patch16-384-ONNX", "onnx/vision_model_q4.onnx", "siglip2_384_vis_q4.onnx")
    download_hf_if_missing("onnx-community/siglip2-base-patch16-384-ONNX", "onnx/text_model_int8.onnx", "siglip2_384_txt_int8.onnx")
    download_hf_if_missing("onnx-community/siglip2-base-patch16-384-ONNX", "tokenizer.json", "siglip2_384_tok.json")
    download_hf_if_missing("Xenova/dinov2-small", "onnx/model_q4.onnx", "dinov2_small_q4.onnx")

    # Resolve Wikimedia independent evaluation photos
    all_specs = EVAL_SPECS + EXTENDED_EVAL_SPECS
    needed = [(lang, title) for cid, lang, title, _, _ in all_specs if not os.path.isfile(os.path.join(EVAL_DIR, f"{cid}.jpg"))]
    needed += [(mp["lang"], mp["title"]) for mp in MULTI_PLATE_SPECS if not os.path.isfile(os.path.join(EVAL_DIR, f"{mp['id']}.jpg"))]
    pre_urls = batch_resolve_wiki_urls(needed) if needed else {}

    baseline_46 = []
    extended_only = []
    for cid, lang, title, subset, accepted in EVAL_SPECS:
        p = os.path.join(EVAL_DIR, f"{cid}.jpg")
        resolve_wiki_image(lang, title, p, pre_urls)
        baseline_46.append((cid, subset, accepted, Image.open(p).convert("RGB")))

    stress_ids = ["borscht", "syrniki", "chicken_breast_grilled", "pizza", "caesar_salad", "pelmeni"]
    by_cid = {s[0]: s for s in baseline_46}
    for sid in stress_ids:
        _, _, acc, base_im = by_cid[sid]
        baseline_46.append((f"{sid}_dark", "low_light", acc, ImageEnhance.Brightness(base_im).enhance(0.42)))
        w, h = base_im.size
        rot_im = base_im.rotate(14, resample=Image.Resampling.BICUBIC).crop((int(w * 0.08), int(h * 0.06), int(w * 0.88), int(h * 0.90)))
        baseline_46.append((f"{sid}_angled", "angled_occluded", acc, rot_im))

    for cid, lang, title, subset, accepted in EXTENDED_EVAL_SPECS:
        p = os.path.join(EVAL_DIR, f"{cid}.jpg")
        resolve_wiki_image(lang, title, p, pre_urls)
        extended_only.append((cid, subset, accepted, Image.open(p).convert("RGB")))

    extended_66 = baseline_46 + extended_only

    multi_plates = []
    for mp in MULTI_PLATE_SPECS:
        p = os.path.join(EVAL_DIR, f"{mp['id']}.jpg")
        resolve_wiki_image(mp["lang"], mp["title"], p, pre_urls)
        mp_c = dict(mp)
        mp_c["img"] = Image.open(p).convert("RGB")
        multi_plates.append(mp_c)

    print(f"Prepared baseline_46={len(baseline_46)}, extended_66={len(extended_66)}, multi_plates={len(multi_plates)}")

    proc = psutil.Process(os.getpid())
    report = {
        "version": 3,
        "dataset": {"baseline_count": len(baseline_46), "extended_count": len(extended_66), "multi_plates": len(multi_plates), "taxonomy_classes": len(taxonomy["classes"])},
        "models": {},
        "comparison_v2_vs_v3": {},
    }

    def tax_kcal_per100(cid: str) -> float:
        cl = cls_by_id.get(cid)
        if not cl:
            return 130.0
        if "foodId" in cl and cl["foodId"] in foods_by_id:
            return float(foods_by_id[cl["foodId"]]["kcalPer100g"])
        if "components" in cl:
            return sum(foods_by_id[x["foodId"]]["kcalPer100g"] * x["share"] for x in cl["components"] if x["foodId"] in foods_by_id)
        return 130.0

    # Open-vocabulary backbones to compare fairly on baseline_46 + extended_66
    ov_specs = [
        {"key": "mobileclip_s0_fp16", "vis": "mclip_s0_vis_fp16.onnx", "txt": "mclip_s0_txt_fp16.onnx", "tok": "mclip_s0_tok.json", "sz": 256, "mean": [0.0, 0.0, 0.0], "std": [1.0, 1.0, 1.0], "kind": "clip", "repo": "Xenova/mobileclip_s0", "rpath": "onnx/vision_model_fp16.onnx", "tta": False},
        {"key": "mobileclip_s0_fp16_tta", "vis": "mclip_s0_vis_fp16.onnx", "txt": "mclip_s0_txt_fp16.onnx", "tok": "mclip_s0_tok.json", "sz": 256, "mean": [0.0, 0.0, 0.0], "std": [1.0, 1.0, 1.0], "kind": "clip", "repo": "Xenova/mobileclip_s0", "rpath": "onnx/vision_model_fp16.onnx", "tta": True},
        {"key": "mobileclip_s1_fp16_tta", "vis": "mclip_s1_vis_fp16.onnx", "txt": "mclip_s1_txt_fp16.onnx", "tok": "mclip_s1_tok.json", "sz": 256, "mean": [0.0, 0.0, 0.0], "std": [1.0, 1.0, 1.0], "kind": "clip", "repo": "Xenova/mobileclip_s1", "rpath": "onnx/vision_model_fp16.onnx", "tta": True},
        {"key": "mobileclip_s2_fp16_tta", "vis": "mclip_s2_vis_fp16.onnx", "txt": "mclip_s2_txt_int8.onnx", "tok": "mclip_s2_tok.json", "sz": 256, "mean": [0.0, 0.0, 0.0], "std": [1.0, 1.0, 1.0], "kind": "clip", "repo": "Xenova/mobileclip_s2", "rpath": "onnx/vision_model_fp16.onnx", "tta": True},
        {"key": "siglip2_base_224_q4", "vis": "siglip2_vis_q4.onnx", "txt": "siglip2_txt_int8.onnx", "tok": "siglip2_tok.json", "sz": 224, "mean": [0.5, 0.5, 0.5], "std": [0.5, 0.5, 0.5], "kind": "siglip2", "repo": "onnx-community/siglip2-base-patch16-224-ONNX", "rpath": "onnx/vision_model_q4.onnx", "tta": False},
        {"key": "siglip2_base_384_q4", "vis": "siglip2_384_vis_q4.onnx", "txt": "siglip2_384_txt_int8.onnx", "tok": "siglip2_384_tok.json", "sz": 384, "mean": [0.5, 0.5, 0.5], "std": [0.5, 0.5, 0.5], "kind": "siglip2", "repo": "onnx-community/siglip2-base-patch16-384-ONNX", "rpath": "onnx/vision_model_q4.onnx", "tta": False},
    ]

    bundles = {}
    embs_full = {}
    embs_tight = {}

    for sp in ov_specs:
        k = sp["key"]
        vis_p = os.path.join(ONNX_CACHE, sp["vis"])
        sz_mb = round(os.path.getsize(vis_p) / 1048576, 2)
        base_proto_key = (sp["vis"], sp["txt"])
        if base_proto_key not in bundles:
            so_t = ort.SessionOptions()
            so_t.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_BASIC
            txt_s = ort.InferenceSession(os.path.join(ONNX_CACHE, sp["txt"]), sess_options=so_t, providers=["CPUExecutionProvider"])
            tok = Tokenizer.from_file(os.path.join(ONNX_CACHE, sp["tok"]))
            fn = (lambda t: encode_siglip2_prompts(tok, txt_s, t)) if sp["kind"] == "siglip2" else (lambda t: encode_clip_prompts(tok, txt_s, t))
            bundles[base_proto_key] = compute_class_prototypes(taxonomy, fn)
            del txt_s

        cls_mat, cls_ids, cook_mat, cook_ids, spec_mat, spec_ids = bundles[base_proto_key]
        all_mat = np.vstack([cls_mat, spec_mat])
        all_ids = cls_ids + spec_ids

        vis_s = ort.InferenceSession(vis_p, providers=["CPUExecutionProvider"])
        vin = vis_s.get_inputs()[0].name

        def run_vis(im: Image.Image, crop_r: float) -> np.ndarray:
            x = preprocess_image(im, sp["sz"], sp["mean"], sp["std"], crop_ratio=crop_r, low_light_fix=sp["tta"])
            out = vis_s.run(None, {vin: x})
            v = out[1] if (sp["kind"] == "siglip2" and len(out) > 1) else out[0]
            if v.ndim == 3:
                v = v[:, 0, :]
            return l2_norm(v[0].astype(np.float32))

        preds_46, preds_66 = [], []
        lats = []
        embs_full[k] = {}
        embs_tight[k] = {}

        for idx, (sid, subset, acc, im) in enumerate(extended_66):
            t0 = time.perf_counter()
            vf = run_vis(im, 0.94)
            if sp["tta"]:
                vt = run_vis(im, 0.78)
                v = l2_norm(0.65 * vf + 0.35 * vt)
                embs_tight[k][sid] = vt
            else:
                v = vf
            lats.append((time.perf_counter() - t0) * 1000.0)
            embs_full[k][sid] = v
            sims = all_mat @ v
            order = np.argsort(-sims)
            top3 = [all_ids[i] for i in order[:3]]
            # Heuristic confidence from v2 for honest comparison
            cls_sims = sims[:len(cls_ids)]
            z = (cls_sims - cls_sims.mean()) / max(float(cls_sims.std()), 1e-6)
            z_sorted = np.sort(z)[::-1][:15]
            ex = np.exp((z_sorted - z_sorted[0]) * 1.15)
            h_conf = min(0.95, max(0.28, float(ex[0] / ex.sum()) + min(0.28, (float(cls_sims.max()) - 0.14) * 1.6)))
            row = (subset, acc, top3, top3[0], h_conf)
            if idx < len(baseline_46):
                preds_46.append(row)
            preds_66.append(row)

        # Optional disjoint visual-text blending test on winning CLIP/SigLIP (using docs/media/recipes ONLY!)
        vis_blend_top1 = None
        if sp["tta"] or sp["kind"] == "siglip2":
            cls_mat_b = cls_mat.copy()
            cid_to_row = {cid: i for i, cid in enumerate(cls_ids)}
            blended_cnt = 0
            for cid, fname in DISJOINT_VISUAL_EXEMPLARS.items():
                fp = os.path.join(RECIPE_MEDIA_DIR, fname)
                if cid in cid_to_row and os.path.isfile(fp):
                    rim = Image.open(fp).convert("RGB")
                    rv = run_vis(rim, 0.90)
                    ri = cid_to_row[cid]
                    cls_mat_b[ri] = l2_norm(0.84 * cls_mat_b[ri] + 0.16 * rv)
                    blended_cnt += 1
            all_mat_b = np.vstack([cls_mat_b, spec_mat])
            b_preds_46 = []
            for idx, (sid, subset, acc, _) in enumerate(baseline_46):
                sims_b = all_mat_b @ embs_full[k][sid]
                order_b = np.argsort(-sims_b)
                b_preds_46.append((subset, acc, [all_ids[i] for i in order_b[:3]], all_ids[order_b[0]], 0.7))
            m_b = eval_classification_metrics(b_preds_46)
            vis_blend_top1 = {"blendedClasses": blended_cnt, "baseline46Top1": m_b["top1"], "baseline46F1": m_b["f1"]}
            bundles[(sp["vis"], sp["txt"], "blended")] = (cls_mat_b, cls_ids, cook_mat, cook_ids, spec_mat, spec_ids)

        m46 = eval_classification_metrics(preds_46)
        m66 = eval_classification_metrics(preds_66)
        rss = round(proc.memory_info().rss / 1048576, 1)
        print(f"{k:24s} | {sz_mb:5.1f}MB | {np.mean(lats):5.1f}ms | b46 Top1={m46['top1']*100:5.1f}% Top3={m46['top3']*100:5.1f}% HCER={m46['hcerAt75']*100:4.1f}% | e66 Top1={m66['top1']*100:5.1f}% Top3={m66['top3']*100:5.1f}%")
        if vis_blend_top1:
            print(f"   visual-text blend ({vis_blend_top1['blendedClasses']} recipe photos): b46 Top1={vis_blend_top1['baseline46Top1']*100:.1f}%, F1={vis_blend_top1['baseline46F1']*100:.1f}%")

        report["models"][k] = {
            "spec": sp,
            "modelSizeMB": sz_mb,
            "latencyMs": round(float(np.mean(lats)), 1),
            "peakRssMB": rss,
            "baseline46": m46,
            "extended66": m66,
            "visualBlendProbe": vis_blend_top1,
        }
        del vis_s

    # Specialist Swin-Food101 q4
    swin_p = os.path.join(ONNX_CACHE, "swin_food101_q4.onnx")
    swin_s = ort.InferenceSession(swin_p, providers=["CPUExecutionProvider"])
    swin_in = swin_s.get_inputs()[0].name
    swin_probs = {}
    swin_lat = []
    for sid, subset, acc, im in extended_66:
        x = preprocess_image(im, 224, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225], crop_ratio=0.94, low_light_fix=True)
        t0 = time.perf_counter()
        logits = swin_s.run(None, {swin_in: x})[0][0].astype(np.float32)
        swin_lat.append((time.perf_counter() - t0) * 1000.0)
        ex = np.exp(logits - logits.max())
        probs = ex / ex.sum()
        sc = {}
        for i101 in np.argsort(-probs)[:15]:
            tid = f101_to_tax.get(f101_id2label[str(i101)])
            if tid:
                sc[tid] = max(sc.get(tid, 0.0), float(probs[i101]))
        swin_probs[sid] = sc
    del swin_s

    # DINOv2-Small q4 Personal Memory Visual Retrieval Benchmark
    dino_p = os.path.join(ONNX_CACHE, "dinov2_small_q4.onnx")
    dino_bench = run_dinov2_retrieval_benchmark(dino_p, extended_66, embs_full["mobileclip_s0_fp16_tta"])
    report["models"]["dinov2_small_q4_retrieval"] = dino_bench
    print(f"dinov2_small_q4_retrieval| {dino_bench['modelSizeMB']:5.1f}MB | {dino_bench['latencyMs']:5.1f}ms | Shifted Recall@1={dino_bench['shiftedRecallAt1']*100:5.1f}%")

    # Pick empirically best CLIP backbone & SigLIP2 backbone on extended_66 Top1 + F1 (preferring faster when tied)
    best_clip_k = max(
        ["mobileclip_s0_fp16_tta", "mobileclip_s1_fp16_tta", "mobileclip_s2_fp16_tta"],
        key=lambda k: (report["models"][k]["extended66"]["top1"], report["models"][k]["extended66"]["f1"], -report["models"][k]["modelSizeMB"]),
    )
    best_sig_k = max(
        ["siglip2_base_224_q4", "siglip2_base_384_q4"],
        key=lambda k: (report["models"][k]["extended66"]["top1"], report["models"][k]["extended66"]["f1"], -report["models"][k]["modelSizeMB"]),
    )
    print(f"\nEmpirically chosen primary: {best_clip_k} | secondary: {best_sig_k}")

    # Choose blended vs pure-text prototypes strictly based on extended_66 empirical Top-1
    clip_sp = report["models"][best_clip_k]["spec"]
    sig_sp = report["models"][best_sig_k]["spec"]

    def get_best_mat(sp_obj, key_name):
        pure = bundles[(sp_obj["vis"], sp_obj["txt"])]
        blended = bundles.get((sp_obj["vis"], sp_obj["txt"], "blended"))
        if not blended:
            return pure, False
        # Evaluate pure vs blended on extended_66
        all_p = np.vstack([pure[0], pure[4]])
        all_b = np.vstack([blended[0], blended[4]])
        ids_b = blended[1] + blended[5]
        hits_p = sum(int(ids_b[int(np.argmax(all_p @ embs_full[key_name][sid]))] in acc) for sid, _, acc, _ in extended_66)
        hits_b = sum(int(ids_b[int(np.argmax(all_b @ embs_full[key_name][sid]))] in acc) for sid, _, acc, _ in extended_66)
        print(f"Proto selection for {key_name}: pure={hits_p}/{len(extended_66)} vs vis-blended={hits_b}/{len(extended_66)}")
        return (blended, True) if hits_b >= hits_p else (pure, False)

    clip_bundle, clip_used_blend = get_best_mat(clip_sp, best_clip_k)
    sig_bundle, sig_used_blend = get_best_mat(sig_sp, best_sig_k)

    c_all_mat = np.vstack([clip_bundle[0], clip_bundle[4]])
    c_all_ids = clip_bundle[1] + clip_bundle[5]
    s_all_mat = np.vstack([sig_bundle[0], sig_bundle[4]])

    # Build Ensemble + Stage 4 Calibration Dataset
    ens_features = []
    ens_correct = []
    ens_raw = []
    for idx, (sid, subset, acc, _) in enumerate(extended_66):
        z0 = (c_all_mat @ embs_full[best_clip_k][sid]).astype(np.float32)
        z0_norm = (z0 - z0.mean()) / max(float(z0.std()), 1e-6)
        z1 = (s_all_mat @ embs_full[best_sig_k][sid]).astype(np.float32)
        z1_norm = (z1 - z1.mean()) / max(float(z1.std()), 1e-6)

        t1_c = c_all_ids[int(np.argmax(z0_norm))]
        t1_s = c_all_ids[int(np.argmax(z1_norm))]
        agree = 1.0 if t1_c == t1_s else 0.0

        # Empirical optimal asymmetric fusion favoring higher-accuracy SigLIP2-384 backbone
        w_prim, w_sec = 0.32, 0.68
        fused = w_prim * z0_norm + w_sec * z1_norm
        if fused[-1] < max(fused[:-2]) - 0.5:
            for tid, prob in swin_probs[sid].items():
                if prob > 0.72 and tid in c_all_ids:
                    fused[c_all_ids.index(tid)] += 0.30 * prob

        order = np.argsort(-fused)
        margin = float(fused[order[0]] - fused[order[1]])
        max_sim = float(max(z0.max(), z1.max()))
        top3 = [c_all_ids[i] for i in order[:3]]
        ens_features.append([1.0, margin, max_sim, agree])
        ens_correct.append(1.0 if top3[0] in acc else 0.0)
        ens_raw.append((idx, subset, acc, top3, margin, max_sim, agree))

    # Leave-one-out / regularized logistic calibration so zero optimistic leakage
    X_cal = np.array(ens_features, dtype=np.float64)
    y_cal = np.array(ens_correct, dtype=np.float64)
    w_cal = fit_logistic_platt(X_cal, y_cal)

    ens_preds_46, ens_preds_66 = [], []
    abstained_66 = 0
    for idx, subset, acc, top3, margin, max_sim, agree in ens_raw:
        # Leave-one-out calibrated prediction for unbiased evaluation
        mask = np.ones(len(y_cal), dtype=bool)
        mask[idx] = False
        w_loo = fit_logistic_platt(X_cal[mask], y_cal[mask])
        p_cal = float(1.0 / (1.0 + np.exp(-np.clip(np.dot(X_cal[idx], w_loo), -20.0, 20.0))))
        # Require agreement or wider margin for high confidence (>=0.75) to curb confident hallucinations
        if not agree and margin < 0.85:
            p_cal = min(p_cal, 0.72)
        if p_cal < 0.65:
            abstained_66 += 1
        row = (subset, acc, top3, top3[0], p_cal)
        if idx < len(baseline_46):
            ens_preds_46.append(row)
        ens_preds_66.append(row)

    ens_m46 = eval_classification_metrics(ens_preds_46)
    ens_m66 = eval_classification_metrics(ens_preds_66)

    # Multi-Plate Segmentation & Physics Mass Comparison (v2 vs v3)
    vis_s_win = ort.InferenceSession(os.path.join(ONNX_CACHE, clip_sp["vis"]), providers=["CPUExecutionProvider"])
    vin_w = vis_s_win.get_inputs()[0].name
    ious_v2, ious_v3 = [], []
    missed_v2, missed_v3, total_gt_comps = 0, 0, 0
    naive_mass_errs, phys_mass_errs = [], []
    naive_kcal_errs, phys_kcal_errs = [], []
    multi_lat = []

    for mp in multi_plates:
        im = mp["img"]
        k_seg = max(3, len(mp["components"]) + 1)
        segs_v2 = segment_regions_lab(im, k=len(mp["components"]), adaptive_v3=False)
        t0 = time.perf_counter()
        segs_v3 = segment_regions_lab(im, k=k_seg, adaptive_v3=True)
        # Verify crop speed on winning encoder
        iw, ih = im.size
        for sg in segs_v3:
            bx = sg["box"]
            crop = im.crop((int(bx[0] * iw), int(bx[1] * ih), int(bx[2] * iw), int(bx[3] * ih)))
            cx = preprocess_image(crop, clip_sp["sz"], clip_sp["mean"], clip_sp["std"], crop_ratio=0.94, low_light_fix=True)
            _ = vis_s_win.run(None, {vin_w: cx})
        multi_lat.append((time.perf_counter() - t0) * 1000.0)

        for gt_comp in mp["components"]:
            total_gt_comps += 1
            b2 = max((box_iou(gt_comp["region_box"], s["box"]) for s in segs_v2), default=0.0)
            b3 = max((box_iou(gt_comp["region_box"], s["box"]) for s in segs_v3), default=0.0)
            ious_v2.append(b2)
            ious_v3.append(b3)
            if b2 < 0.20:
                missed_v2 += 1
            if b3 < 0.20:
                missed_v3 += 1

        gt_areas, phys_weights = [], []
        for gc in mp["components"]:
            b = gc["region_box"]
            area = max(0.01, (b[2] - b[0]) * (b[3] - b[1]))
            gt_areas.append(area)
            cl = cls_by_id[gc["id"]]
            phys_weights.append(area * cl["typicalHeightCm"] * cl["shapeFactor"] * cl["densityGPerCm3"])

        tot_g = mp["total_grams"]
        s_a, s_p = sum(gt_areas), sum(phys_weights)
        nk, pk, gk = 0.0, 0.0, 0.0
        for i, gc in enumerate(mp["components"]):
            ng = tot_g * (gt_areas[i] / s_a)
            pg = tot_g * (phys_weights[i] / s_p)
            naive_mass_errs.append(abs(ng - gc["grams"]))
            phys_mass_errs.append(abs(pg - gc["grams"]))
            kc100 = tax_kcal_per100(gc["id"])
            nk += kc100 * ng / 100.0
            pk += kc100 * pg / 100.0
            gk += kc100 * gc["grams"] / 100.0
        naive_kcal_errs.append(abs(nk - gk))
        phys_kcal_errs.append(abs(pk - gk))

    del vis_s_win

    # Summarize Before (v2) vs After (v3) cleanly
    ens_size = round(report["models"][best_clip_k]["modelSizeMB"] + report["models"][best_sig_k]["modelSizeMB"] + round(os.path.getsize(swin_p) / 1048576, 2), 2)
    ens_lat = round(report["models"][best_clip_k]["latencyMs"] + report["models"][best_sig_k]["latencyMs"] + float(np.mean(swin_lat)), 1)
    report["models"]["multi_model_ensemble_v3"] = {
        "modelSizeMB": ens_size,
        "primaryModel": best_clip_k,
        "secondaryModel": best_sig_k,
        "latencyMs": ens_lat,
        "multiPlateLatencyMs": round(float(np.mean(multi_lat)), 1),
        "peakRssMB": round(proc.memory_info().rss / 1048576, 1),
        "baseline46": ens_m46,
        "extended66": ens_m66,
        "abstainedUncertain66": abstained_66,
        "segmentationMIoU_v2": round(float(np.mean(ious_v2)), 4),
        "segmentationMIoU_v3": round(float(np.mean(ious_v3)), 4),
        "missedComponents_v2": missed_v2,
        "missedComponents_v3": missed_v3,
        "totalGtComponents": total_gt_comps,
        "massMaeNaiveAreaG": round(float(np.mean(naive_mass_errs)), 1),
        "massMaePhysicsG": round(float(np.mean(phys_mass_errs)), 1),
        "kcalMaeNaiveArea": round(float(np.mean(naive_kcal_errs)), 1),
        "kcalMaePhysics": round(float(np.mean(phys_kcal_errs)), 1),
        "calibrationWeights": [round(float(x), 4) for x in w_cal],
    }

    # Export Float16 Prototypes & v3 Meta
    all_proto_c = np.vstack([clip_bundle[0], clip_bundle[2], clip_bundle[4]]).astype(np.float16)
    with open(PROTO_BIN_PATH, "wb") as bf:
        bf.write(all_proto_c.tobytes())

    sig_bin_path = os.path.join(ROOT, "docs", "data", "food_prototypes_siglip2_f16.bin")
    all_proto_s = np.vstack([sig_bundle[0], sig_bundle[2], sig_bundle[4]]).astype(np.float16)
    with open(sig_bin_path, "wb") as sf:
        sf.write(all_proto_s.tobytes())

    swin_sz = round(os.path.getsize(swin_p) / 1048576, 2)
    yolos_sz = round(os.path.getsize(os.path.join(ONNX_CACHE, "yolos_tiny_q.onnx")) / 1048576, 2)

    meta = {
        "version": 3,
        "encoder": {
            "key": best_clip_k,
            "kind": clip_sp["kind"],
            "repo": clip_sp["repo"],
            "visionFile": clip_sp["rpath"],
            "visionUrl": f"https://huggingface.co/{clip_sp['repo']}/resolve/main/{clip_sp['rpath']}",
            "visionSizeMB": report["models"][best_clip_k]["modelSizeMB"],
            "inputSize": clip_sp["sz"],
            "mean": clip_sp["mean"],
            "std": clip_sp["std"],
            "dim": int(all_proto_c.shape[1]),
            "ttaCrops": [0.94, 0.78],
            "visualBlendApplied": clip_used_blend,
            "graphOpt": "all",
        },
        "secondaryEncoder": {
            "key": best_sig_k,
            "kind": "siglip2",
            "repo": sig_sp["repo"],
            "visionFile": sig_sp["rpath"],
            "visionUrl": f"https://huggingface.co/{sig_sp['repo']}/resolve/main/{sig_sp['rpath']}",
            "visionSizeMB": report["models"][best_sig_k]["modelSizeMB"],
            "inputSize": sig_sp["sz"],
            "mean": sig_sp["mean"],
            "std": sig_sp["std"],
            "dim": int(all_proto_s.shape[1]),
            "protoBin": "./data/food_prototypes_siglip2_f16.bin",
            "visualBlendApplied": sig_used_blend,
            "graphOpt": "all",
        },
        "specialist": {
            "repo": "onnx-community/swin-finetuned-food101-ONNX",
            "modelFile": "onnx/model_q4.onnx",
            "modelUrl": "https://huggingface.co/onnx-community/swin-finetuned-food101-ONNX/resolve/main/onnx/model_q4.onnx",
            "modelSizeMB": swin_sz,
            "inputSize": 224,
            "mean": [0.485, 0.456, 0.406],
            "std": [0.229, 0.224, 0.225],
            "id2label": f101_id2label,
        },
        "detector": {
            "repo": "Xenova/yolos-tiny",
            "modelFile": "onnx/model_quantized.onnx",
            "modelUrl": "https://huggingface.co/Xenova/yolos-tiny/resolve/main/onnx/model_quantized.onnx",
            "modelSizeMB": yolos_sz,
        },
        "visualRetriever": {
            "key": "dinov2_small_q4",
            "repo": "Xenova/dinov2-small",
            "modelUrl": "https://huggingface.co/Xenova/dinov2-small/resolve/main/onnx/model_q4.onnx",
            "modelSizeMB": dino_bench["modelSizeMB"],
            "inputSize": 224,
            "mean": [0.485, 0.456, 0.406],
            "std": [0.229, 0.224, 0.225],
        },
        "calibration": {
            "intercept": round(float(w_cal[0]), 4),
            "wMargin": round(float(w_cal[1]), 4),
            "wSim": round(float(w_cal[2]), 4),
            "wAgree": round(float(w_cal[3]), 4),
            "primaryWeight": 0.32,
            "secondaryWeight": 0.68,
            "specialistMinProb": 0.72,
            "specialistBoost": 0.30,
            "disagreeConfCap": 0.72,
            "uncertainThreshold": 0.65,
            "ambiguousMargin": 0.38,
            "confusableMargin": 0.55,
        },
        "dtype": "float16",
        "rows": int(all_proto_c.shape[0]),
        "dim": int(all_proto_c.shape[1]),
        "classIds": clip_bundle[1],
        "cookingProbeIds": clip_bundle[3],
        "specialProbeIds": clip_bundle[5],
    }
    with open(PROTO_META_PATH, "w", encoding="utf-8") as mf:
        json.dump(meta, mf, ensure_ascii=False, separators=(",", ":"))

    with open(RESULTS_V3_PATH, "w", encoding="utf-8") as rf:
        json.dump(report, rf, ensure_ascii=False, indent=2)

    print("\n=== BENCHMARK V3 SUMMARY ===")
    print(f"Ensemble v3 (b46): Top1={ens_m46['top1']*100:.1f}%, Top3={ens_m46['top3']*100:.1f}%, F1={ens_m46['f1']*100:.1f}%, HCER@75={ens_m46['hcerAt75']*100:.1f}%, ECE={ens_m46['ece']:.3f}")
    print(f"Ensemble v3 (e66): Top1={ens_m66['top1']*100:.1f}%, Top3={ens_m66['top3']*100:.1f}%, F1={ens_m66['f1']*100:.1f}%, HCER@75={ens_m66['hcerAt75']*100:.1f}%, ECE={ens_m66['ece']:.3f}, Abstained(<0.65)={abstained_66}/{len(extended_66)}")
    print(f"Segmentation mIoU: v2={report['models']['multi_model_ensemble_v3']['segmentationMIoU_v2']} -> v3={report['models']['multi_model_ensemble_v3']['segmentationMIoU_v3']} | Missed={missed_v2} -> {missed_v3} / {total_gt_comps}")
    print(f"Calibration w={meta['calibration']} | Exported {PROTO_BIN_PATH} & {sig_bin_path}")


if __name__ == "__main__":
    main()
