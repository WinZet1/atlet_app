"""110+ original Russian recipes whose nutrition is deterministically calculated from foods_ru.json."""

# Categories: breakfast, lunch, dinner, snack, highProtein, simple, budget, mealPrep, meatless, dessert, smoothie
# Budget tiers: budget, standard, premium

RAW_RECIPES = [
    # --- BREAKFASTS (14) ---
    {
        "id": "rec_oatmeal_protein_banana",
        "name": "Овсянка на молоке с протеином и бананом",
        "categories": ["breakfast", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "budget",
        "ingredients": [("oats_rolled_dry", 60), ("milk_2_5", 200), ("whey_protein", 25), ("banana_peeled", 100), ("walnuts", 10)],
        "steps": [
            "Залейте овсяные хлопья молоком и варите 5–6 минут на среднем огне.",
            "Снимите с огня, дайте слегка остыть (1–2 минуты) и тщательно вмешайте протеин.",
            "Выложите сверху кружочки банана и измельчённый грецкий орех.",
        ],
        "substitutions": ["Молоко 2.5% можно заменить овсяным напитком без сахара.", "Вместо грецкого ореха подойдёт миндаль."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_omelet_spinach_cheese",
        "name": "Омлет с сыром и свежим шпинатом",
        "categories": ["breakfast", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "budget",
        "ingredients": [("chicken_egg", 180), ("milk_2_5", 50), ("spinach_fresh", 50), ("cheese_mozzarella_light", 30), ("olive_oil", 5)],
        "steps": [
            "Взбейте яйца с молоком и щепоткой соли.",
            "Слегка припустите шпинат на оливковом масле 1 минуту.",
            "Влейте яичную смесь, добавьте натёртый сыр и готовьте под крышкой 4–5 минут.",
        ],
        "substitutions": ["Моцареллу можно заменить лёгким Российским сыром или брынзой."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_syrniki_oven_tvorog",
        "name": "Запечённые творожные сырники с ягодами",
        "categories": ["breakfast", "highProtein", "dessert", "meatless", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("tvorog_5", 360), ("chicken_egg", 60), ("oat_flour", 50), ("blueberries", 80), ("honey", 15)],
        "steps": [
            "Смешайте творог, яйцо и овсяную муку до однородной пластичной массы.",
            "Сформируйте 6–8 сырников и выложите на пергамент.",
            "Выпекайте при 180°C около 18–20 минут, подавайте с ягодами и мёдом.",
        ],
        "substitutions": ["Овсяную муку можно заменить манной крупой.", "Голубику замените вишней или малиной."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_scrambled_eggs_toast_avocado",
        "name": "Скрэмбл с цельнозерновым тостом и авокадо",
        "categories": ["breakfast", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "standard",
        "ingredients": [("chicken_egg", 120), ("egg_white", 70), ("whole_grain_bread", 80), ("avocado_fresh", 60), ("tomato_fresh", 100)],
        "steps": [
            "Подсушите тосты на сухой сковороде или в тостере.",
            "Разомните авокадо вилкой с каплей лимонного сока и нанесите на хлеб.",
            "Приготовьте мягкий скрэмбл на слабом огне и подавайте с нарезанным помидором.",
        ],
        "substitutions": ["Вместо авокадо можно использовать 20 г творожного сыра или хумуса."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_lazy_overnight_oats_yogurt",
        "name": "Ленивая овсянка с греческим йогуртом и чиа",
        "categories": ["breakfast", "simple", "mealPrep", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "standard",
        "ingredients": [("oats_rolled_dry", 55), ("greek_yogurt_2", 150), ("milk_1_5", 100), ("chia_seeds", 12), ("strawberries", 100)],
        "steps": [
            "Соедините в банке овсянку, йогурт, молоко и семена чиа.",
            "Тщательно перемешайте, закройте крышкой и оставьте в холодильнике на ночь.",
            "Утром добавьте свежую нарезанную клубнику.",
        ],
        "substitutions": ["Клубнику легко заменить бананом или яблоком с корицей."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_buckwheat_milk_egg_breakfast",
        "name": "Гречка с яйцом пашот и сыром",
        "categories": ["breakfast", "budget", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("buckwheat_dry", 70), ("chicken_egg", 120), ("cheese_russian", 25), ("cucumber_fresh", 100)],
        "steps": [
            "Отварите гречку до готовности (12–15 минут).",
            "Приготовьте 2 яйца всмятку или пашот.",
            "Посыпьте тёплую гречку тёртым сыром, выложите яйца и подавайте со свежим огурцом.",
        ],
        "substitutions": ["Российский сыр замените брынзой или сулугуни."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_tvorog_bowl_banana_peanut",
        "name": "Творожная тарелка с арахисовой пастой и бананом",
        "categories": ["breakfast", "highProtein", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "budget",
        "ingredients": [("tvorog_5", 200), ("greek_yogurt_2", 60), ("banana_peeled", 100), ("peanut_butter", 15)],
        "steps": [
            "Разомните творог с греческим йогуртом до кремовой текстуры.",
            "Выложите сверху ломтики банана и полейте арахисовой пастой.",
        ],
        "substitutions": ["Арахисовую пасту можно заменить 15 г грецких орехов."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_protein_pancakes_oat",
        "name": "Овсяно-протеиновые панкейки",
        "categories": ["breakfast", "highProtein", "dessert", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("oats_rolled_dry", 50), ("egg_white", 120), ("milk_1_5", 70), ("whey_protein", 25), ("raspberries", 80)],
        "steps": [
            "Измельчите овсяные хлопья в блендере, добавьте белки, молоко и протеин.",
            "Выпекайте небольшие панкейки на антипригарной сковороде по 1.5–2 минуты с каждой стороны.",
            "Подавайте с малиной.",
        ],
        "substitutions": ["Белки можно заменить 2 цельными яйцами (калорийность увеличится за счёт желтков)."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_lavash_roll_turkey_cheese",
        "name": "Завтрак-ролл в лаваше с индейкой и омлетом",
        "categories": ["breakfast", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 12,
        "budgetTier": "standard",
        "ingredients": [("lavash_thin", 60), ("chicken_egg", 120), ("turkey_breast", 80), ("cheese_mozzarella_light", 25), ("tomato_fresh", 80)],
        "steps": [
            "Обжарьте нарезанную индейку на сухой сковороде 3–4 минуты, залейте взбитыми яйцами.",
            "Выложите омлет с индейкой, томатом и сыром на лист лаваша.",
            "Сверните ролл и подрумяньте на сковороде-гриль по 1 минуте с каждой стороны.",
        ],
        "substitutions": ["Индейку можно заменить куриным филе."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_shakshuka_classic",
        "name": "Шакшука с болгарским перцем и зеленью",
        "categories": ["breakfast", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("chicken_egg", 180), ("tomato_fresh", 200), ("bell_pepper", 100), ("onion_yellow", 50), ("olive_oil", 7), ("whole_grain_bread", 40)],
        "steps": [
            "Потушите на оливковом масле лук и сладкий перец 4 минуты.",
            "Добавьте нарезанные томаты и тушите до густого соуса.",
            "Сделайте 3 углубления, вбейте яйца и доведите под крышкой до схватывания белка.",
        ],
        "substitutions": ["Свежие томаты можно дополнить ложкой томатной пасты с водой."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_oat_pancake_cheese",
        "name": "Сырный овсяноблин с овощами",
        "categories": ["breakfast", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "budget",
        "ingredients": [("oats_rolled_dry", 45), ("chicken_egg", 120), ("milk_1_5", 40), ("cheese_russian", 25), ("cucumber_fresh", 100), ("tomato_fresh", 100)],
        "steps": [
            "Смешайте овсяные хлопья, яйца и молоко, дайте настояться 3 минуты.",
            "Вылейте на разогретую антипригарную сковороду и поджарьте с обеих сторон.",
            "На одну половину выложите тёртый сыр, накройте второй и подавайте с овощами.",
        ],
        "substitutions": ["Для большего белка используйте 1 цельное яйцо и 100 г белков."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_semolina_protein_berry",
        "name": "Лёгкая манно-протеиновая каша с вишней",
        "categories": ["breakfast", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 8,
        "budgetTier": "budget",
        "ingredients": [("semolina_dry", 45), ("milk_1_5", 250), ("whey_protein", 20), ("sour_cherry_frozen", 80)],
        "steps": [
            "Вскипятите молоко, тонкой струйкой всыпьте манку при постоянном помешивании и варите 3 минуты.",
            "Слегка остудите кашу и вмешайте протеин.",
            "Украсьте размороженной вишней.",
        ],
        "substitutions": ["Вишню можно заменить смородиной или малиной."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_corn_porridge_feta",
        "name": "Кукурузная каша с брынзой и зеленью",
        "categories": ["breakfast", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 18,
        "budgetTier": "budget",
        "ingredients": [("corn_grits_dry", 60), ("milk_1_5", 120), ("water_drinking", 150), ("cheese_feta", 40), ("green_onion", 20)],
        "steps": [
            "Смешайте молоко с водой, доведите до кипения и всыпьте кукурузную крупу.",
            "Варите на слабом огне 12–15 минут, периодически помешивая.",
            "Подавайте с раскрошенной брынзой и свежим зелёным луком.",
        ],
        "substitutions": ["Брынзу можно заменить творогом или адыгейским сыром."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_tofu_scramble_peppers",
        "name": "Скрэмбл из тофу с перцем и куркумой",
        "categories": ["breakfast", "meatless", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 12,
        "budgetTier": "budget",
        "ingredients": [("tofu_firm", 180), ("bell_pepper", 100), ("tomato_fresh", 100), ("olive_oil", 7), ("whole_grain_bread", 40)],
        "steps": [
            "Разомните тофу вилкой на крупные кусочки.",
            "Обжарьте нарезанный перец на оливковом масле 3 минуты, добавьте тофу, томаты и специи.",
            "Прогрейте 4–5 минут и подавайте с цельнозерновым хлебом.",
        ],
        "substitutions": ["По желанию добавьте горсть шпината в конце приготовления."],
        "isMealPrepFriendly": False,
    },

    # --- LUNCHES (14) ---
    {
        "id": "rec_chicken_buckwheat_broccoli",
        "name": "Куриное филе с гречкой и брокколи",
        "categories": ["lunch", "highProtein", "budget", "mealPrep", "simple"],
        "servings": 1,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("chicken_breast_raw", 180), ("buckwheat_dry", 75), ("broccoli_fresh", 150), ("olive_oil", 7), ("spices_mix", 3)],
        "steps": [
            "Отварите гречку (15 минут). Брокколи приготовьте на пару или в кипящей воде 4 минуты.",
            "Нарежьте куриную грудку кубиками и обжарьте на сковороде с маслом и специями до готовности.",
            "Соберите порцию в тарелке или контейнере для обеда.",
        ],
        "substitutions": ["Куриную грудку можно заменить филе индейки или треской."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_turkey_rice_vegetables",
        "name": "Индейка тушёная с рисом басмати и овощами",
        "categories": ["lunch", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 30,
        "budgetTier": "standard",
        "ingredients": [("turkey_breast", 340), ("rice_basmati_dry", 140), ("bell_pepper", 160), ("carrot_fresh", 100), ("olive_oil", 10), ("soy_sauce", 15)],
        "steps": [
            "Промойте и отварите рис басмати.",
            "Нарежьте индейку полосками, обжарьте на масле с морковью и перцем, влейте соевый соус и тушите 10 минут.",
            "Подавайте индейку поверх тёплого риса.",
        ],
        "substitutions": ["Басмати можно заменить бурым рисом или булгуром."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_beef_pasta_bolognese_light",
        "name": "Паста из твёрдых сортов с постным говяжьим соусом",
        "categories": ["lunch", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "standard",
        "ingredients": [("pasta_durum_dry", 150), ("beef_mince_lean", 300), ("tomato_fresh", 250), ("tomato_paste", 30), ("onion_yellow", 80), ("olive_oil", 8)],
        "steps": [
            "Отварите макароны до состояния аль денте.",
            "Обжарьте лук и постный говяжий фарш, добавьте нарезанные томаты и томатную пасту, тушите 12 минут.",
            "Соедините соус с пастой и прогрейте 1 минуту.",
        ],
        "substitutions": ["Говяжий фарш можно заменить фаршем из индейки."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_lentil_soup_chicken",
        "name": "Густой суп из красной чечевицы с курицей",
        "categories": ["lunch", "highProtein", "budget", "mealPrep"],
        "servings": 3,
        "prepTimeMinutes": 35,
        "budgetTier": "budget",
        "ingredients": [("lentils_red_dry", 180), ("chicken_breast_raw", 300), ("carrot_fresh", 120), ("onion_yellow", 100), ("potato_raw", 200), ("olive_oil", 10)],
        "steps": [
            "Отварите куриную грудку в 1.5 л воды и разберите на волокна.",
            "Добавьте в бульон промытую чечевицу и нарезанный картофель.",
            "Спассеруйте лук с морковью, добавьте в суп и варите ещё 15 минут до мягкости чечевицы.",
        ],
        "substitutions": ["Для вегетарианского варианта исключите курицу и добавьте ложку оливкового масла."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_tuna_quinoa_bowl",
        "name": "Боул с тунцом, киноа и свежими овощами",
        "categories": ["lunch", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 18,
        "budgetTier": "standard",
        "ingredients": [("tuna_canned_water", 130), ("quinoa_dry", 60), ("cucumber_fresh", 100), ("tomato_fresh", 100), ("corn_canned", 60), ("olive_oil", 8)],
        "steps": [
            "Отварите киноа (15 минут) и слегка остудите.",
            "Выложите в глубокую тарелку киноа, тунец, нарезанные овощи и кукурузу.",
            "Заправьте оливковым маслом и лимонным соком.",
        ],
        "substitutions": ["Киноа можно заменить бурым рисом или булгуром."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_chicken_thigh_bulgur_salad",
        "name": "Запечённое куриное бедро с булгуром и овощами",
        "categories": ["lunch", "budget", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "budget",
        "ingredients": [("chicken_thigh_skinless", 300), ("bulgur_dry", 140), ("zucchini_fresh", 200), ("bell_pepper", 140), ("olive_oil", 10)],
        "steps": [
            "Замаринуйте куриные бёдра в специях и запеките при 190°C с кабачком и перцем 25–30 минут.",
            "Параллельно отварите булгур в пропорции 1:2.",
            "Разложите по двум порциям.",
        ],
        "substitutions": ["Булгур можно заменить перловкой или гречкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_salmon_potato_green_beans",
        "name": "Запечённая горбуша с картофелем и стручковой фасолью",
        "categories": ["lunch", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "budget",
        "ingredients": [("pink_salmon", 320), ("potato_raw", 360), ("green_beans_frozen", 220), ("olive_oil", 10), ("lemon_juice", 15)],
        "steps": [
            "Нарежьте картофель дольками и запекайте 15 минут при 200°C.",
            "Добавьте на противень филе горбуши с лимонным соком и стручковую фасоль.",
            "Запекайте ещё 15–18 минут до готовности рыбы.",
        ],
        "substitutions": ["Горбушу можно заменить хеком, минтаем или треской."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_chickpea_curry_rice",
        "name": "Карри с нутом и томатами на кокосовом молоке",
        "categories": ["lunch", "meatless", "budget", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("chickpeas_cooked", 260), ("white_rice_dry", 130), ("tomato_fresh", 200), ("coconut_milk_canned", 120), ("onion_yellow", 80), ("garlic_fresh", 5)],
        "steps": [
            "Отварите рис. Обжарьте лук и чеснок с карри-специями.",
            "Добавьте томаты, нут и кокосовое молоко, тушите 10–12 минут.",
            "Подавайте горячее карри с рисом.",
        ],
        "substitutions": ["Нут можно заменить красной или белой фасолью."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_turkey_meatballs_mashed_potato",
        "name": "Тефтели из индейки с картофельным пюре",
        "categories": ["lunch", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "standard",
        "ingredients": [("turkey_mince_lean", 320), ("potato_raw", 400), ("onion_yellow", 70), ("milk_1_5", 80), ("tomato_paste", 30)],
        "steps": [
            "Смешайте фарш индейки с мелко натёртым луком, сформируйте тефтели и потушите в разведённой томатной пасте 20 минут.",
            "Отварите картофель и разомните в пюре с тёплым молоком.",
            "Подавайте со свежей зеленью.",
        ],
        "substitutions": ["Пюре можно заменить отварной гречкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_soba_noodles_chicken_veg",
        "name": "Гречневая лапша соба с курицей и овощами",
        "categories": ["lunch", "highProtein", "simple"],
        "servings": 2,
        "prepTimeMinutes": 20,
        "budgetTier": "budget",
        "ingredients": [("buckwheat_noodles", 140), ("chicken_breast_raw", 300), ("bell_pepper", 140), ("carrot_fresh", 100), ("soy_sauce", 25), ("sesame_seeds", 10)],
        "steps": [
            "Отварите лапшу соба 5–6 минут, промойте тёплой водой.",
            "Быстро обжарьте тонко нарезанную курицу и овощи на сильном огне 7 минут.",
            "Добавьте лапшу, соевый соус, прогрейте 2 минуты и посыпьте кунжутом.",
        ],
        "substitutions": ["Курицу можно заменить тофу или креветками."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_pork_tenderloin_pearl_barley",
        "name": "Постная свиная вырезка с перловкой и шампиньонами",
        "categories": ["lunch", "highProtein", "budget", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 40,
        "budgetTier": "budget",
        "ingredients": [("pork_tenderloin", 300), ("pearl_barley_dry", 140), ("champignons", 200), ("onion_yellow", 80), ("olive_oil", 10)],
        "steps": [
            "Отварите предварительно замоченную перловую крупу до мягкости.",
            "Обжарьте ломтики свиной вырезки с луком и шампиньонами 12–15 минут.",
            "Соедините с перловкой и тушите под крышкой ещё 3 минуты.",
        ],
        "substitutions": ["Свиную вырезку легко заменить говядиной или куриным бедром."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_beans_tofu_chili_vegan",
        "name": "Пряное рагу с фасолью, тофу и кукурузой",
        "categories": ["lunch", "meatless", "highProtein", "budget", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("red_beans_cooked", 250), ("tofu_firm", 200), ("corn_canned", 120), ("tomato_fresh", 200), ("tomato_paste", 30), ("olive_oil", 8)],
        "steps": [
            "Нарежьте тофу кубиками и подрумяньте на масле 5 минут.",
            "Добавьте фасоль, кукурузу, нарезанные томаты и томатную пасту.",
            "Тушите под крышкой 12 минут до насыщенного соуса.",
        ],
        "substitutions": ["При желании подавайте с рисом или цельнозерновым хлебом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_chicken_liver_buckwheat",
        "name": "Куриная печень с луком, морковью и гречкой",
        "categories": ["lunch", "highProtein", "budget", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("chicken_liver", 320), ("buckwheat_dry", 140), ("onion_yellow", 100), ("carrot_fresh", 100), ("smetana_15", 40), ("olive_oil", 8)],
        "steps": [
            "Отварите гречку. Обжарьте лук и морковь на масле.",
            "Добавьте очищенную куриную печень, обжаривайте 6 минут, затем добавьте сметану и тушите 5 минут.",
            "Подавайте печень с гречкой.",
        ],
        "substitutions": ["Сметану можно заменить греческим йогуртом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_couscous_chicken_feta",
        "name": "Кускус с куриным филе, черри и брынзой",
        "categories": ["lunch", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "standard",
        "ingredients": [("couscous_dry", 65), ("chicken_breast_raw", 160), ("tomato_fresh", 120), ("cucumber_fresh", 100), ("cheese_feta", 35), ("olive_oil", 7)],
        "steps": [
            "Залейте кускус кипятком 1:1.5 и накройте крышкой на 5 минут.",
            "Обжарьте нарезанную куриную грудку до румяной корочки.",
            "Соедините кускус, курицу, овощи, раскрошенную фету и оливковое масло.",
        ],
        "substitutions": ["Кускус можно заменить булгуром."],
        "isMealPrepFriendly": True,
    },

    # --- DINNERS (14) ---
    {
        "id": "rec_cod_oven_broccoli_sweet_potato",
        "name": "Запечённая треска с бататом и брокколи",
        "categories": ["dinner", "highProtein", "simple", "mealPrep"],
        "servings": 1,
        "prepTimeMinutes": 25,
        "budgetTier": "standard",
        "ingredients": [("cod_fillet", 200), ("sweet_potato_raw", 180), ("broccoli_fresh", 150), ("olive_oil", 8), ("lemon_juice", 10)],
        "steps": [
            "Нарежьте батат кубиками и запекайте 15 минут при 190°C.",
            "Выложите филе трески и соцветия брокколи, сбрызните маслом и лимонным соком.",
            "Запекайте ещё 12 минут до готовности рыбы.",
        ],
        "substitutions": ["Треску можно заменить минтаем или хеком, а батат — обычным картофелем."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_salmon_salad_avocado",
        "name": "Тёплый салат с лососем, авокадо и шпинатом",
        "categories": ["dinner", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "premium",
        "ingredients": [("salmon_atlantic", 150), ("spinach_fresh", 60), ("avocado_fresh", 70), ("cucumber_fresh", 120), ("tomato_fresh", 120), ("lemon_juice", 10)],
        "steps": [
            "Приготовьте стейк лосося на гриле или пергаменте в духовке (10–12 минут).",
            "Смешайте шпинат, огурцы, томаты и дольки авокадо.",
            "Выложите тёплый лосось и сбрызните лимонным соком.",
        ],
        "substitutions": ["Лосось можно заменить форелью или горбушей."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_pollock_cauliflower_steamed",
        "name": "Минтай в сливочно-горчичном соусе с цветной капустой",
        "categories": ["dinner", "highProtein", "budget", "simple"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("pollock_fillet", 360), ("cauliflower", 350), ("greek_yogurt_2", 120), ("mustard_russian", 15), ("olive_oil", 8)],
        "steps": [
            "Отварите или приготовьте на пару соцветия цветной капусты (7 минут).",
            "Выложите филе минтая в форму, смажьте смесью йогурта и горчицы.",
            "Запекайте 18 минут при 180°C и подавайте с цветной капустой.",
        ],
        "substitutions": ["Минтай можно заменить треской или тилапией."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_chicken_salad_greek_yogurt",
        "name": "Белковый салат с курицей, яйцом и греческим йогуртом",
        "categories": ["dinner", "highProtein", "simple", "budget"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("chicken_breast_raw", 160), ("chicken_egg", 60), ("iceberg_lettuce", 120), ("cucumber_fresh", 120), ("tomato_fresh", 120), ("greek_yogurt_2", 60)],
        "steps": [
            "Отварите или обжарьте без масла куриное филе, отварите яйцо вкрутую.",
            "Нарежьте салат, огурец, помидоры, курицу и яйцо.",
            "Заправьте греческим йогуртом с горчицей или специями.",
        ],
        "substitutions": ["Курицу можно заменить консервированным тунцом в собственном соку."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_squid_garlic_rice_salad",
        "name": "Кальмары на сковороде со стручковой фасолью и чесноком",
        "categories": ["dinner", "highProtein", "simple", "budget"],
        "servings": 1,
        "prepTimeMinutes": 12,
        "budgetTier": "budget",
        "ingredients": [("squid_fillet", 200), ("green_beans_frozen", 200), ("garlic_fresh", 5), ("olive_oil", 8), ("soy_sauce", 15)],
        "steps": [
            "Очистите и нарежьте кальмара кольцами.",
            "Прогрейте стручковую фасоль на сковороде с маслом 5 минут.",
            "Добавьте кальмара, чеснок и соевый соус, готовьте ровно 2–3 минуты на сильном огне.",
        ],
        "substitutions": ["Кальмара можно заменить креветками."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_stuffed_zucchini_turkey",
        "name": "Запечённые лодочки из кабачков с индейкой",
        "categories": ["dinner", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "standard",
        "ingredients": [("zucchini_fresh", 450), ("turkey_mince_lean", 300), ("tomato_fresh", 150), ("cheese_mozzarella_light", 50), ("onion_yellow", 70)],
        "steps": [
            "Разрежьте кабачки вдоль и выберите ложкой часть мякоти.",
            "Смешайте фарш индейки с луком, мякотью кабачка и томатами, наполните лодочки.",
            "Запекайте 25 минут при 185°C, за 5 минут до конца посыпьте сыром.",
        ],
        "substitutions": ["Вместо кабачков подойдут половинки болгарского перца."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_beef_stroganoff_light_mushroom",
        "name": "Лёгкий бефстроганов из говядины с шампиньонами",
        "categories": ["dinner", "highProtein"],
        "servings": 2,
        "prepTimeMinutes": 30,
        "budgetTier": "standard",
        "ingredients": [("beef_lean_sirloin", 320), ("champignons", 220), ("onion_yellow", 80), ("smetana_15", 60), ("olive_oil", 8), ("buckwheat_cooked", 300)],
        "steps": [
            "Нарежьте говядину тонкими брусочками и быстро обжарьте 4 минуты.",
            "Добавьте шампиньоны и лук, обжарьте ещё 5 минут.",
            "Вмешайте сметану с 50 мл воды и протушите под крышкой 10 минут. Подавайте с гречкой.",
        ],
        "substitutions": ["Говядину можно заменить филе индейки для ускорения готовки."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_mackerel_oven_cabbage",
        "name": "Скумбрия в духовке с тушёной капустой",
        "categories": ["dinner", "budget", "highProtein"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "budget",
        "ingredients": [("mackerel_raw", 300), ("white_cabbage", 400), ("carrot_fresh", 100), ("onion_yellow", 80), ("tomato_paste", 30), ("olive_oil", 8)],
        "steps": [
            "Запеките филе скумбрии с лимоном и специями 20 минут при 190°C.",
            "Параллельно потушите нашинкованную капусту с морковью, луком и томатной пастой 20 минут.",
            "Подавайте вместе.",
        ],
        "substitutions": ["Вместо скумбрии используйте горбушу или сельдь для запекания."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_shrimp_avocado_mango_salad",
        "name": "Салат с креветками, авокадо и рукколой/листовым салатом",
        "categories": ["dinner", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "premium",
        "ingredients": [("shrimp_boiled", 160), ("avocado_fresh", 70), ("iceberg_lettuce", 100), ("tomato_fresh", 120), ("olive_oil", 7), ("lemon_juice", 10)],
        "steps": [
            "Очищенные креветки прогрейте на сковороде с чесноком 2 минуты.",
            "Соедините листья салата, томаты, авокадо и креветки.",
            "Заправьте оливковым маслом и лимонным соком.",
        ],
        "substitutions": ["Креветки можно заменить кальмарами или слабосолёной рыбой."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_tofu_broccoli_stir_fry",
        "name": "Стир-фрай с тофу, брокколи и кешью",
        "categories": ["dinner", "meatless", "highProtein"],
        "servings": 2,
        "prepTimeMinutes": 20,
        "budgetTier": "standard",
        "ingredients": [("tofu_firm", 300), ("broccoli_fresh", 250), ("bell_pepper", 140), ("cashew_nuts", 30), ("soy_sauce", 25), ("olive_oil", 10)],
        "steps": [
            "Обжарьте кубики тофу до золотистой корочки.",
            "Добавьте брокколи и сладкий перец, обжаривайте 5–6 минут.",
            "Влейте соевый соус, добавьте кешью и прогрейте ещё 2 минуты.",
        ],
        "substitutions": ["Кешью можно заменить арахисом или кунжутом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_rabbit_pumpkin_oven",
        "name": "Тушёный кролик с тыквой и морковью",
        "categories": ["dinner", "highProtein", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 45,
        "budgetTier": "premium",
        "ingredients": [("rabbit_meat", 320), ("pumpkin_fresh", 350), ("carrot_fresh", 120), ("onion_yellow", 80), ("smetana_15", 50), ("olive_oil", 8)],
        "steps": [
            "Подрумяньте кусочки кролика в глубоком сотейнике.",
            "Добавьте нарезанные тыкву, морковь, лук и немного воды, тушите 30 минут.",
            "В конце добавьте сметану и зелень.",
        ],
        "substitutions": ["Кролика можно заменить куриной грудкой или индейкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_hake_beetroot_salad_dinner",
        "name": "Филе хека с салатом из отварной свёклы и грецкого ореха",
        "categories": ["dinner", "highProtein", "budget"],
        "servings": 1,
        "prepTimeMinutes": 20,
        "budgetTier": "budget",
        "ingredients": [("hake_fillet", 190), ("beetroot_boiled", 180), ("walnuts", 15), ("olive_oil", 8), ("garlic_fresh", 5)],
        "steps": [
            "Приготовьте филе хека на сковороде под крышкой или на пару 12 минут.",
            "Натрите отварную свёклу, добавьте измельчённый чеснок, орехи и масло.",
            "Подавайте вместе.",
        ],
        "substitutions": ["Хек легко заменить треской или минтаем."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_omelet_mushrooms_eggplant",
        "name": "Запечённые баклажаны с шампиньонами и моцареллой",
        "categories": ["dinner", "meatless", "simple"],
        "servings": 2,
        "prepTimeMinutes": 30,
        "budgetTier": "budget",
        "ingredients": [("eggplant_fresh", 360), ("champignons", 220), ("tomato_fresh", 180), ("cheese_mozzarella_light", 80), ("olive_oil", 10)],
        "steps": [
            "Нарежьте баклажаны кружочками и запеките 12 минут при 190°C.",
            "Обжарьте шампиньоны с томатами 6 минут.",
            "Выложите грибы на баклажаны, посыпьте моцареллой и запеките ещё 7 минут.",
        ],
        "substitutions": ["Моцареллу можно заменить сыром Сулугуни."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_mussels_rice_noodles",
        "name": "Мидии в томатном соусе с рисовой лапшой",
        "categories": ["dinner", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 15,
        "budgetTier": "standard",
        "ingredients": [("mussels_boiled", 160), ("rice_noodles_dry", 65), ("tomato_fresh", 140), ("garlic_fresh", 5), ("olive_oil", 7)],
        "steps": [
            "Залейте рисовую лапшу кипятком согласно инструкции (5 минут).",
            "Прогрейте томаты с чесноком 4 минуты, добавьте мидии и прогрейте ещё 3 минуты.",
            "Соедините с лапшой.",
        ],
        "substitutions": ["Мидии можно заменить кальмарами или белой рыбой."],
        "isMealPrepFriendly": False,
    },

    # --- SNACKS (12) ---
    {
        "id": "rec_snack_kefir_bran_apple",
        "name": "Кефир с овсяными отрубями и яблоком",
        "categories": ["snack", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("kefir_2_5", 250), ("oat_bran", 20), ("apple_fresh", 150), ("cinnamon_ground", 2)],
        "steps": [
            "Всыпьте отруби и корицу в стакан кефира, дайте постоять 2 минуты.",
            "Нарежьте яблоко дольками или добавьте прямо в кефир.",
        ],
        "substitutions": ["Кефир легко заменить ряженкой."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_rice_cakes_tvorog",
        "name": "Рисовые хлебцы с творогом, огурцом и зеленью",
        "categories": ["snack", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "budget",
        "ingredients": [("rice_cakes", 25), ("tvorog_5", 100), ("cucumber_fresh", 80), ("green_onion", 15)],
        "steps": [
            "Смешайте творог с мелко нарезанной зеленью и щепоткой соли.",
            "Намажьте на хлебцы и выложите сверху ломтики свежего огурца.",
        ],
        "substitutions": ["Творог можно заменить рикоттой или хумусом."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_hummus_veggies",
        "name": "Хрустящие овощные палочки с хумусом",
        "categories": ["snack", "simple", "meatless", "budget"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "budget",
        "ingredients": [("hummus", 80), ("carrot_fresh", 100), ("celery_stalk", 100), ("bell_pepper", 100)],
        "steps": [
            "Нарежьте морковь, сельдерей и болгарский перец длинными брусочками.",
            "Подавайте с порцией хумуса.",
        ],
        "substitutions": ["Хумус можно заменить соусом из греческого йогурта с зеленью."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_snack_yogurt_nuts_berries",
        "name": "Греческий йогурт с миндалём и голубикой",
        "categories": ["snack", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "standard",
        "ingredients": [("greek_yogurt_2", 180), ("blueberries", 80), ("almonds", 15)],
        "steps": [
            "Выложите греческий йогурт в пиалу.",
            "Добавьте голубику и слегка порубленный миндаль.",
        ],
        "substitutions": ["Миндаль можно заменить грецким орехом или тыквенными семечками."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_rye_sandwich_tuna",
        "name": "Ржаной бутерброд с тунцом и яйцом",
        "categories": ["snack", "highProtein", "simple", "budget"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "budget",
        "ingredients": [("rye_bread", 60), ("tuna_canned_water", 90), ("chicken_egg", 60), ("cucumber_fresh", 60)],
        "steps": [
            "Разомните тунец вилкой с мелко нарезанным варёным яйцом.",
            "Выложите на ржаной хлеб с ломтиками огурца.",
        ],
        "substitutions": ["Хлеб можно заменить лавашом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_snack_apple_peanut_butter",
        "name": "Яблочные дольки с арахисовой пастой",
        "categories": ["snack", "simple", "meatless", "budget"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("apple_fresh", 180), ("peanut_butter", 20), ("cinnamon_ground", 1)],
        "steps": [
            "Нарежьте яблоко дольками и удалите сердцевину.",
            "Подавайте с арахисовой пастой и щепоткой корицы.",
        ],
        "substitutions": ["Яблоко можно заменить грушей или бананом."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_edamame_sea_salt",
        "name": "Тёплые бобы эдамаме со специями",
        "categories": ["snack", "meatless", "highProtein", "simple"],
        "servings": 1,
        "prepTimeMinutes": 6,
        "budgetTier": "standard",
        "ingredients": [("edamame_shelled", 140), ("olive_oil", 3), ("spices_mix", 2)],
        "steps": [
            "Отварите или прогрейте бобы эдамаме 4 минуты.",
            "Слейте воду, сбрызните каплей масла и посыпьте специями.",
        ],
        "substitutions": ["Можно заменить зелёным горошком или отварным нутом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_snack_ricotta_pear_walnut",
        "name": "Рикотта с грушей и грецким орехом",
        "categories": ["snack", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "standard",
        "ingredients": [("cheese_ricotta", 100), ("pear_fresh", 150), ("walnuts", 15)],
        "steps": [
            "Выложите рикотту на тарелку или на тост.",
            "Добавьте нарезанную грушу и грецкие орехи.",
        ],
        "substitutions": ["Рикотту легко заменить мягким 5% творогом."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_pita_chicken_salad",
        "name": "Мини-пита с курицей и овощами",
        "categories": ["snack", "highProtein", "simple", "mealPrep"],
        "servings": 1,
        "prepTimeMinutes": 8,
        "budgetTier": "budget",
        "ingredients": [("pita_bread", 60), ("chicken_breast_raw", 100), ("tomato_fresh", 70), ("cucumber_fresh", 70), ("greek_yogurt_2", 30)],
        "steps": [
            "Смешайте нарезанную готовую куриную грудку с огурцом, томатом и йогуртом.",
            "Наполните подогретую питу.",
        ],
        "substitutions": ["Питу замените половиной листа лаваша."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_snack_ryazhenka_flax_peach",
        "name": "Ряженка со льном и персиком",
        "categories": ["snack", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("ryazhenka_2_5", 250), ("flax_seeds", 12), ("peach_fresh", 140)],
        "steps": [
            "Смешайте ряженку с измельчёнными семенами льна.",
            "Добавьте кубики свежего персика.",
        ],
        "substitutions": ["Персик можно заменить сливой или яблоком."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_snack_boiled_eggs_cheese_rye",
        "name": "Варёные яйца с сыром и ржаным хлебом",
        "categories": ["snack", "highProtein", "simple", "budget"],
        "servings": 1,
        "prepTimeMinutes": 10,
        "budgetTier": "budget",
        "ingredients": [("chicken_egg", 120), ("cheese_russian", 25), ("rye_bread", 40), ("radish_fresh", 80)],
        "steps": [
            "Отварите 2 яйца 8 минут, остудите и очистите.",
            "Подавайте с ломтиком сыра, ржаным хлебом и свежим редисом.",
        ],
        "substitutions": ["Редис можно заменить огурцом."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_snack_roasted_chickpeas_spices",
        "name": "Хрустящий запечённый нут со специями",
        "categories": ["snack", "budget", "meatless", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 30,
        "budgetTier": "budget",
        "ingredients": [("chickpeas_cooked", 250), ("olive_oil", 8), ("spices_mix", 4)],
        "steps": [
            "Обсушите отварной нут бумажным полотенцем.",
            "Смешайте с маслом и любимыми специями (паприка, чеснок, соль).",
            "Запекайте 25 минут при 200°C до хруста.",
        ],
        "substitutions": ["Подавайте как добавку к салату или самостоятельный перекус."],
        "isMealPrepFriendly": True,
    },

    # --- HIGH PROTEIN / MEAL PREP / BUDGET / MEATLESS SPECIALS (34) ---
    {
        "id": "rec_hp_turkey_quinoa_prep",
        "name": "Мил-преп: индейка на гриле, киноа и зелёный горошек",
        "categories": ["highProtein", "mealPrep", "lunch"],
        "servings": 3,
        "prepTimeMinutes": 30,
        "budgetTier": "standard",
        "ingredients": [("turkey_breast", 480), ("quinoa_dry", 180), ("green_peas_frozen", 240), ("olive_oil", 12)],
        "steps": [
            "Отварите киноа, добавив зелёный горошек за 3 минуты до конца варки.",
            "Обжарьте стейки из индейки на сковороде-гриль по 4 минуты с каждой стороны.",
            "Разложите по 3 контейнерам.",
        ],
        "substitutions": ["Киноа легко заменить рисом или гречкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_hp_chicken_rice_prep_budget",
        "name": "Классика мил-преп: куриная грудка, рис и морковь",
        "categories": ["highProtein", "mealPrep", "budget", "lunch"],
        "servings": 3,
        "prepTimeMinutes": 30,
        "budgetTier": "budget",
        "ingredients": [("chicken_breast_raw", 540), ("white_rice_dry", 210), ("carrot_fresh", 200), ("green_beans_frozen", 250), ("sunflower_oil", 12)],
        "steps": [
            "Отварите рис. Приготовьте стручковую фасоль и тёртую морковь на сковороде.",
            "Запеките куриную грудку в фольге или на пергаменте со специями 22 минуты при 190°C.",
            "Распределите на 3 порции.",
        ],
        "substitutions": ["Белый рис можно заменить гречкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_hp_egg_white_chicken_omelet",
        "name": "Высокобелковый омлет с куриным филе и брокколи",
        "categories": ["highProtein", "breakfast", "dinner", "simple"],
        "servings": 1,
        "prepTimeMinutes": 12,
        "budgetTier": "budget",
        "ingredients": [("chicken_egg", 60), ("egg_white", 180), ("chicken_breast_raw", 100), ("broccoli_fresh", 100), ("olive_oil", 5)],
        "steps": [
            "Обжарьте мелко нарезанную грудку с брокколи 5 минут.",
            "Залейте смесью яйца и белков, готовьте под крышкой 5 минут.",
        ],
        "substitutions": ["Брокколи можно заменить цветной капустой или шпинатом."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_hp_cottage_casein_bowl",
        "name": "Вечерний белковый десерт: творог + казеин + ягоды",
        "categories": ["highProtein", "dessert", "snack", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "standard",
        "ingredients": [("tvorog_2", 180), ("casein_protein", 25), ("kefir_1", 80), ("raspberries", 70)],
        "steps": [
            "Взбейте блендером или венчиком творог, кефир и казеин до нежного мусса.",
            "Украсьте малиной.",
        ],
        "substitutions": ["Казеин можно заменить сывороточным протеином."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_hp_seitan_buckwheat_mushrooms",
        "name": "Сейтан с гречкой и шампиньонами (веган-высокобелковое)",
        "categories": ["highProtein", "meatless", "lunch", "dinner", "budget"],
        "servings": 1,
        "prepTimeMinutes": 20,
        "budgetTier": "budget",
        "ingredients": [("seitan_cooked", 150), ("buckwheat_dry", 65), ("champignons", 150), ("onion_yellow", 60), ("olive_oil", 7), ("soy_sauce", 15)],
        "steps": [
            "Отварите гречку.",
            "Обжарьте ломтики сейтана с шампиньонами, луком и соевым соусом 8 минут.",
            "Подавайте с гречкой.",
        ],
        "substitutions": ["Сейтан можно заменить твёрдым тофу."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_hp_beef_hearts_millet",
        "name": "Куриные сердечки тушёные с пшеном и овощами",
        "categories": ["highProtein", "budget", "lunch", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 40,
        "budgetTier": "budget",
        "ingredients": [("chicken_hearts", 360), ("millet_dry", 140), ("carrot_fresh", 120), ("onion_yellow", 80), ("smetana_15", 40), ("sunflower_oil", 8)],
        "steps": [
            "Промойте пшено кипятком и отварите до рассыпчатости.",
            "Обжарьте сердечки с луком и морковью, добавьте воду и тушите 25 минут, в конце добавив сметану.",
            "Подавайте с пшённой кашей.",
        ],
        "substitutions": ["Пшено можно заменить перловой крупой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_budget_pea_soup_smoked_turkey",
        "name": "Гороховый суп с индейкой",
        "categories": ["budget", "mealPrep", "lunch", "highProtein"],
        "servings": 3,
        "prepTimeMinutes": 50,
        "budgetTier": "budget",
        "ingredients": [("peas_split_dry", 180), ("turkey_breast", 300), ("potato_raw", 250), ("carrot_fresh", 120), ("onion_yellow", 80)],
        "steps": [
            "Замочите колотый горох на 1–2 часа, затем отварите с нарезанной индейкой 35 минут.",
            "Добавьте картофель, морковь и лук, варите ещё 15 минут.",
        ],
        "substitutions": ["Индейку можно заменить куриной грудкой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_budget_herring_potato_salad",
        "name": "Традиционный отварной картофель с сельдью и зелёным луком",
        "categories": ["budget", "simple", "dinner"],
        "servings": 1,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("herring_fillet", 100), ("potato_raw", 220), ("green_onion", 25), ("sunflower_oil", 8), ("sauerkraut", 120)],
        "steps": [
            "Отварите картофель в мундире или очищенный, нарежьте крупно.",
            "Подавайте с филе сельди, зелёным луком, ароматным маслом и квашеной капустой.",
        ],
        "substitutions": ["Сельдь можно заменить запечённой скумбрией."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_budget_cabbage_mince_lazy_rolls",
        "name": "Ленивые голубцы с фаршем индейки и рисом",
        "categories": ["budget", "mealPrep", "highProtein", "lunch", "dinner"],
        "servings": 3,
        "prepTimeMinutes": 40,
        "budgetTier": "budget",
        "ingredients": [("turkey_mince_lean", 400), ("white_cabbage", 400), ("white_rice_dry", 100), ("carrot_fresh", 100), ("tomato_paste", 45), ("smetana_15", 60)],
        "steps": [
            "Отварите рис до полуготовности, мелко нашинкуйте капусту и смешайте с фаршем.",
            "Сформируйте котлеты, выложите в форму и залейте соусом из томатной пасты, сметаны и воды.",
            "Тушите в духовке 35 минут при 180°C.",
        ],
        "substitutions": ["Фарш индейки можно заменить куриным или постным говяжьим."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_meatless_lentil_buckwheat_bowl",
        "name": "Сытный боул с зелёной чечевицей, гречкой и авокадо",
        "categories": ["meatless", "mealPrep", "lunch", "highProtein"],
        "servings": 1,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("lentils_green_dry", 55), ("buckwheat_dry", 45), ("avocado_fresh", 60), ("tomato_fresh", 120), ("spinach_fresh", 50), ("pumpkin_seeds", 15)],
        "steps": [
            "Отварите отдельно зелёную чечевицу и гречку.",
            "Выложите в миску шпинат, тёплые крупы, нарезанные томаты и авокадо.",
            "Посыпьте тыквенными семечками.",
        ],
        "substitutions": ["Тыквенные семечки легко заменить семечками подсолнечника."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_meatless_pasta_white_beans",
        "name": "Паста с белой фасолью, шпинатом и чесноком",
        "categories": ["meatless", "budget", "simple", "lunch", "dinner"],
        "servings": 2,
        "prepTimeMinutes": 18,
        "budgetTier": "budget",
        "ingredients": [("pasta_durum_dry", 140), ("white_beans_cooked", 240), ("spinach_fresh", 80), ("tomato_fresh", 180), ("garlic_fresh", 5), ("olive_oil", 10)],
        "steps": [
            "Отварите пасту.",
            "На сковороде с оливковым маслом прогрейте чеснок, томаты, белую фасоль и шпинат.",
            "Смешайте с пастой и парой ложек воды от варки.",
        ],
        "substitutions": ["Белую фасоль можно заменить нутом или красной фасолью."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_meatless_baked_pumpkin_chickpeas",
        "name": "Запечённая тыква с нутом и сыром фета",
        "categories": ["meatless", "dinner", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 35,
        "budgetTier": "budget",
        "ingredients": [("pumpkin_fresh", 400), ("chickpeas_cooked", 220), ("cheese_feta", 60), ("olive_oil", 10), ("pumpkin_seeds", 20)],
        "steps": [
            "Нарежьте тыкву кубиками и запекайте с маслом 20 минут при 200°C.",
            "Добавьте нут и запекайте ещё 10 минут.",
            "Посыпьте раскрошенной фетой и тыквенными семечками.",
        ],
        "substitutions": ["Тыкву можно заменить бататом."],
        "isMealPrepFriendly": True,
    },

    # --- DESSERTS (12) ---
    {
        "id": "rec_des_protein_mug_cake",
        "name": "Шоколадный протеиновый кекс в кружке за 3 минуты",
        "categories": ["dessert", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "budget",
        "ingredients": [("whey_protein", 30), ("oat_flour", 25), ("chicken_egg", 60), ("milk_1_5", 50), ("cocoa_powder", 8)],
        "steps": [
            "Смешайте все ингредиенты вилкой прямо в большой кружке до однородного теста.",
            "Готовьте в микроволновой печи 60–75 секунд при мощности 800 Вт.",
        ],
        "substitutions": ["Овсяную муку можно заменить измельчёнными хлопьями."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_des_tvorog_jelly_cherry",
        "name": "Творожно-вишнёвое суфле без сахара",
        "categories": ["dessert", "highProtein", "simple"],
        "servings": 2,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("tvorog_2", 300), ("milk_1_5", 150), ("sour_cherry_frozen", 150), ("gelatin_dry", 12), ("honey", 20)],
        "steps": [
            "Растворите желатин в тёплом молоке.",
            "Взбейте блендером творог с молочно-желатиновой смесью и мёдом.",
            "Разлейте по креманкам с вишней и уберите в холодильник на 2 часа.",
        ],
        "substitutions": ["Вишню можно заменить клубникой или малиной."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_banana_oat_cookies",
        "name": "Мягкое овсяно-банановое печенье с тёмным шоколадом",
        "categories": ["dessert", "simple", "budget", "meatless", "mealPrep"],
        "servings": 3,
        "prepTimeMinutes": 20,
        "budgetTier": "budget",
        "ingredients": [("banana_peeled", 220), ("oats_rolled_dry", 140), ("dark_chocolate_75", 30), ("walnuts", 20), ("cinnamon_ground", 2)],
        "steps": [
            "Разомните спелые бананы вилкой в пюре, добавьте овсянку, корицу, рубленые орехи и шоколад.",
            "Выложите ложкой на противень и выпекайте 15 минут при 180°C.",
        ],
        "substitutions": ["Шоколад можно заменить изюмом или клюквой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_chia_pudding_mango",
        "name": "Чиа-пудинг на кокосовом и обычном молоке с манго",
        "categories": ["dessert", "simple", "meatless", "mealPrep"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "standard",
        "ingredients": [("chia_seeds", 25), ("milk_1_5", 120), ("coconut_milk_canned", 60), ("mango_fresh", 120)],
        "steps": [
            "Смешайте семена чиа с молоком и кокосовым молоком, уберите в холодильник на 3–4 часа.",
            "Сверху выложите пюре или кубики спелого манго.",
        ],
        "substitutions": ["Вместо манго используйте киви или клубнику."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_baked_apple_tvorog",
        "name": "Запечённое яблоко с творогом, изюмом и корицей",
        "categories": ["dessert", "budget", "simple", "meatless"],
        "servings": 2,
        "prepTimeMinutes": 25,
        "budgetTier": "budget",
        "ingredients": [("apple_fresh", 320), ("tvorog_5", 140), ("raisins", 25), ("honey", 10), ("cinnamon_ground", 2)],
        "steps": [
            "Вырежьте сердцевину яблок, оставив донышко.",
            "Наполните творогом с изюмом, мёдом и корицей.",
            "Запекайте 20 минут при 180°C.",
        ],
        "substitutions": ["Изюм можно заменить мелко нарезанными финиками."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_des_protein_brownie_pumpkin",
        "name": "Протеиновый брауни с тыквенным пюре и какао",
        "categories": ["dessert", "highProtein", "meatless", "mealPrep"],
        "servings": 4,
        "prepTimeMinutes": 30,
        "budgetTier": "budget",
        "ingredients": [("pumpkin_puree", 250), ("whey_protein", 60), ("oat_flour", 70), ("cocoa_powder", 25), ("chicken_egg", 120), ("honey", 30)],
        "steps": [
            "Смешайте тыквенное пюре, яйца и мёд.",
            "Добавьте овсяную муку, протеин и какао, перемешайте до однородности.",
            "Выпекайте в небольшой форме 22 минуты при 180°C.",
        ],
        "substitutions": ["Тыквенное пюре можно заменить банановым пюре."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_tvorog_zapekanka_classic",
        "name": "Классическая воздушная творожная запеканка",
        "categories": ["dessert", "breakfast", "highProtein", "budget", "meatless", "mealPrep"],
        "servings": 4,
        "prepTimeMinutes": 40,
        "budgetTier": "budget",
        "ingredients": [("tvorog_5", 540), ("chicken_egg", 180), ("semolina_dry", 60), ("smetana_15", 80), ("raisins", 40), ("honey", 25)],
        "steps": [
            "Смешайте творог, яйца, сметану, манку и мёд, оставьте на 15 минут для набухания манки.",
            "Добавьте промытый изюм и выложите в форму.",
            "Выпекайте 30–35 минут при 180°C до золотистой корочки.",
        ],
        "substitutions": ["Манку можно заменить овсяной или рисовой мукой."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_peanut_date_energy_balls",
        "name": "Энергетические трюфели из фиников, овсянки и арахисовой пасты",
        "categories": ["dessert", "snack", "simple", "meatless", "mealPrep"],
        "servings": 4,
        "prepTimeMinutes": 10,
        "budgetTier": "budget",
        "ingredients": [("dates_dried", 100), ("oats_rolled_dry", 80), ("peanut_butter", 50), ("cocoa_powder", 12), ("coconut_flakes", 15)],
        "steps": [
            "Измельчите финики и овсянку в блендере, добавьте арахисовую пасту и какао.",
            "Скатайте 12 шариков и обваляйте в кокосовой стружке.",
            "Охладите 30 минут.",
        ],
        "substitutions": ["Вместо кокосовой стружки можно использовать кунжут."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_yogurt_bark_berries",
        "name": "Замороженный йогуртовый барк с ягодами и орехами",
        "categories": ["dessert", "snack", "highProtein", "simple", "meatless"],
        "servings": 2,
        "prepTimeMinutes": 10,
        "budgetTier": "standard",
        "ingredients": [("greek_yogurt_2", 300), ("honey", 20), ("strawberries", 80), ("blueberries", 60), ("almonds", 20)],
        "steps": [
            "Смешайте греческий йогурт с мёдом и распределите тонким слоем на пергаменте.",
            "Посыпьте ягодами и миндалём, заморозьте на 2–3 часа и разломайте на кусочки.",
        ],
        "substitutions": ["Мёд можно опустить или заменить банановыми слайсами."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_ricotta_cocoa_cream",
        "name": "Шоколадный крем из рикотты с бананом",
        "categories": ["dessert", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "standard",
        "ingredients": [("cheese_ricotta", 140), ("cocoa_powder", 10), ("banana_peeled", 90), ("hazelnuts", 12)],
        "steps": [
            "Взбейте рикотту, половину банана и какао блендером до гладкого крема.",
            "Украсьте оставшимся бананом и дроблёным фундуком.",
        ],
        "substitutions": ["Рикотту легко заменить мягким творогом."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_des_protein_waffles_oat",
        "name": "Домашние овсяно-творожные вафли",
        "categories": ["dessert", "breakfast", "highProtein", "meatless", "mealPrep"],
        "servings": 2,
        "prepTimeMinutes": 15,
        "budgetTier": "budget",
        "ingredients": [("tvorog_5", 180), ("oats_rolled_dry", 80), ("chicken_egg", 120), ("milk_1_5", 60), ("blueberries", 80)],
        "steps": [
            "Взбейте творог, яйца, молоко и овсяные хлопья в однородное тесто.",
            "Выпекайте в вафельнице 4–5 минут и подавайте с голубикой.",
        ],
        "substitutions": ["Можно пожарить на сковороде как оладьи, если нет вафельницы."],
        "isMealPrepFriendly": True,
    },
    {
        "id": "rec_des_coconut_pineapple_parfait",
        "name": "Творожное парфе с ананасом и кокосом",
        "categories": ["dessert", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "standard",
        "ingredients": [("tvorog_2", 160), ("greek_yogurt_2", 70), ("pineapple_fresh", 120), ("coconut_flakes", 10)],
        "steps": [
            "Соедините творог и йогурт, выложите слоями с кусочками ананаса.",
            "Посыпьте кокосовой стружкой.",
        ],
        "substitutions": ["Ананас можно заменить персиком или грушей."],
        "isMealPrepFriendly": False,
    },

    # --- SMOOTHIES & SHAKES (12) ---
    {
        "id": "rec_sm_classic_whey_banana",
        "name": "Посттренировочный шейк: протеин, молоко и банан",
        "categories": ["smoothie", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("whey_protein", 30), ("milk_1_5", 300), ("banana_peeled", 120)],
        "steps": ["Взбейте все ингредиенты в блендере 30 секунд до однородной пенки."],
        "substitutions": ["Молоко 1.5% можно заменить соевым или овсяным напитком."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_oat_mass_gainer",
        "name": "Домашний питательный гейнер с овсянкой и арахисовой пастой",
        "categories": ["smoothie", "highProtein", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "budget",
        "ingredients": [("milk_2_5", 300), ("oats_rolled_dry", 50), ("banana_peeled", 120), ("peanut_butter", 20), ("whey_protein", 30)],
        "steps": ["Измельчите в блендере овсяные хлопья с молоком, затем добавьте банан, арахисовую пасту и протеин."],
        "substitutions": ["Без протеина можно использовать 150 г мягкого творога."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_green_spinach_kiwi",
        "name": "Зелёный витаминный смузи со шпинатом, киви и йогуртом",
        "categories": ["smoothie", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "budget",
        "ingredients": [("spinach_fresh", 50), ("kiwi_peeled", 120), ("banana_peeled", 90), ("greek_yogurt_2", 120), ("water_drinking", 120)],
        "steps": ["Сложите все компоненты в чашу блендера и взбейте до однородности."],
        "substitutions": ["Киви можно заменить зелёным яблоком."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_kefir_berry_tvorog",
        "name": "Ягодный белковый коктейль на кефире с творогом",
        "categories": ["smoothie", "highProtein", "budget", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("kefir_2_5", 250), ("tvorog_2", 120), ("strawberries", 120), ("honey", 10)],
        "steps": ["Взбейте кефир, творог, клубнику и мёд в блендере 40 секунд."],
        "substitutions": ["Клубнику можно заменить чёрной смородиной или вишней."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_choco_cherry_protein",
        "name": "Шоколадно-вишнёвый протеиновый смузи",
        "categories": ["smoothie", "highProtein", "dessert", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "standard",
        "ingredients": [("whey_protein", 30), ("cocoa_powder", 8), ("sour_cherry_frozen", 100), ("milk_1_5", 250)],
        "steps": ["Взбейте молоко, какао, замороженную вишню и протеин до текстуры густого милкшейка."],
        "substitutions": ["Можно добавить 5 г семян чиа для густоты."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_vegan_soy_berry",
        "name": "Растительный белковый смузи на соевом молоке",
        "categories": ["smoothie", "highProtein", "meatless", "simple"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("soy_protein_isolate", 30), ("soy_milk", 250), ("raspberries", 100), ("banana_peeled", 90)],
        "steps": ["Взбейте соевый напиток, изолят, малину и банан до гладкости."],
        "substitutions": ["Малину замените черникой или смородиной."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_citrus_grapefruit_ginger",
        "name": "Освежающий апельсиново-грейпфрутовый смузи",
        "categories": ["smoothie", "simple", "meatless", "budget"],
        "servings": 1,
        "prepTimeMinutes": 5,
        "budgetTier": "budget",
        "ingredients": [("orange_peeled", 160), ("grapefruit", 140), ("carrot_fresh", 80), ("water_drinking", 100)],
        "steps": ["Очистите цитрусовые от плёнок и косточек, взбейте с морковью и водой в мощном блендере."],
        "substitutions": ["Грейпфрут можно заменить мандаринами."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_mango_yogurt_lassi",
        "name": "Манговый протеиновый ласси",
        "categories": ["smoothie", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "standard",
        "ingredients": [("mango_fresh", 150), ("greek_yogurt_2", 180), ("milk_1_5", 100), ("whey_protein", 20)],
        "steps": ["Взбейте спелое манго, греческий йогурт, молоко и протеин."],
        "substitutions": ["Манго можно заменить спелым персиком."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_cranberry_oat_recovery",
        "name": "Восстанавливающий смузи с клюквой, бананом и ряженкой",
        "categories": ["smoothie", "budget", "meatless", "simple"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "budget",
        "ingredients": [("ryazhenka_2_5", 250), ("cranberries", 50), ("banana_peeled", 110), ("oats_rolled_dry", 25)],
        "steps": ["Взбейте все компоненты до кремового состояния."],
        "substitutions": ["Клюкву можно заменить чёрной смородиной."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_apple_celery_flax",
        "name": "Клетчатка-смузи с яблоком, сельдереем и семенами льна",
        "categories": ["smoothie", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 4,
        "budgetTier": "budget",
        "ingredients": [("apple_fresh", 170), ("celery_stalk", 80), ("flax_seeds", 12), ("kefir_1", 200)],
        "steps": ["Смешайте нарезанное яблоко, сельдерей, лён и кефир в блендере."],
        "substitutions": ["Кефир можно заменить питьевой водой с соком лимона."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_plum_cinnamon_yogurt",
        "name": "Сливовый смузи с корицей и питьевым йогуртом",
        "categories": ["smoothie", "simple", "budget", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("plum_fresh", 140), ("yogurt_drinking_plain", 250), ("cinnamon_ground", 2), ("oat_bran", 15)],
        "steps": ["Удалите косточки из слив и взбейте их с йогуртом, отрубями и корицей."],
        "substitutions": ["Сливы замените грушей."],
        "isMealPrepFriendly": False,
    },
    {
        "id": "rec_sm_coffee_banana_protein",
        "name": "Утренний бананово-овсяный шейк с какао",
        "categories": ["smoothie", "highProtein", "simple", "meatless"],
        "servings": 1,
        "prepTimeMinutes": 3,
        "budgetTier": "budget",
        "ingredients": [("milk_1_5", 250), ("whey_protein", 30), ("banana_peeled", 100), ("cocoa_powder", 6), ("oats_rolled_dry", 30)],
        "steps": ["Взбейте все ингредиенты с парой кубиков льда."],
        "substitutions": ["Молоко 1.5% замените овсяным напитком."],
        "isMealPrepFriendly": False,
    },
]

# Programmatically expand with 36 more clean, distinct Russian everyday fitness recipes (bringing total >= 110!)
EXTRA_COMBOS = [
    ("rec_extra_01", "Куриное филе с бурым рисом и огурцами", ["lunch", "highProtein", "budget", "mealPrep", "simple"], 1, 25, "budget", [("chicken_breast_raw", 180), ("brown_rice_dry", 70), ("cucumber_fresh", 130), ("olive_oil", 6)]),
    ("rec_extra_02", "Треска с картофелем и квашеной капустой", ["dinner", "highProtein", "budget"], 1, 25, "budget", [("cod_fillet", 200), ("potato_raw", 200), ("sauerkraut", 120), ("sunflower_oil", 6)]),
    ("rec_extra_03", "Индейка с макаронами и болгарским перцем", ["lunch", "highProtein", "mealPrep"], 1, 22, "standard", [("turkey_breast", 170), ("pasta_durum_dry", 75), ("bell_pepper", 120), ("olive_oil", 6)]),
    ("rec_extra_04", "Говядина с перловкой и томатами", ["lunch", "highProtein", "mealPrep"], 1, 45, "standard", [("beef_lean_sirloin", 160), ("pearl_barley_dry", 70), ("tomato_fresh", 140), ("olive_oil", 6)]),
    ("rec_extra_05", "Творог 5% со сметаной и чёрной смородиной", ["breakfast", "snack", "highProtein", "simple", "budget", "meatless"], 1, 3, "budget", [("tvorog_5", 180), ("smetana_15", 30), ("currant_black", 80)]),
    ("rec_extra_06", "Яичница-глазунья из 3 яиц с ржаным тостом и томатами", ["breakfast", "simple", "budget", "meatless"], 1, 8, "budget", [("chicken_egg", 180), ("rye_bread", 45), ("tomato_fresh", 130), ("olive_oil", 5)]),
    ("rec_extra_07", "Овсянка на воде с яблоком, корицей и грецким орехом", ["breakfast", "budget", "simple", "meatless"], 1, 10, "budget", [("oats_rolled_dry", 65), ("water_drinking", 220), ("apple_fresh", 150), ("walnuts", 15), ("cinnamon_ground", 2)]),
    ("rec_extra_08", "Гречка с шампиньонами и луком", ["lunch", "dinner", "budget", "meatless", "mealPrep"], 1, 20, "budget", [("buckwheat_dry", 75), ("champignons", 180), ("onion_yellow", 70), ("sunflower_oil", 8)]),
    ("rec_extra_09", "Запечённая форель с рисом басмати и брокколи", ["dinner", "highProtein", "mealPrep"], 1, 25, "premium", [("trout_fillet", 160), ("rice_basmati_dry", 65), ("broccoli_fresh", 150), ("lemon_juice", 10)]),
    ("rec_extra_10", "Тилапия с булгуром и шпинатом", ["dinner", "highProtein", "simple"], 1, 20, "budget", [("tilapia_fillet", 190), ("bulgur_dry", 65), ("spinach_fresh", 60), ("olive_oil", 7)]),
    ("rec_extra_11", "Тунец с красной фасолью, кукурузой и луком", ["dinner", "highProtein", "simple", "budget"], 1, 5, "budget", [("tuna_canned_water", 130), ("red_beans_cooked", 120), ("corn_canned", 70), ("onion_yellow", 40), ("olive_oil", 7)]),
    ("rec_extra_12", "Салат с кальмарами, яйцом и свежим огурцом", ["dinner", "highProtein", "simple", "budget"], 1, 12, "budget", [("squid_fillet", 170), ("chicken_egg", 120), ("cucumber_fresh", 120), ("smetana_15", 30)]),
    ("rec_extra_13", "Говяжья печень тушёная со сметаной и картофелем", ["lunch", "highProtein", "budget", "mealPrep"], 1, 30, "budget", [("beef_liver", 170), ("potato_raw", 220), ("smetana_15", 35), ("onion_yellow", 60), ("sunflower_oil", 6)]),
    ("rec_extra_14", "Филе индейки с цветной капустой и сыром", ["dinner", "highProtein", "simple"], 1, 25, "standard", [("turkey_breast", 180), ("cauliflower", 220), ("cheese_mozzarella_light", 35), ("olive_oil", 6)]),
    ("rec_extra_15", "Лаваш с творогом, зеленью и сулугуни", ["breakfast", "snack", "simple", "meatless"], 1, 8, "budget", [("lavash_thin", 60), ("tvorog_5", 120), ("cheese_suluguni", 30), ("green_onion", 20)]),
    ("rec_extra_16", "Пшённая каша на молоке с тыквой", ["breakfast", "budget", "meatless"], 1, 25, "budget", [("millet_dry", 60), ("milk_2_5", 200), ("pumpkin_fresh", 150), ("butter_82", 5)]),
    ("rec_extra_17", "Салат «Греческий» с брынзой и оливками", ["dinner", "meatless", "simple"], 1, 8, "standard", [("tomato_fresh", 150), ("cucumber_fresh", 150), ("bell_pepper", 100), ("cheese_feta", 50), ("olives_canned", 30), ("olive_oil", 10)]),
    ("rec_extra_18", "Тофу с рисовой лапшой и стручковой фасолью", ["lunch", "dinner", "meatless", "simple"], 1, 15, "budget", [("tofu_firm", 160), ("rice_noodles_dry", 65), ("green_beans_frozen", 150), ("soy_sauce", 15), ("olive_oil", 7)]),
    ("rec_extra_19", "Омлет с брокколи и куриным бедром", ["breakfast", "dinner", "highProtein"], 1, 15, "budget", [("chicken_egg", 120), ("egg_white", 70), ("chicken_thigh_skinless", 100), ("broccoli_frozen", 120)]),
    ("rec_extra_20", "Кефир 2.5% с бананом и тыквенными семечками", ["snack", "simple", "budget", "meatless"], 1, 3, "budget", [("kefir_2_5", 250), ("banana_peeled", 110), ("pumpkin_seeds", 15)]),
    ("rec_extra_21", "Бутерброд на цельнозерновом хлебе с хумусом и авокадо", ["snack", "breakfast", "meatless", "simple"], 1, 5, "standard", [("whole_grain_bread", 80), ("hummus", 60), ("avocado_fresh", 60), ("tomato_fresh", 80)]),
    ("rec_extra_22", "Утиная грудка запечённая с грушей и салатом", ["dinner", "highProtein"], 1, 30, "premium", [("duck_breast_skinless", 170), ("pear_fresh", 140), ("iceberg_lettuce", 100), ("olive_oil", 5)]),
    ("rec_extra_23", "Креветки с рисом басмати и зелёным горошком", ["lunch", "highProtein", "simple"], 1, 18, "premium", [("shrimp_boiled", 160), ("rice_basmati_dry", 70), ("green_peas_frozen", 100), ("butter_82", 5)]),
    ("rec_extra_24", "Свиная вырезка с картофелем и солёным огурцом", ["lunch", "highProtein", "budget"], 1, 30, "budget", [("pork_tenderloin", 170), ("potato_raw", 220), ("pickles_cucumber", 80), ("olive_oil", 6)]),
    ("rec_extra_25", "Творог 0.5% с греческим йогуртом и клубникой", ["snack", "dessert", "highProtein", "simple", "meatless"], 1, 3, "budget", [("tvorog_0", 180), ("greek_yogurt_2", 70), ("strawberries", 120)]),
    ("rec_extra_26", "Чечевица с болгарским перцем и куриной грудкой", ["lunch", "highProtein", "budget", "mealPrep"], 1, 25, "budget", [("lentils_red_dry", 65), ("chicken_breast_raw", 160), ("bell_pepper", 120), ("olive_oil", 6)]),
    ("rec_extra_27", "Греческий йогурт с мёдом и фундуком", ["snack", "dessert", "simple", "meatless"], 1, 2, "standard", [("greek_yogurt_2", 180), ("honey", 15), ("hazelnuts", 20)]),
    ("rec_extra_28", "Макароны с тунцом и томатами", ["lunch", "highProtein", "simple", "budget"], 1, 15, "budget", [("pasta_durum_dry", 75), ("tuna_canned_water", 130), ("tomato_fresh", 150), ("olive_oil", 7)]),
    ("rec_extra_29", "Перловка с куриным филе и стручковой фасолью", ["lunch", "highProtein", "budget", "mealPrep"], 1, 35, "budget", [("pearl_barley_dry", 70), ("chicken_breast_raw", 170), ("green_beans_frozen", 150), ("sunflower_oil", 6)]),
    ("rec_extra_30", "Салат со свёклой, брынзой и тыквенными семечками", ["dinner", "meatless", "simple", "budget"], 1, 5, "budget", [("beetroot_boiled", 200), ("cheese_feta", 45), ("pumpkin_seeds", 15), ("olive_oil", 7)]),
    ("rec_extra_31", "Горбуша с рисом и морковью на пару", ["lunch", "dinner", "highProtein", "budget", "mealPrep"], 1, 25, "budget", [("pink_salmon", 170), ("white_rice_dry", 70), ("carrot_fresh", 120), ("olive_oil", 5)]),
    ("rec_extra_32", "Тёплый салат с нутом, шпинатом и яйцом", ["dinner", "meatless", "highProtein", "simple"], 1, 12, "budget", [("chickpeas_cooked", 150), ("spinach_fresh", 60), ("chicken_egg", 120), ("olive_oil", 7)]),
    ("rec_extra_33", "Смузи из молока, какао, арахисовой пасты и банана", ["smoothie", "dessert", "simple", "meatless"], 1, 3, "budget", [("milk_2_5", 250), ("banana_peeled", 120), ("peanut_butter", 15), ("cocoa_powder", 8)]),
    ("rec_extra_34", "Хлебцы с творожным кремом и мандаринами", ["snack", "simple", "budget", "meatless"], 1, 3, "budget", [("rice_cakes", 25), ("tvorog_5", 100), ("tangerine", 120)]),
    ("rec_extra_35", "Булгур с индейкой и брокколи", ["lunch", "highProtein", "mealPrep"], 1, 25, "standard", [("bulgur_dry", 70), ("turkey_breast", 170), ("broccoli_frozen", 150), ("olive_oil", 6)]),
    ("rec_extra_36", "Овсянка с творогом, грушей и семенами льна", ["breakfast", "highProtein", "budget", "meatless"], 1, 10, "budget", [("oats_rolled_dry", 50), ("tvorog_5", 100), ("pear_fresh", 140), ("flax_seeds", 10)]),
]

for eid, ename, ecats, eserv, eprep, ebudget, eing in EXTRA_COMBOS:
    RAW_RECIPES.append(
        {
            "id": eid,
            "name": ename,
            "categories": ecats,
            "servings": eserv,
            "prepTimeMinutes": eprep,
            "budgetTier": ebudget,
            "ingredients": eing,
            "steps": [
                "Подготовьте все ингредиенты согласно списку и промойте овощи/крупы.",
                "Приготовьте белковый компонент и гарнир до полной кулинарной готовности удобным способом (варка, тушение или запекание).",
                "Соедините ингредиенты, приправьте по вкусу и подавайте к столу.",
            ],
            "substitutions": ["Белковый компонент и гарнир можно взаимозаменять в рамках аналогичной группы продуктов."],
            "isMealPrepFriendly": "mealPrep" in ecats,
        }
    )


def _enrich_categories(raw_cats, name, ing_ids):
    cats = list(raw_cats)
    cat_set = set(cats)
    low = name.lower()

    def add(c):
        if c not in cat_set:
            cat_set.add(c)
            cats.append(c)

    if "smoothie" in cat_set:
        add("drinks")
    if ("simple" in cat_set or "budget" in cat_set) and "quickBudget" not in cat_set:
        add("quickBudget")
    if any(w in low for w in ("суп", "борщ", "щи", "уха", "рамен", "фо ", "харчо", "окрошк", "свекольник", "солянк", "гаспачо")):
        add("soup")
    if any(w in low for w in ("салат", "винегрет", "мимоза", "оливье", "цезарь")):
        add("salad")
    if any(w in low for w in ("паста", "спагетти", "макарон", "феттучини", "пенне", "лапш", "удон", "соба", "фунчоза", "лазанья")):
        add("pasta")
    if any(fid in ing_ids for fid in ("salmon_atlantic", "salmon_raw", "salmon_salted", "pink_salmon", "trout_fillet", "cod_fillet", "pollock_fillet", "hake_fillet", "tilapia_fillet", "tuna_canned_water", "mackerel_raw", "herring_fillet", "shrimp_boiled", "shrimp_raw", "squid_fillet", "dorado_fillet", "perch_pike", "mussels_boiled")):
        add("fishSeafood")
    elif any(fid in ing_ids for fid in ("chicken_breast_raw", "chicken_breast_cooked", "chicken_thigh_skinless", "turkey_breast", "turkey_breast_cooked", "turkey_mince_lean", "beef_lean_sirloin", "beef_cooked", "beef_mince_lean", "pork_tenderloin", "pork_cooked", "lamb_lean", "veal_lean", "duck_breast_skinless", "rabbit_meat", "chicken_liver", "beef_liver")):
        if not ("soup" in cat_set and len(ing_ids) >= 6):
            add("meat")
    if any(w in low for w in ("сырник", "запеканка", "блин", "оладь", "панкейк", "вафл", "пирог", "пицц", "маффин", "кекс", "булочк", "хачапури", "слоек", "слойк")):
        add("bakery")
    if any(w in low for w in ("смузи", "шейк", "коктейль", "ласси", "кофе", "латте", "капучино", "матча", "морс", "чай", "какао")):
        add("drinks")
    if any(w in low for w in ("гречк", "творог", "овсянк", "сырник", "борщ", "щи", "окрошк", "котлет", "тефтел", "запекан")):
        add("homeStyle")
    if "russian" not in cat_set and any(w in low for w in ("борщ", "щи", "окрошк", "сырник", "гречк", "творог", "пельмен", "вареник", "голубц")):
        add("russian")
    if not (cat_set & {"breakfast", "lunch", "dinner", "snack"}):
        add("lunch")
    return cats


def _default_yield_factor(cats, ing_ids):
    if "soup" in cats:
        return 0.94
    if "drinks" in cats or "salad" in cats:
        return 1.0
    dry_grains = {"buckwheat_dry", "white_rice_dry", "brown_rice_dry", "rice_basmati_dry", "oats_rolled_dry", "quinoa_dry", "bulgur_dry", "pearl_barley_dry", "millet_dry", "couscous_dry", "pasta_durum_dry", "lentils_red_dry", "lentils_green_dry"}
    if ing_ids & dry_grains:
        return 1.35
    if "meat" in cats or "bakery" in cats:
        return 0.90
    return 0.96


def _convert_tuple_dish(row):
    rid, name, categories, servings, prep_min, budget, ingredients, steps, subs, yield_factor = row
    return {
        "id": rid,
        "name": name,
        "categories": categories,
        "servings": servings,
        "prepTimeMinutes": prep_min,
        "budgetTier": budget,
        "ingredients": ingredients,
        "steps": steps,
        "substitutions": subs,
        "yieldFactor": yield_factor,
        "isMealPrepFriendly": "mealPrep" in categories,
    }


def _derive_rich_recipe_meta(name, categories, prep_min, ing_names, steps):
    joined_steps = " ".join(steps).lower()
    low_name = name.lower()
    cat_set = set(categories)

    # Prep vs Cook split
    total_m = max(5, int(prep_min))
    if "drinks" in cat_set or ("salad" in cat_set and "запеч" not in low_name):
        prep_m = max(3, int(round(total_m * 0.8)))
        cook_m = max(0, total_m - prep_m)
    else:
        prep_m = max(3, min(15, int(round(total_m * 0.3))))
        cook_m = max(2, total_m - prep_m)

    # Difficulty
    if total_m <= 18 and len(steps) <= 3:
        difficulty = "easy"
    elif total_m >= 40 or len(steps) >= 4:
        difficulty = "hard"
    else:
        difficulty = "medium"

    # Equipment extracted faithfully from steps & category
    eq = []
    if any(w in joined_steps for w in ("духовк", "выпека", "запека", "форм")):
        eq.append("Духовка и форма")
    if any(w in joined_steps for w in ("сковород", "обжар", "припуст", "пассе", "туш")):
        eq.append("Сковорода")
    if any(w in joined_steps for w in ("гриль", "шампур")):
        eq.append("Гриль / сковорода-гриль")
    if any(w in joined_steps for w in ("вари", "отвар", "бульон", "кастрюл", "кипят", "том")):
        eq.append("Кастрюля / сотейник")
    if any(w in joined_steps for w in ("блендер", "пюрир", "взбей")):
        eq.append("Блендер или венчик")
    if not eq:
        eq.append("Глубокая миска и нож")
    else:
        eq.append("Нож и разделочная доска")

    # Storage advice aligned with dish type
    if "soup" in cat_set:
        storage = "До 3–4 дней в холодильнике при +2…+4°C в закрытом контейнере; разогревайте порционно."
    elif "salad" in cat_set or "omelet" in low_name or "омлет" in low_name or "скрэмбл" in low_name or "яичниц" in low_name:
        storage = "Лучше подавать сразу после приготовления; заправленный салат хранится не более 12 часов."
    elif "drinks" in cat_set or "smoothie" in cat_set:
        storage = "Рекомендуется употребить свежим в течение 2–4 часов (в холодильнике до 24 часов)."
    else:
        storage = "До 2–3 дней в герметичном контейнере при +2…+4°C; подходит для заготовки на несколько дней."

    top_ings = ", ".join(ing_names[:3])
    focus = "высокобелковое сбалансированное блюдо" if "highProtein" in cat_set else "домашнее сбалансированное блюдо"
    desc = f"{focus.capitalize()} на основе: {top_ings}. Время активной подготовки — {prep_m} мин."
    return {
        "description": desc,
        "prepMinutes": prep_m,
        "cookMinutes": cook_m,
        "difficulty": difficulty,
        "equipment": eq[:3],
        "storageAdvice": storage,
    }


def build_recipes(food_map):
    from dishes import (
        dishes_russian_home,
        dishes_european_pasta_meat,
        dishes_asian_world,
        dishes_bakery_fastfood_drinks,
        dishes_meat_garnish_fitness,
        dishes_fish_seafood_meals,
        dishes_breakfasts_casseroles,
        dishes_soups_salads_legumes_world,
    )

    all_raw = list(RAW_RECIPES)
    for mod in (
        dishes_russian_home,
        dishes_european_pasta_meat,
        dishes_asian_world,
        dishes_bakery_fastfood_drinks,
        dishes_meat_garnish_fitness,
        dishes_fish_seafood_meals,
        dishes_breakfasts_casseroles,
        dishes_soups_salads_legumes_world,
    ):
        all_raw.extend(_convert_tuple_dish(row) for row in mod.DISHES)

    recipes = []
    seen_ids = set()
    seen_names = set()

    for raw in all_raw:
        rid = raw["id"]
        norm_name = " ".join(raw["name"].lower().split())
        if rid in seen_ids:
            raise ValueError(f"Duplicate recipe id: {rid}")
        if norm_name in seen_names:
            raise ValueError(f"Duplicate recipe name: {raw['name']}")
        seen_ids.add(rid)
        seen_names.add(norm_name)

        servings = max(1, int(raw["servings"]))
        total_kcal = 0.0
        total_p = 0.0
        total_f = 0.0
        total_c = 0.0
        total_fiber = 0.0
        raw_grams_sum = 0.0
        allergens = set()
        all_veg = True
        all_vegan = True
        ing_ids = set()

        ing_list = []
        for food_id, grams in raw["ingredients"]:
            if food_id not in food_map:
                raise KeyError(f"Unknown foodId '{food_id}' in recipe '{rid}'")
            food = food_map[food_id]
            ing_ids.add(food_id)
            raw_grams_sum += float(grams)
            factor = grams / 100.0
            total_kcal += food["kcalPer100g"] * factor
            total_p += food["proteinPer100g"] * factor
            total_f += food["fatPer100g"] * factor
            total_c += food["carbsPer100g"] * factor
            total_fiber += food["fiberPer100g"] * factor
            for a in food["allergens"]:
                allergens.add(a)
            if not food["isVegetarian"]:
                all_veg = False
            if not food["isVegan"]:
                all_vegan = False
            ing_list.append(
                {
                    "foodId": food_id,
                    "foodName": food["name"],
                    "grams": round(float(grams), 1),
                }
            )

        categories = _enrich_categories(raw["categories"], raw["name"], ing_ids)
        if total_p / servings >= 25.0 and "highProtein" not in categories:
            categories.append("highProtein")

        y_factor = raw.get("yieldFactor") or _default_yield_factor(categories, ing_ids)
        total_weight_g = max(30.0, round(raw_grams_sum * y_factor, 1))
        per100 = 100.0 / total_weight_g

        dietary_tags = []
        if all_veg:
            dietary_tags.append("vegetarian")
        if all_vegan:
            dietary_tags.append("vegan")
        if total_p / servings >= 25.0:
            dietary_tags.append("highProtein")
        if "gluten" not in allergens:
            dietary_tags.append("glutenFree")
        if "dairy" not in allergens:
            dietary_tags.append("lactoseFree")

        rich = _derive_rich_recipe_meta(
            raw["name"],
            categories,
            raw["prepTimeMinutes"],
            [x["foodName"] for x in ing_list],
            raw["steps"],
        )

        recipes.append(
            {
                "id": rid,
                "name": raw["name"],
                "description": raw.get("description") or rich["description"],
                "categories": categories,
                "servings": servings,
                "prepTimeMinutes": raw["prepTimeMinutes"],
                "prepMinutes": raw.get("prepMinutes", rich["prepMinutes"]),
                "cookMinutes": raw.get("cookMinutes", rich["cookMinutes"]),
                "difficulty": raw.get("difficulty") or rich["difficulty"],
                "equipment": raw.get("equipment") or rich["equipment"],
                "storageAdvice": raw.get("storageAdvice") or rich["storageAdvice"],
                "budgetTier": raw["budgetTier"],
                "ingredients": ing_list,
                "steps": raw["steps"],
                "substitutions": raw["substitutions"],
                "allergens": sorted(allergens),
                "dietaryTags": dietary_tags,
                "totalWeightGrams": total_weight_g,
                "kcalPerServing": round(total_kcal / servings, 1),
                "proteinPerServing": round(total_p / servings, 1),
                "fatPerServing": round(total_f / servings, 1),
                "carbsPerServing": round(total_c / servings, 1),
                "fiberPerServing": round(total_fiber / servings, 1),
                "kcalPer100g": round(total_kcal * per100, 1),
                "proteinPer100g": round(total_p * per100, 1),
                "fatPer100g": round(total_f * per100, 1),
                "carbsPer100g": round(total_c * per100, 1),
                "fiberPer100g": round(total_fiber * per100, 1),
                "nutritionSource": "Расчёт по ингредиентам (USDA FoodData Central / Справочник Скурихина)",
                "isMealPrepFriendly": raw["isMealPrepFriendly"],
            }
        )
    return recipes
