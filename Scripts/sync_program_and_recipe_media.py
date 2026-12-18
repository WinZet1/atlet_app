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

# 72 clean, realistic dish photographs from TheMealDB (verified URLs)
DISH_SOURCES = {
    # Existing 24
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
    # Expanded 48 verified photos across all 20 categories
    "dish_shchi_cabbage_soup": "https://www.themealdb.com/images/media/meals/60oc3k1699009846.jpg",
    "dish_rosol_chicken_soup": "https://www.themealdb.com/images/media/meals/lx1kkj1593349302.jpg",
    "dish_split_pea_soup": "https://www.themealdb.com/images/media/meals/xxtsvx1511814083.jpg",
    "dish_tomato_cream_soup": "https://www.themealdb.com/images/media/meals/stpuws1511191310.jpg",
    "dish_broccoli_cream_soup": "https://www.themealdb.com/images/media/meals/tvvxpv1511191952.jpg",
    "dish_carrot_cream_soup": "https://www.themealdb.com/images/media/meals/jcr46d1614763831.jpg",
    "dish_french_onion_soup": "https://www.themealdb.com/images/media/meals/xvrrux1511783685.jpg",
    "dish_laksa_noodle_soup": "https://www.themealdb.com/images/media/meals/rvypwy1503069308.jpg",
    "dish_hot_sour_soup": "https://www.themealdb.com/images/media/meals/1529445893.jpg",
    "dish_egg_drop_soup": "https://www.themealdb.com/images/media/meals/1529446137.jpg",
    "dish_pierogi_dumplings": "https://www.themealdb.com/images/media/meals/45xxr21593348847.jpg",
    "dish_beef_stroganoff": "https://www.themealdb.com/images/media/meals/svprys1511176755.jpg",
    "dish_goulash_stew": "https://www.themealdb.com/images/media/meals/n1hcou1628770088.jpg",
    "dish_pot_roast_beef": "https://www.themealdb.com/images/media/meals/ursuup1487348423.jpg",
    "dish_steak_diane": "https://www.themealdb.com/images/media/meals/vussxq1511882648.jpg",
    "dish_duck_confit": "https://www.themealdb.com/images/media/meals/wvpvsu1511786158.jpg",
    "dish_pork_apple_skillet": "https://www.themealdb.com/images/media/meals/h3ijwo1581013377.jpg",
    "dish_souvlaki_kebab": "https://www.themealdb.com/images/media/meals/rjhf741585564676.jpg",
    "dish_french_onion_chicken": "https://www.themealdb.com/images/media/meals/b5ft861583188991.jpg",
    "dish_potato_gratin_chicken": "https://www.themealdb.com/images/media/meals/qwrtut1468418027.jpg",
    "dish_teriyaki_chicken": "https://www.themealdb.com/images/media/meals/wvpsxx1468256321.jpg",
    "dish_pasta_bolognese": "https://www.themealdb.com/images/media/meals/sutysw1468247559.jpg",
    "dish_pasta_carbonara": "https://www.themealdb.com/images/media/meals/llcbn01574260722.jpg",
    "dish_fettuccine_alfredo": "https://www.themealdb.com/images/media/meals/0jv5gx1661040802.jpg",
    "dish_shrimp_linguine": "https://www.themealdb.com/images/media/meals/usywpp1511189717.jpg",
    "dish_lasagna_bake": "https://www.themealdb.com/images/media/meals/rvxxuy1468312893.jpg",
    "dish_yaki_udon": "https://www.themealdb.com/images/media/meals/wrustq1511475474.jpg",
    "dish_sushi_platter": "https://www.themealdb.com/images/media/meals/g046bb1663960946.jpg",
    "dish_katsudon_bowl": "https://www.themealdb.com/images/media/meals/d8f6qx1604182128.jpg",
    "dish_gohan_rice": "https://www.themealdb.com/images/media/meals/kw92t41604181871.jpg",
    "dish_shrimp_fried_noodles": "https://www.themealdb.com/images/media/meals/1529445434.jpg",
    "dish_honey_teriyaki_salmon": "https://www.themealdb.com/images/media/meals/xxyupu1468262513.jpg",
    "dish_salmon_avocado_salad": "https://www.themealdb.com/images/media/meals/1549542994.jpg",
    "dish_greek_chicken_salad": "https://www.themealdb.com/images/media/meals/k29viq1585565980.jpg",
    "dish_pizza_margherita": "https://www.themealdb.com/images/media/meals/x0lk931587671540.jpg",
    "dish_burger_tzatziki": "https://www.themealdb.com/images/media/meals/k420tj1585565244.jpg",
    "dish_chicken_sandwich": "https://www.themealdb.com/images/media/meals/sbx7n71587673021.jpg",
    "dish_shawarma_plate": "https://www.themealdb.com/images/media/meals/kcv6hj1598733479.jpg",
    "dish_chicken_tacos": "https://www.themealdb.com/images/media/meals/ypxvwv1505333929.jpg",
    "dish_fish_tacos": "https://www.themealdb.com/images/media/meals/uvuyxu1503067369.jpg",
    "dish_shakshuka_pan": "https://www.themealdb.com/images/media/meals/g373701551450225.jpg",
    "dish_breakfast_potatoes": "https://www.themealdb.com/images/media/meals/1550441882.jpg",
    "dish_banana_pancakes": "https://www.themealdb.com/images/media/meals/sywswr1511383814.jpg",
    "dish_nalesniki_crepes": "https://www.themealdb.com/images/media/meals/58bkyo1593350017.jpg",
    "dish_croissant_rogaliki": "https://www.themealdb.com/images/media/meals/7mxnzz1593350801.jpg",
    "dish_cream_cheese_tart": "https://www.themealdb.com/images/media/meals/wurrux1468416624.jpg",
    "dish_apple_tart_pie": "https://www.themealdb.com/images/media/meals/wxywrq1468235067.jpg",
    "dish_ny_cheesecake": "https://www.themealdb.com/images/media/meals/swttys1511385853.jpg",
}


def pick_dish_for_recipe(recipe):
    name = recipe["name"].lower()
    cats = set(recipe["categories"])
    ing_ids = {i["foodId"] for i in recipe["ingredients"]}

    # Drinks & Smoothies
    if "smoothie" in cats or "смузи" in name or "шейк" in name or "коктейль" in name or "ласси" in name or "морс" in name:
        return "dish_protein_smoothie"
    if "drinks" in cats:
        return "dish_kefir_fruit_snack" if "espresso_coffee" not in ing_ids else "dish_protein_smoothie"

    # Soups
    if "soup" in cats or "суп" in name or "борщ" in name or "щи" in name or "уха" in name or "рассольник" in name or "харчо" in name or "шурпа" in name or "окрошк" in name or "свекольник" in name:
        if "рамен" in name or "лакса" in name or "фо " in name or "удон" in name or "вонтон" in name or "фунчоз" in name:
            return "dish_laksa_noodle_soup"
        if "кисло-острый" in name or "кимчи" in name or "том ям" in name or "том кха" in name:
            return "dish_hot_sour_soup"
        if "борщ" in name or "щи" in name or "свекольник" in name or "харчо" in name or "солянк" in name:
            return "dish_shchi_cabbage_soup"
        if "луковый" in name:
            return "dish_french_onion_soup"
        if "томат" in name or "гаспачо" in name:
            return "dish_tomato_cream_soup"
        if "брокколи" in name or "зелён" in name or "кабачк" in name or "шпинат" in name or "окрошк" in name:
            return "dish_broccoli_cream_soup"
        if "тыкв" in name or "морков" in name:
            return "dish_carrot_cream_soup"
        if "горох" in name or "чечевиц" in name:
            return "dish_split_pea_soup"
        if "гриб" in name or "лапш" in name or "курин" in name or "фрикадельк" in name:
            return "dish_rosol_chicken_soup"
        if "уха" in name or "рыб" in name or "креветк" in name or "сёмг" in name:
            return "dish_egg_drop_soup"
        return "dish_lentil_soup"

    # Bakery & Fast Food
    if "пицц" in name:
        return "dish_pizza_margherita"
    if "бургер" in name:
        return "dish_burger_tzatziki"
    if "шаверм" in name or "шаурм" in name or "буррито" in name or "лаваш" in name or "ролл" in name:
        if "спринг" in name:
            return "dish_lavash_wrap"
        return "dish_shawarma_plate"
    if "тако" in name or "кесадиль" in name or "начос" in name:
        return "dish_fish_tacos" if ("fishSeafood" in cats) else "dish_chicken_tacos"
    if "сэндвич" in name or "хот-дог" in name or "бутерброд" in name or "тост" in name:
        if "авокадо" in name:
            return "dish_avocado_egg_toast"
        return "dish_chicken_sandwich"
    if "блин" in name or "панкейк" in name or "оладь" in name or "драник" in name or "овсяноблин" in name:
        if "банан" in name or "панкейк" in name:
            return "dish_banana_pancakes"
        return "dish_nalesniki_crepes"
    if "круассан" in name or "слойк" in name or "булочк" in name or "хачапури" in name:
        return "dish_croissant_rogaliki"
    if "киш" in name or "пирог" in name or "шарлотк" in name or "кекс" in name or "маффин" in name or "хлеб" in name or "фокачч" in name:
        if "яблок" in name or "шарлотк" in name or "вишн" in name:
            return "dish_apple_tart_pie"
        if "шоколад" in name or "брауни" in name:
            return "dish_chocolate_protein_dessert"
        return "dish_cream_cheese_tart"

    # Desserts
    if "dessert" in cats:
        if "чизкейк" in name or "запеканк" in name or "ватрушк" in name or "суфле" in name:
            return "dish_ny_cheesecake"
        if "шоколад" in name or "брауни" in name or "какао" in name or "трюфел" in name or "тирамису" in name:
            return "dish_chocolate_protein_dessert"
        if "сырник" in name or "вафл" in name:
            return "dish_syrniki_berries"
        return "dish_berry_parfait_dessert"

    # Pasta & Asian noodles
    if "лазанья" in name or "запеканка из макарон" in name:
        return "dish_lasagna_bake"
    if "удон" in name or "соба" in name or "пад тай" in name or "фунчоз" in name or "рисовая лапша" in name or "чапче" in name:
        if "креветк" in name:
            return "dish_shrimp_fried_noodles"
        if "соба" in name:
            return "dish_soba_noodles"
        return "dish_yaki_udon"
    if "pasta" in cats or "паста" in name or "спагетти" in name or "макарон" in name or "феттучини" in name or "пенне" in name or "тальятелле" in name or "фарфалле" in name or "лингвини" in name:
        if "болоньезе" in name or "флотски" in name or "митбол" in name or "арабб" in name or "аррабб" in name or "норм" in name:
            return "dish_pasta_bolognese"
        if "карбонара" in name:
            return "dish_pasta_carbonara"
        if "креветк" in name or "морепродукт" in name or "алио" in name:
            return "dish_shrimp_linguine"
        if "альфредо" in name or "сыр" in name or "сливочн" in name or "песто" in name:
            return "dish_fettuccine_alfredo"
        return "dish_beef_pasta"

    # Asian Rice, Bowls, Sushi
    if "поке" in name or "суши" in name or "онигири" in name or "кимбап" in name:
        return "dish_sushi_platter"
    if "пельмен" in name or "вареник" in name or "гёдза" in name:
        return "dish_pierogi_dumplings"
    if "гюдон" in name or "оякодон" in name or "кацудон" in name or "жареный рис" in name:
        return "dish_katsudon_bowl"
    if "карри" in name or "дал" in name or "тикка" in name or "масала" in name:
        return "dish_chickpea_curry"

    # Salads
    if "salad" in cats or "салат" in name or "винегрет" in name:
        if "лосос" in name or "сёмг" in name:
            return "dish_salmon_avocado_salad"
        if "тунец" in name or "тунц" in name or "нисуаз" in name or "мимоза" in name:
            return "dish_tuna_quinoa_bowl"
        if "греческ" in name or "цезарь" in name or "курин" in name or "индейк" in name or "говядин" in name or "стейк" in name:
            return "dish_greek_chicken_salad"
        return "dish_fresh_protein_salad"

    # Fish & Seafood
    if "fishSeafood" in cats:
        if "терияки" in name or "медово" in name or "азиатск" in name or "лосос" in name and "рис" in name:
            return "dish_honey_teriyaki_salmon"
        if "креветк" in name or "кальмар" in name or "мидии" in name or "морепродукт" in name:
            return "dish_seafood_plate"
        if "лосос" in name or "сёмг" in name or "форел" in name or "горбуш" in name or "скумбри" in name or "сельдь" in name:
            return "dish_salmon_potato"
        if "тунец" in name or "тунц" in name:
            return "dish_tuna_quinoa_bowl"
        return "dish_white_fish_broccoli"

    # Breakfasts
    if "breakfast" in cats:
        if "шакшука" in name or "фриттата" in name:
            return "dish_shakshuka_pan"
        if "омлет" in name or "скрэмбл" in name or "яичниц" in name:
            return "dish_omelet_spinach"
        if "сырник" in name or "запеканк" in name:
            return "dish_syrniki_berries"
        if "овсян" in name or "каша" in name or "отруб" in name:
            return "dish_oatmeal_berries"
        if "творог" in name or "творож" in name:
            return "dish_tvorog_bowl"
        return "dish_breakfast_potatoes"

    # Meat & Home Style
    if "бефстроганов" in name or "печен" in name:
        return "dish_beef_stroganoff"
    if "гуляш" in name or "азу" in name or "рагу" in name or "чахохбили" in name or "чили" in name or "бургунд" in name:
        return "dish_goulash_stew"
    if "стейк" in name or "медальон" in name:
        return "dish_steak_diane"
    if "утк" in name or "утин" in name:
        return "dish_duck_confit"
    if "шашлык" in name or "люля" in name or "кебаб" in name:
        return "dish_souvlaki_kebab"
    if "свин" in name or "оджахури" in name or "рёбрыш" in name:
        return "dish_pork_apple_skillet"
    if "котлет" in name or "тефтел" in name or "ёжик" in name or "гречаник" in name or "зразы" in name or "голубц" in name:
        return "dish_meatballs_mash"
    if "терияки" in name or "кунг пао" in name or "кисло-сладк" in name or "карааге" in name:
        return "dish_teriyaki_chicken"
    if "плов" in name or "рис" in name:
        return "dish_turkey_rice_veg"
    if "картофел" in name or "батат" in name or "пюре" in name:
        return "dish_breakfast_potatoes"
    if "гречк" in name:
        return "dish_chicken_buckwheat"
    if "говядин" in name or "телятин" in name or "баранин" in name:
        return "dish_pot_roast_beef"
    if "тофу" in name or "нут" in name or "фасол" in name or "чечевиц" in name:
        return "dish_tofu_stirfry"
    if "курин" in name or "индейк" in name:
        return "dish_french_onion_chicken"
    return "dish_chicken_buckwheat"


def main():
    os.makedirs(PROG_MEDIA_DIR, exist_ok=True)
    os.makedirs(REC_MEDIA_DIR, exist_ok=True)
    raw_dir = tempfile.mkdtemp(prefix="atlet_media_")

    # 1. Only resize/download covers or dishes if missing on disk (preserves optimized local media offline!)
    batch_lines = []
    for key, (src_path, mode) in RAW_COVERS.items():
        dst = os.path.join(PROG_MEDIA_DIR, f"{key}.jpg")
        if os.path.isfile(dst) and os.path.getsize(dst) > 2000:
            continue
        if not os.path.isfile(src_path):
            raise FileNotFoundError(f"Missing generated cover: {src_path}")
        batch_lines.append(f"{src_path}\t{dst}\t800\t450\t82\t{mode}")

    missing_dishes = [
        (k, u) for k, u in DISH_SOURCES.items()
        if not (os.path.isfile(os.path.join(REC_MEDIA_DIR, f"{k}.jpg")) and os.path.getsize(os.path.join(REC_MEDIA_DIR, f"{k}.jpg")) > 2000)
    ]
    if missing_dishes:
        def dl_dish(kv):
            key, url = kv
            raw_p = os.path.join(raw_dir, f"{key}.jpg")
            req = urllib.request.Request(url, headers={"User-Agent": "Atlet-Builder/1.0"})
            with urllib.request.urlopen(req, timeout=25) as r:
                with open(raw_p, "wb") as f:
                    f.write(r.read())
            dst_p = os.path.join(REC_MEDIA_DIR, f"{key}.jpg")
            return f"{raw_p}\t{dst_p}\t520\t346\t78\tfull"

        print(f"Downloading {len(missing_dishes)} missing dish photos...")
        with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
            dish_lines = list(pool.map(dl_dish, missing_dishes))
        batch_lines.extend(dish_lines)

    if batch_lines:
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
