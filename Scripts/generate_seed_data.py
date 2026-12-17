#!/usr/bin/env python3
"""Deterministically generates all bundled UTF-8 JSON seed datasets for Atlet."""
import json
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
OUT_DIR = os.path.join(ROOT_DIR, "Atlet", "Resources", "SeedData")

sys.path.insert(0, os.path.join(SCRIPT_DIR, "seed_data"))

from exercises_data import build_exercises
from programs_data import build_programs
from foods_data import build_foods
from recipes_data import build_recipes
from articles_data import build_articles


def write_json(filename: str, payload) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
        f.write("\n")
    return path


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
