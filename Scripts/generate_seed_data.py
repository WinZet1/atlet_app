#!/usr/bin/env python3
"""Deterministically generates all bundled UTF-8 JSON seed datasets for Atlet."""
import json
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
OUT_DIRS = [
    os.path.join(ROOT_DIR, "Atlet", "Resources", "SeedData"),
    os.path.join(ROOT_DIR, "docs", "data"),
]

sys.path.insert(0, os.path.join(SCRIPT_DIR, "seed_data"))

from exercises_data import build_exercises
from programs_data import build_programs
from foods_data import build_foods
from recipes_data import build_recipes
from articles_data import build_articles


def write_json(filename: str, payload) -> None:
    for out_dir in OUT_DIRS:
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, filename)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
            f.write("\n")


def main() -> None:
    exercises = build_exercises()
    exercise_ids = {e["id"] for e in exercises}
    programs = build_programs()

    # Validate program exercise references immediately
    for p in programs:
        for d in p["days"]:
            for ex in d["exercises"]:
                if ex["exerciseId"] not in exercise_ids:
                    raise ValueError(f"Program {p['id']} references unknown exercise {ex['exerciseId']}")

    foods = build_foods()
    food_map = {f["id"]: f for f in foods}
    recipes = build_recipes(food_map)
    articles = build_articles()

    # Preserve persistent media mappings if already synced
    docs_data = os.path.join(ROOT_DIR, "docs", "data")
    ex_map_path = os.path.join(docs_data, "exercise_media_map.json")
    if os.path.isfile(ex_map_path):
        ex_media = json.load(open(ex_map_path, "r", encoding="utf-8"))
        for ex in exercises:
            if ex["id"] in ex_media:
                ex.update(ex_media[ex["id"]])

    prog_map_path = os.path.join(docs_data, "program_media_map.json")
    if os.path.isfile(prog_map_path):
        prog_media = json.load(open(prog_map_path, "r", encoding="utf-8"))
        for p in programs:
            if p["id"] in prog_media:
                p["coverImage"] = prog_media[p["id"]]

    rec_map_path = os.path.join(docs_data, "recipe_media_map.json")
    if os.path.isfile(rec_map_path):
        rec_media = json.load(open(rec_map_path, "r", encoding="utf-8"))
        for r in recipes:
            if r["id"] in rec_media:
                r["dishImage"] = rec_media[r["id"]]

    write_json("exercises.json", exercises)
    write_json("programs.json", programs)
    write_json("foods_ru.json", foods)
    write_json("recipes.json", recipes)
    write_json("articles.json", articles)

    print(f"exercises.json : {len(exercises)} items")
    print(f"programs.json  : {len(programs)} items")
    print(f"foods_ru.json  : {len(foods)} items")
    print(f"recipes.json   : {len(recipes)} items")
    print(f"articles.json  : {len(articles)} items")


if __name__ == "__main__":
    main()
