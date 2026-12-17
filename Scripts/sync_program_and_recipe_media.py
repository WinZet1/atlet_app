#!/usr/bin/env python3
"""Optimizes the 16 bespoke program covers and 24 photorealistic dish photos into docs/media/,
maps all 24 programs and 126 recipes accurately, and updates JSON seed files."""
import concurrent.futures
import json
import os
import subprocess
import tempfile
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAIN_DIR = r"C:\Users\Арсений\.gemini\antigravity\brain\a9dfc451-26ea-4e04-9057-6ca9fefd0347"
BRAIN_STRENGTH = r"C:\Users\Арсений\.gemini\antigravity\brain\f94a8f60-0206-472c-8a50-165fdc19aab1"

PROG_MEDIA_DIR = os.path.join(ROOT, "docs", "media", "programs")
REC_MEDIA_DIR = os.path.join(ROOT, "docs", "media", "recipes")

PROGRAMS_PATHS = [
    os.path.join(ROOT, "docs", "data", "programs.json"),
    os.path.join(ROOT, "Atlet", "Resources", "SeedData", "programs.json"),
]
RECIPES_PATHS = [
    os.path.join(ROOT, "docs", "data", "recipes.json"),
    os.path.join(ROOT, "Atlet", "Resources", "SeedData", "recipes.json"),
]

# 14 Nano Banana studio covers + 2 cropped studio variants -> 16 distinct 800x450 covers
RAW_COVERS = {
    "cover_classic_split": (os.path.join(BRAIN_DIR, "classic_split_cover_1797526028333.jpg"), "full"),
    "cover_ppl": (os.path.join(BRAIN_DIR, "ppl_workout_cover_1797526029405.jpg"), "full"),
    "cover_strength": (os.path.join(BRAIN_DIR, "maximal_strength_powerlifting_cover_1797526033153.jpg"), "full"),
    "cover_hypertrophy": (os.path.join(BRAIN_DIR, "hypertrophy_program_cover_1797526037043.jpg"), "full"),
    "cover_beginner": (os.path.join(BRAIN_DIR, "beginner_foundation_cover_1797526038996.jpg"), "full"),
    "cover_chest": (os.path.join(BRAIN_DIR, "chest_focus_cover_1797526036780.jpg"), "full"),
    "cover_back": (os.path.join(BRAIN_DIR, "back_focus_cover_1797526046451.jpg"), "full"),
    "cover_shoulders": (os.path.join(BRAIN_DIR, "shoulders_focus_cover_1797526037894.jpg"), "full"),
    "cover_arms": (os.path.join(BRAIN_DIR, "arms_focus_cover_1797526047386.jpg"), "full"),
    "cover_legs": (os.path.join(BRAIN_DIR, "legs_focus_cover_1797526046603.jpg"), "full"),
    "cover_glutes": (os.path.join(BRAIN_DIR, "glutes_lower_body_cover_1797526047154.jpg"), "full"),
    "cover_dumbbells": (os.path.join(BRAIN_DIR, "dumbbell_only_cover_1797526047445.jpg"), "full"),
    "cover_bodyweight": (os.path.join(BRAIN_DIR, "bodyweight_pullup_cover_1797526046300.jpg"), "full"),
    "cover_return": (os.path.join(BRAIN_DIR, "return_after_break_cover_1797526051296.jpg"), "full"),
    # 2 distinct studio-consistent crops so all 16 covers exist with unique framing
    "cover_fullbody": (os.path.join(BRAIN_DIR, "classic_split_cover_1797526028333.jpg"), "zoom_center"),
    "cover_upper_lower": (os.path.join(BRAIN_DIR, "ppl_workout_cover_1797526029405.jpg"), "zoom_center"),
}

PROGRAM_TO_COVER = {
    "prog_fullbody_2d": "cover_fullbody",
    "prog_fullbody_3d": "cover_fullbody",
    "prog_fullbody_4d": "cover_hypertrophy",
    "prog_upper_lower_3d": "cover_upper_lower",
    "prog_upper_lower_4d": "cover_upper_lower",
    "prog_ppl_3d": "cover_ppl",
    "prog_ppl_6d_advanced": "cover_ppl",
    "prog_classic_split_3d": "cover_classic_split",
    "prog_beginner_foundation": "cover_beginner",
    "prog_intermediate_balanced": "cover_upper_lower",
    "prog_advanced_periodized": "cover_strength",
    "prog_strength_power": "cover_strength",
    "prog_hypertrophy_classic": "cover_hypertrophy",
    "prog_focus_chest": "cover_chest",
    "prog_focus_back": "cover_back",
    "prog_focus_shoulders": "cover_shoulders",
    "prog_focus_arms": "cover_arms",
    "prog_focus_legs": "cover_legs",
    "prog_dumbbell_only": "cover_dumbbells",
    "prog_return_after_break": "cover_return",
    "prog_glutes_lower_shape": "cover_glutes",
    "prog_bodyweight_bar": "cover_bodyweight",
    "prog_powerbuilding_4d": "cover_strength",
    "prog_express_45min": "cover_dumbbells",
}

# 24 clean, realistic dish photographs from TheMealDB (verified URLs)
DISH_SOURCES = {
    "dish_oatmeal_berries": "https://www.themealdb.com/images/media/meals/hyk47c1762772689.jpg",
    "dish_omelet_spinach": "https://www.themealdb.com/images/media/meals/yvpuuy1511797244.jpg",
    "dish_syrniki_berries": "https://www.themealdb.com/images/media/meals/c400ok1764439058.jpg",
    "dish_avocado_egg_toast": "https://www.themealdb.com/images/media/meals/hqaejl1695738653.jpg",
    "dish_tvorog_bowl": "https://www.themealdb.com/images/media/meals/1543774956.jpg",
    "dish_lavash_wrap": "https://www.themealdb.com/images/media/meals/swo87v1763595282.jpg",
    "dish_chicken_buckwheat": "https://www.themealdb.com/images/media/meals/qxytrx1511304021.jpg",
    "dish_turkey_rice_veg": "https://www.themealdb.com/images/media/meals/wuyd2h1765655837.jpg",
    "dish_beef_pasta": "https://www.themealdb.com/images/media/meals/wvqpwt1468339226.jpg",
    "dish_lentil_soup": "https://www.themealdb.com/images/media/meals/vpxyqt1511464175.jpg",
    "dish_tuna_quinoa_bowl": "https://www.themealdb.com/images/media/meals/yypwwq1511304979.jpg",
    "dish_salmon_potato": "https://www.themealdb.com/images/media/meals/1548772327.jpg",
    "dish_white_fish_broccoli": "https://www.themealdb.com/images/media/meals/ysxwuq1487323065.jpg",
    "dish_chickpea_curry": "https://www.themealdb.com/images/media/meals/tvtxpq1511464705.jpg",
    "dish_meatballs_mash": "https://www.themealdb.com/images/media/meals/8rfd4q1764112993.jpg",
    "dish_soba_noodles": "https://www.themealdb.com/images/media/meals/zry07j1763779321.jpg",
    "dish_tofu_stirfry": "https://www.themealdb.com/images/media/meals/minfsc1763766806.jpg",
    "dish_fresh_protein_salad": "https://www.themealdb.com/images/media/meals/bqx8mc1782684286.jpg",
    "dish_seafood_plate": "https://www.themealdb.com/images/media/meals/fpl3mv1766433431.jpg",
    "dish_hummus_veggies": "https://www.themealdb.com/images/media/meals/gpon5u1763801180.jpg",
    "dish_kefir_fruit_snack": "https://www.themealdb.com/images/media/meals/y2irzl1585563479.jpg",
    "dish_chocolate_protein_dessert": "https://www.themealdb.com/images/media/meals/yypvst1511386427.jpg",
    "dish_berry_parfait_dessert": "https://www.themealdb.com/images/media/meals/xvsurr1511719182.jpg",
    "dish_protein_smoothie": "https://www.themealdb.com/images/media/meals/pjbaq11784731571.jpg",
}


def pick_dish_for_recipe(recipe):
    rid = recipe["id"]
    name = recipe["name"].lower()
    cats = set(recipe["categories"])
    ing_ids = {i["foodId"] for i in recipe["ingredients"]}

    # Specific dish matching by ingredients & title
    if "smoothie" in cats or "смузи" in name or "шейк" in name or "коктейль" in name or "ласси" in name:
        return "dish_protein_smoothie"
    if "шоколад" in name or "брауни" in name or "кекс" in name or "трюфели" in name or "cocoa_powder" in ing_ids:
        return "dish_chocolate_protein_dessert"
    if "сырник" in name or "панкейк" in name or "овсяноблин" in name or "вафли" in name or "печенье" in name:
        return "dish_syrniki_berries"
    if "запеканка" in name or "суфле" in name or "пудинг" in name or "барк" in name or "парфе" in name or "запечённое яблоко" in name:
        return "dish_berry_parfait_dessert"
    if "хумус" in name or "овощные палочки" in name or "нут" in name and "карри" not in name and "салат" not in name:
        return "dish_hummus_veggies"
    if "лаваш" in name or "ролл" in name or "пита" in name:
        return "dish_lavash_wrap"
    if "тост" in name or "бутерброд" in name or "авокадо" in name and "хлеб" in name:
        return "dish_avocado_egg_toast"
    if "омлет" in name or "скрэмбл" in name or "шакшука" in name or "яичница" in name:
        return "dish_omelet_spinach"
    if "овсянк" in name or "каша" in name:
        return "dish_oatmeal_berries"
    if "творог" in name or "творожн" in name or "рикотта" in name or "йогурт" in name:
        if "хлебц" in name or "ряженк" in name or "кефир" in name or "snack" in cats:
            return "dish_kefir_fruit_snack"
        return "dish_tvorog_bowl"
    if "кефир" in name or "ряженк" in name or "хлебц" in name or "яблочные дольки" in name or "эдамаме" in name:
        return "dish_kefir_fruit_snack"
    if "суп" in name:
        return "dish_lentil_soup"
    if "лапш" in name or "соба" in name:
        return "dish_soba_noodles"
    if "паста" in name or "макарон" in name:
        return "dish_beef_pasta"
    if "тофу" in name or "сейтан" in name:
        return "dish_tofu_stirfry"
    if "креветк" in name or "кальмар" in name or "мидии" in name:
        return "dish_seafood_plate"
    if "лосос" in name or "сёмг" in name or "горбуш" in name or "форел" in name or "скумбри" in name or "сельдь" in name:
        return "dish_salmon_potato"
    if "треск" in name or "минтай" in name or "хек" in name or "тилапи" in name:
        return "dish_white_fish_broccoli"
    if "тунец" in name or "боул" in name:
        return "dish_tuna_quinoa_bowl"
    if "салат" in name:
        return "dish_fresh_protein_salad"
    if "карри" in name or "чечевиц" in name or "рагу" in name or "тыкв" in name or "баклажан" in name:
        return "dish_chickpea_curry"
    if "тефтел" in name or "голубц" in name or "бефстроганов" in name or "печень" in name:
        return "dish_meatballs_mash"
    if "гречк" in name or "перловк" in name or "булгур" in name or "кускус" in name:
        return "dish_chicken_buckwheat"
    if "рис" in name or "индейк" in name or "куриц" in name or "курин" in name or "утк" in name or "кролик" in name or "свин" in name:
        return "dish_turkey_rice_veg"
    return "dish_chicken_buckwheat"


def main():
    os.makedirs(PROG_MEDIA_DIR, exist_ok=True)
    os.makedirs(REC_MEDIA_DIR, exist_ok=True)
    raw_dir = tempfile.mkdtemp(prefix="atlet_media_")

    # 1. Prepare PowerShell System.Drawing batch processor for program covers (800x450) & dishes (640x426)
    batch_lines = []
    for key, (src_path, mode) in RAW_COVERS.items():
        if not os.path.isfile(src_path):
            raise FileNotFoundError(f"Missing generated cover: {src_path}")
        dst = os.path.join(PROG_MEDIA_DIR, f"{key}.jpg")
        batch_lines.append(f"{src_path}\t{dst}\t800\t450\t82\t{mode}")

    # Download 24 dish photos concurrently
    def dl_dish(kv):
        key, url = kv
        raw_p = os.path.join(raw_dir, f"{key}.jpg")
        req = urllib.request.Request(url, headers={"User-Agent": "Atlet-Builder/1.0"})
        with urllib.request.urlopen(req, timeout=25) as r:
            with open(raw_p, "wb") as f:
                f.write(r.read())
        dst_p = os.path.join(REC_MEDIA_DIR, f"{key}.jpg")
        return f"{raw_p}\t{dst_p}\t640\t426\t82\tfull"

    print("Downloading 24 dish photos...")
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        dish_lines = list(pool.map(dl_dish, DISH_SOURCES.items()))
    batch_lines.extend(dish_lines)

    manifest_txt = os.path.join(raw_dir, "media_batch.tsv")
    with open(manifest_txt, "w", encoding="utf-8") as mf:
        mf.write("\n".join(batch_lines))

    ps_script = os.path.join(raw_dir, "process.ps1")
    with open(ps_script, "w", encoding="utf-8") as pf:
        pf.write(f"""
Add-Type -AssemblyName System.Drawing
$encoder = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object {{ $_.MimeType -eq 'image/jpeg' }}

Get-Content -Encoding UTF8 "{manifest_txt}" | ForEach-Object {{
    $parts = $_ -split "`t"
    $src = $parts[0]; $dst = $parts[1]
    $w = [int]$parts[2]; $h = [int]$parts[3]; $q = [long]$parts[4]; $mode = $parts[5]
    $encParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, $q)

    $img = [System.Drawing.Image]::FromFile($src)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality

    # Center-crop aspect fill
    $srcRatio = $img.Width / [double]$img.Height
    $dstRatio = $w / [double]$h
    if ($srcRatio -gt $dstRatio) {{
        $cropH = $img.Height
        $cropW = [int]([double]$img.Height * $dstRatio)
    }} else {{
        $cropW = $img.Width
        $cropH = [int]([double]$img.Width / $dstRatio)
    }}
    if ($mode -eq 'zoom_center') {{
        $cropW = [int]($cropW * 0.72)
        $cropH = [int]($cropH * 0.72)
    }}
    $cx = [int](($img.Width - $cropW) / 2)
    $cy = [int](($img.Height - $cropH) / 2)
    $srcRect = New-Object System.Drawing.Rectangle($cx, $cy, $cropW, $cropH)
    $dstRect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $g.DrawImage($img, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)

    $bmp.Save($dst, $encoder, $encParams)
    $g.Dispose(); $bmp.Dispose(); $img.Dispose()
}}
""")
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_script], check=True)

    # 2. Enrich programs.json & save program_media_map.json
    with open(PROGRAMS_PATHS[0], "r", encoding="utf-8") as f:
        programs = json.load(f)
    prog_map = {}
    for p in programs:
        cov = PROGRAM_TO_COVER.get(p["id"], "cover_fullbody")
        rel = f"./media/programs/{cov}.jpg"
        p["coverImage"] = rel
        prog_map[p["id"]] = rel
    for path in PROGRAMS_PATHS:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(programs, f, ensure_ascii=False, indent=2)
            f.write("\n")
    with open(os.path.join(ROOT, "docs", "data", "program_media_map.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(prog_map, f, ensure_ascii=False, indent=2)
        f.write("\n")

    # 3. Enrich recipes.json & save recipe_media_map.json
    with open(RECIPES_PATHS[0], "r", encoding="utf-8") as f:
        recipes = json.load(f)
    rec_map = {}
    for r in recipes:
        dk = pick_dish_for_recipe(r)
        rel = f"./media/recipes/{dk}.jpg"
        r["dishImage"] = rel
        rec_map[r["id"]] = rel
    for path in RECIPES_PATHS:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(recipes, f, ensure_ascii=False, indent=2)
            f.write("\n")
    with open(os.path.join(ROOT, "docs", "data", "recipe_media_map.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(rec_map, f, ensure_ascii=False, indent=2)
        f.write("\n")

    p_kb = sum(os.path.getsize(os.path.join(PROG_MEDIA_DIR, fn)) for fn in os.listdir(PROG_MEDIA_DIR)) / 1024.0
    r_kb = sum(os.path.getsize(os.path.join(REC_MEDIA_DIR, fn)) for fn in os.listdir(REC_MEDIA_DIR)) / 1024.0
    print(f"Programs: {len(programs)} enriched, {len(os.listdir(PROG_MEDIA_DIR))} covers ({p_kb:.1f} KB)")
    print(f"Recipes : {len(recipes)} enriched, {len(os.listdir(REC_MEDIA_DIR))} dish photos ({r_kb:.1f} KB)")


if __name__ == "__main__":
    main()
