#!/usr/bin/env python3
"""Static & integrity verifier for the Atlet iOS repository (runs on Windows, macOS, and Linux)."""
import json
import os
import plistlib
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEED_DIR = os.path.join(ROOT, "Atlet", "Resources", "SeedData")

errors = []
warnings = []


def err(msg: str) -> None:
    errors.append(msg)


def warn(msg: str) -> None:
    warnings.append(msg)


def load_json(name: str):
    path = os.path.join(SEED_DIR, name)
    if not os.path.isfile(path):
        err(f"Missing seed file: {path}")
        return None
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def verify_seed_data():
    exercises = load_json("exercises.json")
    programs = load_json("programs.json")
    foods = load_json("foods_ru.json")
    recipes = load_json("recipes.json")
    articles = load_json("articles.json")
    if any(x is None for x in (exercises, programs, foods, recipes, articles)):
        return

    # 1. Counts
    if len(exercises) < 200:
        err(f"exercises.json has {len(exercises)} items; expected >= 200")
    if len(programs) < 20:
        err(f"programs.json has {len(programs)} items; expected >= 20")
    if len(foods) < 250:
        err(f"foods_ru.json has {len(foods)} items; expected >= 250")
    if len(recipes) < 1000:
        err(f"recipes.json has {len(recipes)} items; expected >= 1000")
    for rec in recipes:
        for req_k in ("description", "difficulty", "equipment", "storageAdvice"):
            val = rec.get(req_k)
            if not val:
                err(f"Recipe {rec.get('id')} is missing rich metadata field '{req_k}'")
                break
    if len(articles) < 15:
        err(f"articles.json has {len(articles)} items; expected >= 15")

    # 2. Exercises coverage & integrity
    expected_muscles = {
        "chest", "lats", "upperBack", "frontDelts", "sideDelts", "rearDelts",
        "biceps", "triceps", "forearms", "quads", "hamstrings", "glutes",
        "calves", "abs", "core",
    }
    expected_equipment = {
        "barbell", "dumbbell", "machine", "cable",
        "pullUpBar", "dipBars", "bodyweight", "resistanceBand",
    }
    ex_ids = set()
    found_muscles = set()
    found_equipment = set()

    for ex in exercises:
        if ex["id"] in ex_ids:
            err(f"Duplicate exercise id: {ex['id']}")
        ex_ids.add(ex["id"])
        found_muscles.add(ex["primaryMuscle"])
        found_equipment.add(ex["equipment"])
        if len(ex["techniqueSteps"]) < 3 or len(ex["commonMistakes"]) < 2:
            err(f"Incomplete technique/mistakes in exercise {ex['id']}")

    for ex in exercises:
        for alt in ex["alternativeIds"]:
            if alt not in ex_ids:
                err(f"Exercise {ex['id']} references unknown alternative {alt}")

    if found_muscles != expected_muscles:
        err(f"Missing muscle groups in exercises.json: {expected_muscles - found_muscles}")
    if found_equipment != expected_equipment:
        err(f"Missing equipment types in exercises.json: {expected_equipment - found_equipment}")

    # 3. Programs integrity
    durations = set()
    for prog in programs:
        durations.add(prog["durationWeeks"])
        if len(prog["days"]) != prog["daysPerWeek"]:
            err(f"Program {prog['id']} days count mismatch ({len(prog['days'])} vs {prog['daysPerWeek']})")
        for day in prog["days"]:
            for ex in day["exercises"]:
                if ex["exerciseId"] not in ex_ids:
                    err(f"Program {prog['id']} references unknown exerciseId {ex['exerciseId']}")

    for req_dur in (4, 6, 8, 12):
        if req_dur not in durations:
            err(f"Missing program duration {req_dur} weeks")

    # 4. Foods & Recipes integrity + exact macro verification
    food_map = {}
    for food in foods:
        if food["id"] in food_map:
            err(f"Duplicate food id: {food['id']}")
        food_map[food["id"]] = food

    required_featured_categories = {
        "breakfast", "lunch", "dinner", "snack", "meat", "fishSeafood",
        "salad", "soup", "pasta", "sideDish", "bakery", "dessert",
        "asian", "european", "russian", "highProtein", "homeStyle",
        "fastFood", "drinks", "quickBudget",
    }
    found_categories = set()
    seen_recipe_ids = set()
    seen_recipe_names = set()

    for rec in recipes:
        rid = rec["id"]
        norm_name = " ".join(rec["name"].lower().split())
        if rid in seen_recipe_ids:
            err(f"Duplicate recipe id: {rid}")
        seen_recipe_ids.add(rid)
        if norm_name in seen_recipe_names:
            err(f"Duplicate recipe name: {rec['name']}")
        seen_recipe_names.add(norm_name)
        if not rec.get("nutritionSource"):
            err(f"Recipe {rid} missing nutritionSource")
        if (rec.get("totalWeightGrams") or 0) <= 0:
            err(f"Recipe {rid} missing positive totalWeightGrams")
        for key in ("kcalPer100g", "proteinPer100g", "fatPer100g", "carbsPer100g"):
            if key not in rec:
                err(f"Recipe {rid} missing {key}")
        for cat in rec["categories"]:
            found_categories.add(cat)
        servings = max(1, rec["servings"])
        calc_kcal = 0.0
        calc_p = 0.0
        calc_f = 0.0
        calc_c = 0.0
        for ing in rec["ingredients"]:
            fid = ing["foodId"]
            if fid not in food_map:
                err(f"Recipe {rec['id']} references unknown foodId {fid}")
                continue
            f = food_map[fid]
            factor = ing["grams"] / 100.0
            calc_kcal += f["kcalPer100g"] * factor
            calc_p += f["proteinPer100g"] * factor
            calc_f += f["fatPer100g"] * factor
            calc_c += f["carbsPer100g"] * factor

        if abs(rec["kcalPerServing"] - calc_kcal / servings) > 1.5:
            err(f"Recipe {rec['id']} kcal mismatch: {rec['kcalPerServing']} vs {calc_kcal / servings:.1f}")
        if abs(rec["proteinPerServing"] - calc_p / servings) > 0.2:
            err(f"Recipe {rec['id']} protein mismatch")
        if abs(rec["fatPerServing"] - calc_f / servings) > 0.2:
            err(f"Recipe {rec['id']} fat mismatch")
        if abs(rec["carbsPerServing"] - calc_c / servings) > 0.2:
            err(f"Recipe {rec['id']} carbs mismatch")

    if not required_featured_categories.issubset(found_categories):
        err(f"Missing recipe categories: {required_featured_categories - found_categories}")

    # 5. Articles
    for art in articles:
        if not art.get("sources"):
            err(f"Article {art['id']} missing sources")


def strip_swift_strings_and_comments(text: str) -> str:
    # Simple state machine for balanced delimiter checks without tripping on strings/comments
    out = []
    i = 0
    n = len(text)
    in_line_comment = False
    in_block_comment = 0
    in_string = False

    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""

        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
                out.append(ch)
            i += 1
            continue

        if in_block_comment > 0:
            if ch == "/" and nxt == "*":
                in_block_comment += 1
                i += 2
            elif ch == "*" and nxt == "/":
                in_block_comment -= 1
                i += 2
            else:
                i += 1
            continue

        if in_string:
            if ch == "\\":
                i += 2
                continue
            if ch == '"':
                in_string = False
            i += 1
            continue

        if ch == "/" and nxt == "/":
            in_line_comment = True
            i += 2
            continue
        if ch == "/" and nxt == "*":
            in_block_comment += 1
            i += 2
            continue
        if ch == '"':
            in_string = True
            i += 1
            continue

        out.append(ch)
        i += 1
    return "".join(out)


def verify_swift_files():
    swift_files = []
    for base in ("Atlet", "AtletWidgets", "AtletTests"):
        base_dir = os.path.join(ROOT, base)
        for root_dir, _, files in os.walk(base_dir):
            for fn in files:
                if fn.endswith(".swift"):
                    swift_files.append(os.path.join(root_dir, fn))

    if len(swift_files) < 35:
        err(f"Expected >= 35 Swift files, found {len(swift_files)}")

    secret_patterns = [
        re.compile(r"sk-[A-Za-z0-9]{20,}"),
        re.compile(r"AIza[0-9A-Za-z\-_]{30,}"),
    ]

    for path in swift_files:
        rel = os.path.relpath(path, ROOT)
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()

        if "@Attribute(.unique)" in content:
            err(f"CloudKit-incompatible @Attribute(.unique) found in {rel}")
        if ".foregroundColor(" in content:
            err(f"Deprecated .foregroundColor found in {rel}; use .foregroundStyle")
        if "NavigationView" in content:
            err(f"Deprecated NavigationView found in {rel}; use NavigationStack")
        if "fatalError(\"TODO" in content:
            err(f"Placeholder fatalError found in {rel}")
        for pat in secret_patterns:
            if pat.search(content):
                err(f"Potential hardcoded API secret found in {rel}")

        stripped = strip_swift_strings_and_comments(content)
        # Check brace balance per file
        if stripped.count("{") != stripped.count("}"):
            err(f"Unbalanced curly braces in {rel}: {{={stripped.count('{')} }}={stripped.count('}')}")
        if stripped.count("(") != stripped.count(")"):
            err(f"Unbalanced parentheses in {rel}: (={stripped.count('(')} )={stripped.count(')')}")

        if ".glassEffect(" in stripped and not rel.endswith("LiquidGlass.swift"):
            err(f"Unguarded .glassEffect( outside LiquidGlass.swift in {rel}")

        if rel.startswith("AtletWidgets" + os.sep) or rel.startswith("AtletWidgets/"):
            for forbidden in ("HapticManager", "SeedMediaCatalog", "AppPreferencesStore", "RetinaImageLoader"):
                if forbidden in stripped:
                    err(f"Widget extension target references main-app symbol {forbidden} in {rel}")

        imports = set(re.findall(r"^\s*import\s+(\w+)", content, re.M))
        if (".fileExporter(" in stripped or ".fileImporter(" in stripped) and "UniformTypeIdentifiers" not in imports:
            err(f"Missing 'import UniformTypeIdentifiers' for .json fileExporter/fileImporter in {rel}")
        if ("UIPasteboard" in stripped or "UIImagePickerController" in stripped) and "UIKit" not in imports:
            err(f"Missing 'import UIKit' in {rel}")
        if "struct " in stripped and "View" in stripped and "Timer.scheduledTimer" in stripped:
            err(f"Escaping Timer.scheduledTimer inside struct View in {rel}; use .task(id:) instead")
        for mgen in re.finditer(r"func\s+\w+<([^>]+)>\s*\(([^)]*)\)", stripped, re.S):
            gen_names = [g.split(":")[0].strip() for g in mgen.group(1).split(",")]
            params_block = mgen.group(2)
            for gn in gen_names:
                if gn and re.search(rf":\s*{re.escape(gn)}\s*=", params_block):
                    err(f"Generic parameter '{gn}' has a concrete default argument in {rel}")


def verify_project_and_plists():
    project_yml = os.path.join(ROOT, "project.yml")
    if not os.path.isfile(project_yml):
        err("Missing project.yml")
    else:
        with open(project_yml, "r", encoding="utf-8") as f:
            yml = f.read()
        if 'SWIFT_VERSION: "5.0"' not in yml:
            err('project.yml must set SWIFT_VERSION: "5.0"')
        if "com.atlet.fitness" not in yml:
            err("project.yml missing stable bundle identifier com.atlet.fitness")

    # Native Media & Atlases inside Atlet/Resources
    atlet_media_dir = os.path.join(ROOT, "Atlet", "Resources", "Media")
    if not os.path.isdir(atlet_media_dir):
        err("Missing Atlet/Resources/Media directory")
    else:
        for dataset_name, fields in (
            ("exercises.json", ("startImage", "endImage")),
            ("programs.json", ("coverImage",)),
            ("recipes.json", ("dishImage",)),
        ):
            items = load_json(dataset_name) or []
            for item in items:
                for field in fields:
                    ref = item.get(field)
                    if not ref:
                        err(f"Atlet SeedData/{dataset_name} ({item.get('id')}) missing {field}")
                        continue
                    rel_clean = ref[2:] if ref.startswith("./") else ref.lstrip("/")
                    if rel_clean.startswith("media/"):
                        rel_clean = rel_clean[len("media/"):]
                    full_media = os.path.join(atlet_media_dir, rel_clean.replace("/", os.sep))
                    if not os.path.isfile(full_media) or os.path.getsize(full_media) <= 0:
                        err(f"Missing bundled native media file Atlet/Resources/Media/{rel_clean}")

    anatomy_json = load_json("anatomy_atlas.json")
    if anatomy_json is not None:
        for gender in ("male", "female"):
            for side in ("front", "back"):
                if gender not in anatomy_json or side not in anatomy_json[gender]:
                    err(f"anatomy_atlas.json missing {gender}.{side}")

    taxonomy_json = load_json("food_taxonomy.json")
    if taxonomy_json is not None:
        classes = taxonomy_json.get("classes", [])
        if len(classes) < 300:
            err(f"food_taxonomy.json has {len(classes)} classes; expected >= 300")

    # Plists
    for plist_rel in ("Atlet/App/Info.plist", "AtletWidgets/Info.plist",
                      "Atlet/Entitlements/Atlet.entitlements",
                      "Atlet/Entitlements/AtletFull.entitlements",
                      "Atlet/Entitlements/AtletWidgets.entitlements"):
        p = os.path.join(ROOT, plist_rel)
        if not os.path.isfile(p):
            err(f"Missing plist/entitlements: {plist_rel}")
            continue
        with open(p, "rb") as f:
            parsed = plistlib.load(f)
        if plist_rel == "Atlet/Entitlements/Atlet.entitlements" and parsed:
            err(f"Free sideload Atlet.entitlements must be empty, found keys: {list(parsed.keys())}")
        if plist_rel == "Atlet/App/Info.plist":
            for req_key in ("NSCameraUsageDescription", "NSPhotoLibraryUsageDescription", "NSSupportsLiveActivities", "UILaunchScreen"):
                if req_key not in parsed:
                    err(f"Atlet/App/Info.plist missing required key {req_key}")

    # AppIcon PNG
    icon_path = os.path.join(ROOT, "Atlet", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")
    if not os.path.isfile(icon_path):
        err("Missing AppIcon-1024.png")
    else:
        with open(icon_path, "rb") as f:
            head = f.read(24)
        if not head.startswith(b"\x89PNG\r\n\x1a\n"):
            err("AppIcon-1024.png is not a valid PNG")
        else:
            w, h = struct.unpack("!II", head[16:24])
            if (w, h) != (1024, 1024):
                err(f"AppIcon-1024.png has dimensions {w}x{h}, expected 1024x1024")

    # GitHub Actions workflow
    wf_path = os.path.join(ROOT, ".github", "workflows", "build-ios.yml")
    if not os.path.isfile(wf_path):
        err("Missing .github/workflows/build-ios.yml")
    else:
        with open(wf_path, "r", encoding="utf-8") as f:
            wf = f.read()
        for token in ("xcodegen generate", "ARCHS=arm64", "Atlet-iOS-ARM64.ipa", "actions/upload-artifact@v4"):
            if token not in wf:
                err(f"Workflow missing expected step/token: {token}")


def verify_pwa_docs():
    docs_dir = os.path.join(ROOT, "docs")
    required_files = [
        "index.html",
        "manifest.webmanifest",
        "sw.js",
        "css/app.css",
        "js/constants.js",
        "js/profileStore.js",
        "js/storage.js",
        "js/engines.js",
        "js/foodVision.js",
        "js/visionStorage.js",
        "js/visionSegmentation.js",
        "js/localVisionEngine.js",
        "js/anatomyData.js",
        "js/charts.js",
        "js/activeWorkout.js",
        "js/views.js",
        "js/app.js",
        "data/food_taxonomy.json",
        "data/food_prototypes_meta.json",
        "data/food_prototypes_f16.bin",
    ]
    for rel in required_files:
        if not os.path.isfile(os.path.join(docs_dir, rel)):
            err(f"Missing PWA file: docs/{rel}")

    # Check no hardcoded API secrets in docs/ or server/
    secret_pats = [
        re.compile(r"sk-[A-Za-z0-9]{20,}"),
        re.compile(r"AIza[0-9A-Za-z\-_]{25,}"),
    ]
    for scan_root in (docs_dir, os.path.join(ROOT, "server")):
        if not os.path.isdir(scan_root):
            continue
        for root, _, files in os.walk(scan_root):
            for fn in files:
                if os.path.splitext(fn)[1].lower() in (".js", ".py", ".toml", ".md", ".html", ".json"):
                    fp = os.path.join(root, fn)
                    with open(fp, "r", encoding="utf-8", errors="ignore") as f:
                        txt = f.read()
                    for pat in secret_pats:
                        if pat.search(txt):
                            err(f"Potential hardcoded API secret found in {os.path.relpath(fp, ROOT)}")

    # Verify manifest JSON
    manifest_path = os.path.join(docs_dir, "manifest.webmanifest")
    if os.path.isfile(manifest_path):
        with open(manifest_path, "r", encoding="utf-8") as f:
            m = json.load(f)
        if m.get("display") != "standalone":
            err("manifest.webmanifest must set display: standalone")

    # Verify PWA icons dimensions
    for icon_rel, expected_sz in (
        ("icons/apple-touch-icon.png", 180),
        ("icons/icon-192.png", 192),
        ("icons/icon-512.png", 512),
    ):
        p = os.path.join(docs_dir, icon_rel)
        if not os.path.isfile(p):
            err(f"Missing PWA icon: docs/{icon_rel}")
        else:
            with open(p, "rb") as f:
                head = f.read(24)
            w, h = struct.unpack("!II", head[16:24])
            if (w, h) != (expected_sz, expected_sz):
                err(f"docs/{icon_rel} dimensions {w}x{h}, expected {expected_sz}x{expected_sz}")

    # Verify docs/data/*.json matches Atlet/Resources/SeedData/*.json
    for fn in ("exercises.json", "programs.json", "foods_ru.json", "recipes.json", "articles.json"):
        src = os.path.join(SEED_DIR, fn)
        dst = os.path.join(docs_dir, "data", fn)
        if not os.path.isfile(dst):
            err(f"Missing synced PWA seed file: docs/data/{fn}")
        elif os.path.isfile(src):
            with open(src, "rb") as f1, open(dst, "rb") as f2:
                if f1.read() != f2.read():
                    err(f"docs/data/{fn} is out of sync with Atlet/Resources/SeedData/{fn}")

    # Verify media paths in exercises, programs, and recipes exist and are non-empty under docs/
    def check_media_ref(dataset_name: str, rel_path: str | None, label: str) -> None:
        if not rel_path or not isinstance(rel_path, str):
            err(f"{dataset_name} ({label}) is missing media path")
            return
        clean = rel_path[2:] if rel_path.startswith("./") else rel_path.lstrip("/")
        full_path = os.path.join(docs_dir, clean.replace("/", os.sep))
        if not os.path.isfile(full_path) or os.path.getsize(full_path) <= 0:
            err(f"{dataset_name} ({label}) points to missing/empty media file: docs/{clean}")

    ex_path = os.path.join(docs_dir, "data", "exercises.json")
    if os.path.isfile(ex_path):
        with open(ex_path, "r", encoding="utf-8") as f:
            for ex in json.load(f):
                eid = ex.get("id", "unknown")
                check_media_ref("exercises.json", ex.get("startImage"), f"{eid}:startImage")
                check_media_ref("exercises.json", ex.get("endImage"), f"{eid}:endImage")

    prog_path = os.path.join(docs_dir, "data", "programs.json")
    if os.path.isfile(prog_path):
        with open(prog_path, "r", encoding="utf-8") as f:
            for prog in json.load(f):
                pid = prog.get("id", "unknown")
                check_media_ref("programs.json", prog.get("coverImage"), f"{pid}:coverImage")

    rec_path = os.path.join(docs_dir, "data", "recipes.json")
    if os.path.isfile(rec_path):
        with open(rec_path, "r", encoding="utf-8") as f:
            for rec in json.load(f):
                rid = rec.get("id", "unknown")
                check_media_ref("recipes.json", rec.get("dishImage"), f"{rid}:dishImage")


def main() -> int:
    verify_seed_data()
    verify_swift_files()
    verify_project_and_plists()
    verify_pwa_docs()

    for w in warnings:
        print(f"[WARN] {w}")
    for e in errors:
        print(f"[ERROR] {e}")

    if errors:
        print(f"\nVerification FAILED with {len(errors)} error(s).")
        return 1

    print("Verification PASSED: all seed datasets, referential integrity, macro math, Swift hygiene, plists, and CI config are valid.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
