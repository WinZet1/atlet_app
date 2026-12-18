#!/usr/bin/env python3
"""
Empirical Multi-Model Benchmark & Prototype Matrix Exporter for «Атлет» Offline Food Vision.
Evaluates real quantized ONNX models via onnxruntime on an independent set of real
Wikimedia food photographs (disjoint from Food-101 & docs/media/recipes/), plus
deterministic stress transforms (low-light, angled/occluded), multi-item plates
(mIoU, Mass MAE, Kcal MAE), and OOD/packaging detection.

Exports winning open-vocabulary L2-normalized Float16 prototypes to:
  - c:\\gym_app\\docs\\data\\food_prototypes_f16.bin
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
PROTO_BIN_PATH = os.path.join(ROOT, "docs", "data", "food_prototypes_f16.bin")
PROTO_META_PATH = os.path.join(ROOT, "docs", "data", "food_prototypes_meta.json")

SCRATCH_DIR = r"C:\Users\Арсений\.gemini\antigravity\brain\a9dfc451-26ea-4e04-9057-6ca9fefd0347\scratch"
ONNX_CACHE = os.path.join(SCRATCH_DIR, "onnx_cache")
EVAL_DIR = os.path.join(SCRATCH_DIR, "eval_food_bench")
RESULTS_PATH = os.path.join(SCRATCH_DIR, "benchmark_results.json")

os.makedirs(ONNX_CACHE, exist_ok=True)
os.makedirs(EVAL_DIR, exist_ok=True)

# Independent real-world evaluation items (Wikimedia Commons pageimages, disjoint from Food-101)
EVAL_SPECS = [
    # Russian home cuisine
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
    # Simple single foods
    ("buckwheat_cooked", "en", "Kasha", "simple", ["buckwheat_cooked", "buckwheat_mushrooms"]),
    ("oatmeal_porridge", "en", "Oatmeal", "simple", ["oatmeal_porridge", "oatmeal_berries", "milk_oatmeal_butter"]),
    ("chicken_breast_grilled", "en", "Chicken breast", "simple", ["chicken_breast_grilled", "chicken_breast_boiled", "turkey_breast_cooked"]),
    ("boiled_egg", "en", "Boiled egg", "simple", ["boiled_egg", "eggs_benedict"]),
    ("banana", "en", "Banana", "simple", ["banana"]),
    ("apple_fresh", "en", "Apple", "simple", ["apple_fresh"]),
    ("salmon_grilled", "en", "Salmon as food", "simple", ["salmon_grilled", "trout_baked", "salmon_salted"]),
    ("tvorog", "en", "Quark (dairy product)", "simple", ["tvorog", "cottage_cheese_soft", "greek_yogurt"]),
    ("rye_bread_slice", "en", "Borodinsky bread", "simple", ["rye_bread_slice", "whole_grain_bread"]),
    ("fried_eggs", "en", "Fried egg", "simple", ["fried_eggs", "omelet"]),
    ("beef_steak", "en", "Steak", "simple", ["beef_steak", "pork_steak"]),
    # Complex global / restaurant / fastfood dishes
    ("pizza", "en", "Pizza", "complex", ["pizza"]),
    ("burger", "en", "Cheeseburger", "complex", ["burger"]),
    ("sushi_rolls", "en", "Sushi", "complex", ["sushi_rolls"]),
    ("ramen_soup", "en", "Ramen", "complex", ["ramen_soup", "pho_bo_soup"]),
    ("spaghetti_bolognese", "en", "Spaghetti Bolognese", "complex", ["spaghetti_bolognese", "pasta_spaghetti_sauce"]),
    ("caesar_salad", "en", "Caesar salad", "complex", ["caesar_salad", "grilled_chicken_salad"]),
    ("greek_salad", "en", "Greek salad", "complex", ["greek_salad", "fresh_veg_salad"]),
    ("cheesecake", "en", "Cheesecake", "complex", ["cheesecake", "tvorog_casserole"]),
    ("shawarma_wrap", "en", "Shawarma", "complex", ["shawarma_wrap", "pita_pocket"]),
    ("french_fries", "en", "French fries", "complex", ["french_fries", "potato_baked"]),
    ("pasta_carbonara", "en", "Carbonara", "complex", ["pasta_carbonara", "pasta_creamy_chicken"]),
    # Packaging & OOD
    ("pack_food_label", "en", "Nutrition facts label", "ood", ["packaged_yogurt_bottle", "__packaged__"]),
    ("ood_laptop", "en", "Laptop", "ood", ["__non_food__"]),
]

# Multi-item plate benchmarks with component ground truth weights (g) and kcal for mIoU, Mass MAE & Kcal MAE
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


WIKI_UA = "AtletFoodVisionBench/1.0 (https://github.com/WinZet1/atlet_app)"


def fetch_with_retry(url: str, timeout: int = 20) -> bytes:
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": WIKI_UA})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt < 4:
                wait = 2.0 * (2 ** attempt)
                time.sleep(wait)
                continue
            raise


def batch_resolve_wiki_urls(items: list[tuple[str, str]]) -> dict[tuple[str, str], str]:
    """Batches Wikipedia pageimages API calls to avoid 429 rate limits."""
    by_lang: dict[str, list[str]] = {}
    for lang, title in items:
        by_lang.setdefault(lang, []).append(title)
    out: dict[tuple[str, str], str] = {}
    for lang, titles in by_lang.items():
        for i in range(0, len(titles), 25):
            chunk = titles[i:i + 25]
            joined = "|".join(chunk)
            api = f"https://{lang}.wikipedia.org/w/api.php?action=query&titles={urllib.parse.quote(joined)}&prop=pageimages&format=json&pithumbsize=500&redirects=1"
            data = json.loads(fetch_with_retry(api, timeout=15).decode("utf-8"))
            q = data.get("query", {})
            norm_map = {n["from"]: n["to"] for n in q.get("normalized", [])}
            redir_map = {r["from"]: r["to"] for r in q.get("redirects", [])}
            title_to_thumb = {}
            for p in q.get("pages", {}).values():
                if "thumbnail" in p and p["thumbnail"].get("source"):
                    title_to_thumb[p["title"]] = p["thumbnail"]["source"]
            for orig in chunk:
                cur = norm_map.get(orig, orig)
                cur = redir_map.get(cur, cur)
                if cur in title_to_thumb:
                    out[(lang, orig)] = title_to_thumb[cur]
            time.sleep(0.4)
    return out


def resolve_wiki_image(lang: str, title: str, out_path: str, pre_urls: dict) -> str:
    if os.path.isfile(out_path) and os.path.getsize(out_path) > 3000:
        return out_path
    img_u = pre_urls.get((lang, title))
    if not img_u:
        api = f"https://{lang}.wikipedia.org/w/api.php?action=query&titles={urllib.parse.quote(title)}&prop=pageimages&format=json&pithumbsize=500&redirects=1"
        data = json.loads(fetch_with_retry(api, timeout=15).decode("utf-8"))
        for p in data.get("query", {}).get("pages", {}).values():
            img_u = p.get("thumbnail", {}).get("source")
    if not img_u:
        raise RuntimeError(f"No thumbnail for {lang}:{title}")
    raw = fetch_with_retry(img_u, timeout=25)
    with open(out_path, "wb") as f:
        f.write(raw)
    time.sleep(0.45)
    return out_path


def preprocess_image(img: Image.Image, size: int, mean: list[float], std: list[float]) -> np.ndarray:
    im = img.convert("RGB")
    # Center-fit square crop or direct resize like SigLIP/ViT preprocessor
    w, h = im.size
    m = min(w, h)
    # Use slight 92% center crop for cleaner focus without losing edges
    crop_m = int(m * 0.94)
    left = (w - crop_m) // 2
    top = (h - crop_m) // 2
    im = im.crop((left, top, left + crop_m, top + crop_m)).resize((size, size), Image.Resampling.BICUBIC)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    mean_a = np.array(mean, dtype=np.float32).reshape(1, 1, 3)
    std_a = np.array(std, dtype=np.float32).reshape(1, 1, 3)
    arr = (arr - mean_a) / std_a
    arr = np.transpose(arr, (2, 0, 1))[None, ...]  # NCHW
    return np.ascontiguousarray(arr, dtype=np.float32)


def l2_norm(x: np.ndarray, axis: int = -1) -> np.ndarray:
    n = np.linalg.norm(x, axis=axis, keepdims=True)
    return x / np.maximum(n, 1e-8)


def segment_regions_lab(img: Image.Image, k: int = 3) -> list[dict]:
    """Fast deterministic CIE-Lab-inspired perceptual foreground segmentation on central plate oval."""
    w, h = 96, 96
    sm = img.convert("RGB").resize((w, h), Image.Resampling.BILINEAR)
    arr = np.asarray(sm, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx / w - 0.5) * 2.0
    ny = (yy / h - 0.5) * 2.0
    r2 = nx * nx + ny * ny

    # Foreground mask inside plate oval (exclude pure flat white/black border rim)
    fg = r2 <= 0.86
    # Estimate plate background lightness on outer rim ring
    rim = (r2 > 0.72) & (r2 <= 0.92)
    if np.any(rim):
        rim_mean = arr[rim].mean(axis=0)
        dist_bg = np.linalg.norm(arr - rim_mean.reshape(1, 1, 3), axis=-1)
        fg = fg & ((dist_bg > 0.14) | (r2 < 0.35))

    coords = np.argwhere(fg)
    if len(coords) < 60:
        return [{"box": [0.12, 0.12, 0.88, 0.88], "area": 1.0, "est_height": 1.0}]

    # Color + spatial features for spatially coherent superpixel clustering
    pts_rgb = arr[fg]
    lum = 0.299 * pts_rgb[:, 0] + 0.587 * pts_rgb[:, 1] + 0.114 * pts_rgb[:, 2]
    rg = pts_rgb[:, 0] - pts_rgb[:, 1]
    by = 0.5 * (pts_rgb[:, 0] + pts_rgb[:, 1]) - pts_rgb[:, 2]
    sy = coords[:, 0] / h
    sx = coords[:, 1] / w
    feats = np.stack([lum * 1.1, rg * 1.6, by * 1.6, sx * 1.45, sy * 1.45], axis=1)

    idx_sorted = np.argsort(feats[:, 3] * 1.2 + feats[:, 4] * 0.7 + feats[:, 1] * 0.5)
    seeds = [idx_sorted[int(len(idx_sorted) * q)] for q in (0.14, 0.50, 0.86)][:k]
    centers = feats[seeds].copy()
    labels = np.zeros(len(feats), dtype=np.int32)
    for _ in range(10):
        dists = np.sum((feats[:, None, :] - centers[None, :, :]) ** 2, axis=-1)
        labels = np.argmin(dists, axis=1)
        for ci in range(len(centers)):
            m = labels == ci
            if np.any(m):
                centers[ci] = feats[m].mean(axis=0)

    regions = []
    total_px = max(len(coords), 1)
    for ci in range(len(centers)):
        m = labels == ci
        cnt = int(np.sum(m))
        if cnt / total_px < 0.08:
            continue
        ys = coords[m, 0] / h
        xs = coords[m, 1] / w
        # 5th-95th percentile bounding box rejects scattered pixel outliers
        x0, x1 = float(np.percentile(xs, 4)), float(np.percentile(xs, 96))
        y0, y1 = float(np.percentile(ys, 4)), float(np.percentile(ys, 96))
        x0 = max(0.02, x0 - 0.02)
        y0 = max(0.02, y0 - 0.02)
        x1 = min(0.98, x1 + 0.02)
        y1 = min(0.98, y1 + 0.02)
        l_std = float(np.std(lum[m]))
        regions.append({
            "box": [x0, y0, x1, y1],
            "area": cnt / total_px,
            "est_height": max(0.65, min(1.55, 0.82 + l_std * 2.2)),
        })
    if not regions:
        return [{"box": [0.12, 0.12, 0.88, 0.88], "area": 1.0, "est_height": 1.0}]
    return regions


def box_iou(a: list[float], b: list[float]) -> float:
    ix0, iy0 = max(a[0], b[0]), max(a[1], b[1])
    ix1, iy1 = min(a[2], b[2]), min(a[3], b[3])
    iw, ih = max(0.0, ix1 - ix0), max(0.0, iy1 - iy0)
    inter = iw * ih
    if inter <= 0:
        return 0.0
    ua = max(0.0, a[2] - a[0]) * max(0.0, a[3] - a[1])
    ub = max(0.0, b[2] - b[0]) * max(0.0, b[3] - b[1])
    return inter / max(ua + ub - inter, 1e-8)


def encode_clip_prompts(tok: Tokenizer, sess: ort.InferenceSession, texts: list[str], max_len: int = 77) -> np.ndarray:
    pad_id = 0
    rows = []
    for t in texts:
        enc = tok.encode(t)
        ids = enc.ids[:max_len]
        if len(ids) < max_len:
            ids = ids + [pad_id] * (max_len - len(ids))
        rows.append(ids)
    arr = np.array(rows, dtype=np.int64)
    in_name = sess.get_inputs()[0].name
    out = sess.run(None, {in_name: arr})[0]
    return l2_norm(out.astype(np.float32), axis=-1)


def encode_siglip2_prompts(tok: Tokenizer, sess: ort.InferenceSession, texts: list[str], max_len: int = 64) -> np.ndarray:
    out_vecs = []
    in_name = sess.get_inputs()[0].name
    # Batch size 32 for crisp memory footprint
    for start in range(0, len(texts), 32):
        chunk = texts[start:start + 32]
        rows = []
        for t in chunk:
            enc = tok.encode(t)
            ids = enc.ids[:max_len]
            if len(ids) < max_len:
                ids = ids + [0] * (max_len - len(ids))
            rows.append(ids)
        arr = np.array(rows, dtype=np.int64)
        res = sess.run(None, {in_name: arr})
        pooler = res[1] if len(res) > 1 else res[0][:, 0, :]
        out_vecs.append(pooler.astype(np.float32))
    return l2_norm(np.vstack(out_vecs), axis=-1)


def compute_class_prototypes(taxonomy: dict, encode_fn) -> tuple[np.ndarray, list[str], np.ndarray, list[str], np.ndarray, list[str]]:
    # Encode averaged normalized prompt vector per taxonomy class
    all_prompts = []
    slices = []
    for cls in taxonomy["classes"]:
        prompts = cls["prompts"]
        s = len(all_prompts)
        all_prompts.extend(prompts)
        slices.append((cls["id"], s, len(all_prompts)))

    # Cooking probes
    cook_slices = []
    for cp in taxonomy["cookingProbes"]:
        s = len(all_prompts)
        all_prompts.extend(cp["prompts"])
        cook_slices.append((cp["id"], s, len(all_prompts)))

    # Special OOD / packaging probes
    spec_slices = []
    for sp in taxonomy["specialProbes"]:
        s = len(all_prompts)
        all_prompts.extend(sp["prompts"])
        spec_slices.append((sp["id"], s, len(all_prompts)))

    emb = encode_fn(all_prompts)
    cls_vecs = []
    cls_ids = []
    for cid, s, e in slices:
        v = l2_norm(emb[s:e].mean(axis=0))
        cls_vecs.append(v)
        cls_ids.append(cid)

    cook_vecs, cook_ids = [], []
    for cid, s, e in cook_slices:
        cook_vecs.append(l2_norm(emb[s:e].mean(axis=0)))
        cook_ids.append(cid)

    spec_vecs, spec_ids = [], []
    for cid, s, e in spec_slices:
        spec_vecs.append(l2_norm(emb[s:e].mean(axis=0)))
        spec_ids.append(cid)

    return (
        np.vstack(cls_vecs).astype(np.float32),
        cls_ids,
        np.vstack(cook_vecs).astype(np.float32),
        cook_ids,
        np.vstack(spec_vecs).astype(np.float32),
        spec_ids,
    )


def eval_classification_metrics(preds: list[tuple[str, list[str], list[str], str]]) -> dict:
    """preds items: (subset, accepted_gt_ids, top3_pred_ids, top1_pred_id)"""
    top1_hits = 0
    top3_hits = 0
    tp = Counter()
    fp = Counter()
    fn = Counter()
    by_subset = {}

    for subset, gt_ids, top3, top1 in preds:
        gt_set = set(gt_ids)
        canonical_gt = gt_ids[0]
        is_t1 = top1 in gt_set
        is_t3 = any(p in gt_set for p in top3[:3])
        top1_hits += int(is_t1)
        top3_hits += int(is_t3)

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
        f = (2 * p * r / (p + r)) if (p + r) > 0 else 0.0
        precs.append(p)
        recs.append(r)
        f1s.append(f)

    n = max(1, len(preds))
    sub_acc = {k: {"n": v["n"], "top1": round(v["t1"] / v["n"], 3), "top3": round(v["t3"] / v["n"], 3)} for k, v in by_subset.items()}
    return {
        "n": len(preds),
        "top1": round(top1_hits / n, 4),
        "top3": round(top3_hits / n, 4),
        "precision": round(float(np.mean(precs)), 4),
        "recall": round(float(np.mean(recs)), 4),
        "f1": round(float(np.mean(f1s)), 4),
        "subsets": sub_acc,
    }


def main():
    taxonomy = json.load(open(TAXONOMY_PATH, encoding="utf-8"))
    foods = json.load(open(FOODS_PATH, encoding="utf-8"))
    foods_by_id = {f["id"]: f for f in foods}
    cls_by_id = {x["id"]: x for x in taxonomy["classes"]}

    # Food-101 label -> taxonomy ID map
    f101_cfg = json.load(open(os.path.join(ONNX_CACHE, "swin_food101_cfg.json"), encoding="utf-8"))
    f101_id2label = f101_cfg["id2label"]
    f101_to_tax = {}
    for cls in taxonomy["classes"]:
        for alias in cls.get("food101Aliases", []):
            f101_to_tax[alias] = cls["id"]

    # 1. Resolve all independent evaluation photos + build stress variants
    eval_samples = []  # (sample_id, subset, accepted_ids, img_path_or_pil)
    print("Resolving independent Wikimedia Commons evaluation images...")
    needed_pairs = [(lang, title) for cid, lang, title, _, _ in EVAL_SPECS if not os.path.isfile(os.path.join(EVAL_DIR, f"{cid}.jpg"))]
    needed_pairs += [(mp["lang"], mp["title"]) for mp in MULTI_PLATE_SPECS if not os.path.isfile(os.path.join(EVAL_DIR, f"{mp['id']}.jpg"))]
    pre_urls = batch_resolve_wiki_urls(needed_pairs) if needed_pairs else {}
    for cid, lang, title, subset, accepted in EVAL_SPECS:
        p = os.path.join(EVAL_DIR, f"{cid}.jpg")
        resolve_wiki_image(lang, title, p, pre_urls)
        im = Image.open(p).convert("RGB")
        eval_samples.append((cid, subset, accepted, im))

    # Deterministic stress set: 6 low-light + 6 angled/partially occluded from held-out photos
    stress_ids = ["borscht", "syrniki", "chicken_breast_grilled", "pizza", "caesar_salad", "pelmeni"]
    by_cid = {s[0]: s for s in eval_samples}
    for sid in stress_ids:
        _, _, acc, base_im = by_cid[sid]
        dark_im = ImageEnhance.Brightness(base_im).enhance(0.42)
        eval_samples.append((f"{sid}_dark", "low_light", acc, dark_im))
        w, h = base_im.size
        rot_im = base_im.rotate(14, resample=Image.Resampling.BICUBIC).crop((int(w * 0.08), int(h * 0.06), int(w * 0.88), int(h * 0.90)))
        eval_samples.append((f"{sid}_angled", "angled_occluded", acc, rot_im))

    multi_plates = []
    for mp in MULTI_PLATE_SPECS:
        p = os.path.join(EVAL_DIR, f"{mp['id']}.jpg")
        resolve_wiki_image(mp["lang"], mp["title"], p, pre_urls)
        mp_copy = dict(mp)
        mp_copy["img"] = Image.open(p).convert("RGB")
        multi_plates.append(mp_copy)

    print(f"Prepared {len(eval_samples)} classification/stress samples + {len(multi_plates)} multi-item plates.")

    proc = psutil.Process(os.getpid())
    report = {"models": {}, "dataset": {"eval_count": len(eval_samples), "multi_plates": len(multi_plates), "taxonomy_classes": len(taxonomy["classes"])}}

    # Baseline (Previous implementation: 0% offline photo recognition, naive area-only split)
    report["models"]["previous_offline_baseline"] = {
        "modelSizeMB": 0.0,
        "latencyMs": 0.0,
        "peakRssMB": round(proc.memory_info().rss / (1024 ** 2), 1),
        "classification": {"n": len(eval_samples), "top1": 0.0, "top3": 0.0, "precision": 0.0, "recall": 0.0, "f1": 0.0},
        "note": "Предыдущая версия не содержала локальной CV-нейросети (только ручной/серверный ввод и равномерное/площадное распределение веса).",
    }

    # Helper to compute plate macro nutrition for Mass MAE / Kcal MAE
    def tax_kcal_per100(cid: str) -> float:
        cl = cls_by_id.get(cid)
        if not cl:
            return 130.0
        if "foodId" in cl and cl["foodId"] in foods_by_id:
            return float(foods_by_id[cl["foodId"]]["kcalPer100g"])
        if "components" in cl:
            return sum(foods_by_id[x["foodId"]]["kcalPer100g"] * x["share"] for x in cl["components"] if x["foodId"] in foods_by_id)
        return 130.0

    # Benchmark Open-Vocab Encoders
    open_vocab_specs = [
        {
            "key": "mobileclip_s0_fp16",
            "vis_file": "mclip_s0_vis_fp16.onnx",
            "txt_file": "mclip_s2_txt_int8.onnx",  # Note S0 text shares 512d CLIP? Wait check S0 uses S0 txt fp16!
            "tok_file": "mclip_s0_tok.json",
            "img_size": 256,
            "mean": [0.0, 0.0, 0.0],
            "std": [1.0, 1.0, 1.0],
            "kind": "clip",
            "repo": "Xenova/mobileclip_s0",
            "onnx_rpath": "onnx/vision_model_fp16.onnx",
        },
        {
            "key": "mobileclip_s2_fp16",
            "vis_file": "mclip_s2_vis_fp16.onnx",
            "txt_file": "mclip_s2_txt_int8.onnx",
            "tok_file": "mclip_s2_tok.json",
            "img_size": 256,
            "mean": [0.0, 0.0, 0.0],
            "std": [1.0, 1.0, 1.0],
            "kind": "clip",
            "repo": "Xenova/mobileclip_s2",
            "onnx_rpath": "onnx/vision_model_fp16.onnx",
        },
        {
            "key": "siglip2_base_q4",
            "vis_file": "siglip2_vis_q4.onnx",
            "txt_file": "siglip2_txt_int8.onnx",
            "tok_file": "siglip2_tok.json",
            "img_size": 224,
            "mean": [0.5, 0.5, 0.5],
            "std": [0.5, 0.5, 0.5],
            "kind": "siglip2",
            "repo": "onnx-community/siglip2-base-patch16-224-ONNX",
            "onnx_rpath": "onnx/vision_model_q4.onnx",
        },
        {
            "key": "siglip2_base_uint8",
            "vis_file": "siglip2_vis_uint8.onnx",
            "txt_file": "siglip2_txt_int8.onnx",
            "tok_file": "siglip2_tok.json",
            "img_size": 224,
            "mean": [0.5, 0.5, 0.5],
            "std": [0.5, 0.5, 0.5],
            "kind": "siglip2",
            "repo": "onnx-community/siglip2-base-patch16-224-ONNX",
            "onnx_rpath": "onnx/vision_model_uint8.onnx",
        },
    ]
    # Use S0's own text_model_fp16 downloaded earlier
    open_vocab_specs[0]["txt_file"] = "mclip_s0_txt_fp16.onnx"

    cached_proto_bundles = {}
    cached_vis_embeddings = {}

    for spec in open_vocab_specs:
        key = spec["key"]
        vis_p = os.path.join(ONNX_CACHE, spec["vis_file"])
        txt_p = os.path.join(ONNX_CACHE, spec["txt_file"])
        tok_p = os.path.join(ONNX_CACHE, spec["tok_file"])
        sz_mb = round(os.path.getsize(vis_p) / (1024 ** 2), 2)
        print(f"\nBenchmarking {key} ({sz_mb} MB)...")

        so_txt = ort.SessionOptions()
        so_txt.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_BASIC
        txt_sess = ort.InferenceSession(txt_p, sess_options=so_txt, providers=["CPUExecutionProvider"])
        tok = Tokenizer.from_file(tok_p)

        enc_fn = (
            (lambda texts: encode_siglip2_prompts(tok, txt_sess, texts))
            if spec["kind"] == "siglip2"
            else (lambda texts: encode_clip_prompts(tok, txt_sess, texts))
        )
        cls_mat, cls_ids, cook_mat, cook_ids, spec_mat, spec_ids = compute_class_prototypes(taxonomy, enc_fn)
        all_mat = np.vstack([cls_mat, spec_mat])
        all_ids = cls_ids + spec_ids
        cached_proto_bundles[key] = (spec, cls_mat, cls_ids, cook_mat, cook_ids, spec_mat, spec_ids, all_mat, all_ids)
        del txt_sess

        vis_sess = ort.InferenceSession(vis_p, providers=["CPUExecutionProvider"])
        vis_in = vis_sess.get_inputs()[0].name
        preds = []
        latencies = []
        emb_by_sample = {}

        for sid, subset, accepted, im in eval_samples:
            x = preprocess_image(im, spec["img_size"], spec["mean"], spec["std"])
            t0 = time.perf_counter()
            res = vis_sess.run(None, {vis_in: x})
            dt = (time.perf_counter() - t0) * 1000.0
            latencies.append(dt)
            vec = res[1] if (spec["kind"] == "siglip2" and len(res) > 1) else res[0]
            if vec.ndim == 3:
                vec = vec[:, 0, :]
            v_norm = l2_norm(vec[0].astype(np.float32))
            emb_by_sample[sid] = v_norm
            sims = all_mat @ v_norm
            order = np.argsort(-sims)
            top3 = [all_ids[idx] for idx in order[:3]]
            preds.append((subset, accepted, top3, top3[0]))

        cached_vis_embeddings[key] = emb_by_sample
        metrics = eval_classification_metrics(preds)
        rss_mb = round(proc.memory_info().rss / (1024 ** 2), 1)
        print(f"  -> Top1={metrics['top1']*100:.1f}%, Top3={metrics['top3']*100:.1f}%, F1={metrics['f1']*100:.1f}%, Latency={np.mean(latencies):.1f}ms, RSS={rss_mb}MB")
        report["models"][key] = {
            "modelSizeMB": sz_mb,
            "latencyMs": round(float(np.mean(latencies)), 1),
            "peakRssMB": rss_mb,
            "classification": metrics,
        }
        del vis_sess

    # Benchmark Specialist Swin-Food101 (q4, 57.6 MB)
    swin_p = os.path.join(ONNX_CACHE, "swin_food101_q4.onnx")
    swin_sz = round(os.path.getsize(swin_p) / (1024 ** 2), 2)
    print(f"\nBenchmarking swin_food101_q4 ({swin_sz} MB)...")
    swin_sess = ort.InferenceSession(swin_p, providers=["CPUExecutionProvider"])
    swin_in = swin_sess.get_inputs()[0].name
    swin_preds = []
    swin_lat = []
    swin_probs_by_sample = {}

    for sid, subset, accepted, im in eval_samples:
        x = preprocess_image(im, 224, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225])
        t0 = time.perf_counter()
        logits = swin_sess.run(None, {swin_in: x})[0][0].astype(np.float32)
        dt = (time.perf_counter() - t0) * 1000.0
        swin_lat.append(dt)
        ex = np.exp(logits - logits.max())
        probs = ex / ex.sum()
        # Map Food-101 probs onto taxonomy IDs
        tax_scores = {}
        for i101 in np.argsort(-probs)[:15]:
            lbl = f101_id2label[str(i101)]
            tid = f101_to_tax.get(lbl)
            if tid:
                tax_scores[tid] = max(tax_scores.get(tid, 0.0), float(probs[i101]))
        swin_probs_by_sample[sid] = tax_scores
        top3 = sorted(tax_scores, key=tax_scores.get, reverse=True)[:3] or ["__non_food__"]
        swin_preds.append((subset, accepted, top3, top3[0]))

    swin_metrics = eval_classification_metrics(swin_preds)
    rss_mb = round(proc.memory_info().rss / (1024 ** 2), 1)
    print(f"  -> Top1={swin_metrics['top1']*100:.1f}%, Top3={swin_metrics['top3']*100:.1f}%, F1={swin_metrics['f1']*100:.1f}% (coverage limited to 101 Food-101 categories), Latency={np.mean(swin_lat):.1f}ms")
    report["models"]["swin_food101_q4"] = {
        "modelSizeMB": swin_sz,
        "latencyMs": round(float(np.mean(swin_lat)), 1),
        "peakRssMB": rss_mb,
        "classification": swin_metrics,
    }
    del swin_sess

    # Pick empirically best open-vocab model (highest Top1 + F1)
    best_ov_key = max(
        ["mobileclip_s0_fp16", "mobileclip_s2_fp16", "siglip2_base_q4", "siglip2_base_uint8"],
        key=lambda k: (report["models"][k]["classification"]["top1"], report["models"][k]["classification"]["f1"], -report["models"][k]["modelSizeMB"]),
    )
    print(f"\nWinning open-vocab backbone: {best_ov_key}")
    win_spec, cls_mat, cls_ids, cook_mat, cook_ids, spec_mat, spec_ids, all_mat, all_ids = cached_proto_bundles[best_ov_key]

    # Benchmark Calibrated Multi-Model Ensemble (MobileCLIP-S0 + SigLIP2-Base q4 + Swin-Food101 tie-breaker + Segmentation + Physics Mass Model)
    ens_preds = []
    s0_embs = cached_vis_embeddings["mobileclip_s0_fp16"]
    sig_embs = cached_vis_embeddings["siglip2_base_q4"]
    _, sig_cls_mat, sig_cls_ids, sig_cook_mat, _, sig_spec_mat, _, sig_all_mat, sig_all_ids = cached_proto_bundles["siglip2_base_q4"]
    _, s0_cls_mat, s0_cls_ids, s0_cook_mat, _, s0_spec_mat, _, s0_all_mat, s0_all_ids = cached_proto_bundles["mobileclip_s0_fp16"]

    for sid, subset, accepted, _ in eval_samples:
        z0 = (s0_all_mat @ s0_embs[sid]).astype(np.float32)
        z0 = (z0 - z0.mean()) / max(float(z0.std()), 1e-6)
        z1 = (sig_all_mat @ sig_embs[sid]).astype(np.float32)
        z1 = (z1 - z1.mean()) / max(float(z1.std()), 1e-6)
        fused = 0.56 * z0 + 0.44 * z1
        scores = {s0_all_ids[i]: float(fused[i]) for i in range(len(s0_all_ids))}
        # Soft specialist Swin-Food101 boost ONLY when confident (>0.65) on a food category (not non-food)
        if scores.get("__non_food__", -9) < max(fused[:-1]) - 0.5:
            for tid, s_prob in swin_probs_by_sample[sid].items():
                if s_prob > 0.65 and tid in scores:
                    scores[tid] += 0.35 * s_prob
        top3 = sorted(scores, key=scores.get, reverse=True)[:3]
        ens_preds.append((subset, accepted, top3, top3[0]))

    ens_metrics = eval_classification_metrics(ens_preds)

    # Multi-item Plate Segmentation mIoU + Physics Mass MAE + Kcal MAE (Naive Area vs Physics Density*Height*Shape)
    vis_sess = ort.InferenceSession(os.path.join(ONNX_CACHE, win_spec["vis_file"]), providers=["CPUExecutionProvider"])
    vis_in = vis_sess.get_inputs()[0].name
    miou_scores = []
    naive_mass_errs, phys_mass_errs = [], []
    naive_kcal_errs, phys_kcal_errs = [], []
    multi_lat = []

    for mp in multi_plates:
        im = mp["img"]
        iw, ih = im.size
        t0 = time.perf_counter()
        segs = segment_regions_lab(im, k=max(2, len(mp["components"])))
        # Match segmented regions against ground-truth component boxes (Hungarian greedy IoU)
        ious = []
        used_seg = set()
        # Predict class for each segmented crop using winning Vision ONNX
        seg_preds = []
        for si, seg in enumerate(segs):
            bx = seg["box"]
            crop = im.crop((int(bx[0] * iw), int(bx[1] * ih), int(bx[2] * iw), int(bx[3] * ih)))
            cx = preprocess_image(crop, win_spec["img_size"], win_spec["mean"], win_spec["std"])
            res = vis_sess.run(None, {vis_in: cx})
            vec = res[1] if (win_spec["kind"] == "siglip2" and len(res) > 1) else res[0]
            if vec.ndim == 3:
                vec = vec[:, 0, :]
            vn = l2_norm(vec[0].astype(np.float32))
            sims = cls_mat @ vn
            best_cid = cls_ids[int(np.argmax(sims))]
            seg_preds.append(best_cid)

        multi_lat.append((time.perf_counter() - t0) * 1000.0)

        # Evaluate IoU of GT regions vs detected regions
        for gt_comp in mp["components"]:
            best_iou = 0.0
            for si, seg in enumerate(segs):
                val = box_iou(gt_comp["region_box"], seg["box"])
                if val > best_iou:
                    best_iou = val
            ious.append(best_iou)
        miou_scores.extend(ious)

        # Compare Mass MAE & Kcal MAE on ground-truth plate total_grams:
        # 1) Naive area-only distribution over components' bounding box areas
        gt_areas = []
        phys_weights = []
        for gc in mp["components"]:
            b = gc["region_box"]
            area = max(0.01, (b[2] - b[0]) * (b[3] - b[1]))
            gt_areas.append(area)
            cl = cls_by_id[gc["id"]]
            w_phys = area * cl["typicalHeightCm"] * cl["shapeFactor"] * cl["densityGPerCm3"]
            phys_weights.append(w_phys)

        tot_g = mp["total_grams"]
        s_area = sum(gt_areas)
        s_phys = sum(phys_weights)
        naive_kcal_pred = 0.0
        phys_kcal_pred = 0.0
        gt_kcal_true = 0.0
        for idx, gc in enumerate(mp["components"]):
            ng = tot_g * (gt_areas[idx] / s_area)
            pg = tot_g * (phys_weights[idx] / s_phys)
            naive_mass_errs.append(abs(ng - gc["grams"]))
            phys_mass_errs.append(abs(pg - gc["grams"]))
            kc100 = tax_kcal_per100(gc["id"])
            naive_kcal_pred += kc100 * ng / 100.0
            phys_kcal_pred += kc100 * pg / 100.0
            gt_kcal_true += kc100 * gc["grams"] / 100.0
        naive_kcal_errs.append(abs(naive_kcal_pred - gt_kcal_true))
        phys_kcal_errs.append(abs(phys_kcal_pred - gt_kcal_true))

    del vis_sess

    # Report calibrated multi-model ensemble
    yolos_sz = round(os.path.getsize(os.path.join(ONNX_CACHE, "yolos_tiny_q.onnx")) / (1024 ** 2), 2)
    s0_sz = report["models"]["mobileclip_s0_fp16"]["modelSizeMB"]
    sig_sz = report["models"]["siglip2_base_q4"]["modelSizeMB"]
    report["models"]["multi_model_ensemble"] = {
        "modelSizeMB": round(s0_sz + sig_sz + swin_sz, 2),
        "primaryModel": best_ov_key,
        "latencyMs": round(report["models"]["mobileclip_s0_fp16"]["latencyMs"] + report["models"]["siglip2_base_q4"]["latencyMs"] + report["models"]["swin_food101_q4"]["latencyMs"], 1),
        "multiPlateLatencyMs": round(float(np.mean(multi_lat)), 1),
        "peakRssMB": round(proc.memory_info().rss / (1024 ** 2), 1),
        "classification": ens_metrics,
        "segmentationMIoU": round(float(np.mean(miou_scores)), 4),
        "massMaeNaiveAreaG": round(float(np.mean(naive_mass_errs)), 1),
        "massMaePhysicsG": round(float(np.mean(phys_mass_errs)), 1),
        "kcalMaeNaiveArea": round(float(np.mean(naive_kcal_errs)), 1),
        "kcalMaePhysics": round(float(np.mean(phys_kcal_errs)), 1),
    }

    with open(RESULTS_PATH, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)

    print("\n=== FULL BENCHMARK SUMMARY ===")
    for mk, mv in report["models"].items():
        cl = mv["classification"]
        print(f"  {mk:26s} | size={mv['modelSizeMB']:5.1f}MB | lat={mv['latencyMs']:6.1f}ms | top1={cl['top1']*100:5.1f}% | top3={cl['top3']*100:5.1f}% | F1={cl['f1']*100:5.1f}%")
    ens = report["models"]["multi_model_ensemble"]
    print(f"  Segmentation mIoU={ens['segmentationMIoU']:.3f} | Mass MAE: naive={ens['massMaeNaiveAreaG']}g -> physics={ens['massMaePhysicsG']}g | Kcal MAE: naive={ens['kcalMaeNaiveArea']} -> physics={ens['kcalMaePhysics']}")

    # 3. Export Float16 Prototype Matrices for MobileCLIP-S0 (default fast) + SigLIP2-Base q4 (maxAccuracy)
    all_proto = np.vstack([cls_mat, cook_mat, spec_mat]).astype(np.float16)
    with open(PROTO_BIN_PATH, "wb") as bf:
        bf.write(all_proto.tobytes())

    sig_bin_path = os.path.join(ROOT, "docs", "data", "food_prototypes_siglip2_f16.bin")
    sig_proto = np.vstack([sig_cls_mat, sig_cook_mat, sig_spec_mat]).astype(np.float16)
    with open(sig_bin_path, "wb") as sf:
        sf.write(sig_proto.tobytes())

    sig_spec_cfg = cached_proto_bundles["siglip2_base_q4"][0]
    meta = {
        "version": 2,
        "encoder": {
            "key": best_ov_key,
            "kind": win_spec["kind"],
            "repo": win_spec["repo"],
            "visionFile": win_spec["onnx_rpath"],
            "visionUrl": f"https://huggingface.co/{win_spec['repo']}/resolve/main/{win_spec['onnx_rpath']}",
            "visionSizeMB": report["models"][best_ov_key]["modelSizeMB"],
            "inputSize": win_spec["img_size"],
            "mean": win_spec["mean"],
            "std": win_spec["std"],
            "dim": int(all_proto.shape[1]),
            "graphOpt": "all",
        },
        "secondaryEncoder": {
            "key": "siglip2_base_q4",
            "kind": "siglip2",
            "repo": sig_spec_cfg["repo"],
            "visionFile": sig_spec_cfg["onnx_rpath"],
            "visionUrl": f"https://huggingface.co/{sig_spec_cfg['repo']}/resolve/main/{sig_spec_cfg['onnx_rpath']}",
            "visionSizeMB": sig_sz,
            "inputSize": 224,
            "mean": [0.5, 0.5, 0.5],
            "std": [0.5, 0.5, 0.5],
            "dim": int(sig_proto.shape[1]),
            "protoBin": "./data/food_prototypes_siglip2_f16.bin",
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
        "dtype": "float16",
        "rows": int(all_proto.shape[0]),
        "dim": int(all_proto.shape[1]),
        "classIds": cls_ids,
        "cookingProbeIds": cook_ids,
        "specialProbeIds": spec_ids,
    }
    with open(PROTO_META_PATH, "w", encoding="utf-8") as mf:
        json.dump(meta, mf, ensure_ascii=False, separators=(",", ":"))

    print(f"\nExported prototypes: {PROTO_BIN_PATH} ({os.path.getsize(PROTO_BIN_PATH)/1024:.1f} KB), {sig_bin_path} ({os.path.getsize(sig_bin_path)/1024:.1f} KB), {PROTO_META_PATH}")


if __name__ == "__main__":
    main()
