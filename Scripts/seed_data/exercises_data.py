"""215+ unique Russian strength exercises across all 15 muscle groups and 8 equipment types."""

TECHNIQUE_TEMPLATES = {
    "horizontalPush": [
        "Лягте или займите исходную позицию с устойчивой опорой лопаток и стоп.",
        "Установите хват чуть шире плеч, сохраняя нейтральное положение запястий.",
        "Плавно опустите снаряд к нижней/средней линии груди под контролем (2–3 секунды).",
        "Мощным, но контролируемым движением выжмите вес вверх без отрыва таза и рывка.",
        "В верхней точке не выключайте локтевые суставы до жёсткого замка и контролируйте дыхание.",
    ],
    "verticalPush": [
        "Займите устойчивое положение сидя или стоя, напрягите мышцы кора и ягодицы.",
        "Установите локти слегка перед корпусом (примерно 30° в плоскости лопатки).",
        "Выжмите снаряд вертикально вверх по прямой траектории без чрезмерного прогиба поясницы.",
        "Плавно опустите вес в исходную позицию до уровня подбородка или плеч.",
    ],
    "horizontalPull": [
        "Зафиксируйте корпус в стабильном наклоне или с упором груди, сохраняя нейтральную спину.",
        "Начните движение с приведения и опускания лопаток, а не с рывка руками.",
        "Тяните снаряд к нижней части груди или поясу, ведя локти вдоль корпуса.",
        "Сделайте короткую паузу на пике сокращения и плавно верните вес под контролем.",
    ],
    "verticalPull": [
        "Возьмитесь за перекладину или рукоять выбранным хватом, полностью выпрямив руки без провисания в плечах.",
        "Опустите плечи вниз и сведите лопатки в начале движения.",
        "Тяните грудь к рукояти или перекладине, направляя локти вниз и немного назад.",
        "Плавно вернитесь в исходную позицию, полностью контролируя растяжение широчайших.",
    ],
    "quadDominant": [
        "Поставьте стопы на ширине плеч или чуть шире, слегка развернув носки наружу.",
        "Напрягите мышцы кора и сохраняйте нейтральное положение позвоночника на всей амплитуде.",
        "Начните сгибание в тазобедренном и коленном суставах, удерживая колени по линии стоп.",
        "Опуститесь до комфортной рабочей глубины без подкручивания таза и отрыва пяток.",
        "Поднимитесь вверх, равномерно давя всей стопой в опору.",
    ],
    "hipHinge": [
        "Поставьте стопы на ширине таза, колени держите слегка согнутыми и мягкими.",
        "Отведите таз назад, наклоняя корпус с абсолютно прямой спиной и подтянутым кором.",
        "Опускайте снаряд близко к бёдрам и голеням до выраженного натяжения задней поверхности бедра.",
        "За счёт сокращения ягодичных и бицепса бедра вернитесь в вертикальное положение без переразгибания поясницы.",
    ],
    "armFlexion": [
        "Зафиксируйте плечевую кость вдоль корпуса или на опоре без раскачки туловища.",
        "Плавно согните локтевой сустав, направляя усилие на целевую группу сгибателей.",
        "Задержитесь на 1 секунду в верхней точке пикового сокращения.",
        "Подконтрольно разогните руку почти до конца, сохраняя напряжение в мышце.",
    ],
    "armExtension": [
        "Стабилизируйте плечевую кость и зафиксируйте локти в выбранной плоскости.",
        "Разогните руки в локтевом суставе за счёт целевого сокращения трицепса.",
        "Избегайте разведения локтей в стороны и помощи корпусом.",
        "Плавно верните снаряд в исходное положение до комфортного растяжения трицепса.",
    ],
    "shoulderIsolation": [
        "Займите устойчивую стойку или сидячее положение с лёгким наклоном при необходимости.",
        "Держите локти слегка согнутыми и зафиксированными под одним углом.",
        "Поднимайте или отводите вес плавно, ведя движение локтями, без рывка трапециями.",
        "Опускайте снаряд медленнее подъёма, сохраняя постоянное напряжение в дельтах.",
    ],
    "calfRaise": [
        "Установите переднюю часть стопы на устойчивую платформу, пятка свободно опускается вниз.",
        "Опуститесь в нижнюю точку и сделайте короткую паузу для полного растяжения икроножных.",
        "Поднимитесь максимально высоко на носки без сгибания коленей (если выполняется стоя).",
        "Задержитесь в верхней точке на 1 секунду и плавно вернитесь вниз.",
    ],
    "coreFlexion": [
        "Займите исходное положение, прижав поясницу к опоре или стабилизировав таз.",
        "На выдохе скручивайте грудную клетку к тазу или подтягивайте таз к корпусу за счёт мышц живота.",
        "Избегайте тяги за голову руками или инерционных махов ногами.",
        "Плавно вернитесь в исходное положение без расслабления пресса в нижней точке.",
    ],
    "coreStability": [
        "Выстройте нейтральную линию от макушки до пяток или таза, напрягите пресс и ягодицы.",
        "Дышите ровно и контролируемо, не задерживая дыхание надолго.",
        "Удерживайте статическое положение или выполняйте движение без провала поясницы и перекоса таза.",
        "Завершите подход при потере технически ровного положения корпуса.",
    ],
    "gluteIsolation": [
        "Настройте опору или амплитуду так, чтобы основная нагрузка приходилась на ягодичные мышцы.",
        "Напрягите пресс и зафиксируйте нейтральную поясницу, избегая чрезмерного прогиба.",
        "Выполните движение до полного разгибания или отведения бедра с паузой на пике.",
        "Вернитесь в исходное положение под контролем без потери тонуса.",
    ],
    "carry": [
        "Поднимите снаряд со спиной в нейтральном положении, словно выполняя становую тягу.",
        "Опустите плечи вниз, раскройте грудную клетку и напрягите кор на 360 градусов.",
        "Выполняйте короткие уверенные шаги, не допуская раскачивания корпуса в стороны.",
        "Плавно опустите снаряд на опору или пол после завершения дистанции или времени.",
    ],
}

MISTAKES_TEMPLATES = {
    "horizontalPush": [
        "Сведение локтей в линию с плечами (90°), повышающее нагрузку на плечевые суставы.",
        "Отрыв таза от скамьи и отбив снаряда от грудной клетки.",
        "Потеря контроля в нижней фазе и завал запястий назад.",
    ],
    "verticalPush": [
        "Сильный прогиб в пояснице и превращение жима стоя в наклонный жим.",
        "Чрезмерное разведение локтей назад без стабилизации лопаток.",
        "Использование инерции ног в строгом жимовом движении.",
    ],
    "horizontalPull": [
        "Раскачка корпусом и рывок поясницей для срыва веса.",
        "Округление грудного и поясничного отделов спины под нагрузкой.",
        "Подъём плеч к ушам вместо работы нижней частью трапеций и широчайшими.",
    ],
    "verticalPull": [
        "Подтягивание или тяга исключительно за счёт бицепса при зажатых плечах.",
        "Сильный мах ногами и инерция корпуса в начале повторения.",
        "Неполная амплитуда или резкое бросание веса в верхней фазе.",
    ],
    "quadDominant": [
        "Завал коленей внутрь (вальгус) при подъёме из нижней точки.",
        "Отрыв пяток от опоры и смещение веса на носки.",
        "Сильное округление поясницы («клевок тазом») в самой глубокой фазе.",
    ],
    "hipHinge": [
        "Округление поясницы при опускании снаряда ниже колен.",
        "Превращение тазово-доминантного движения в присед с чрезмерным сгибанием колен.",
        "Удаление снаряда от линии бёдер и голеней вперёд.",
    ],
    "armFlexion": [
        "Сильный читинг корпусом и выведение локтей далеко вперёд в нижней фазе.",
        "Слишком быстрое опускание веса под действием гравитации.",
        "Заламывание кистей вверх вместо нейтрального предплечья.",
    ],
    "armExtension": [
        "Разведение локтей в стороны и подключение грудных или плеч.",
        "Смещение плечевой кости при фиксированных вариантах разгибаний.",
        "Чрезмерный вес, приводящий к дискомфорту в локтевых связках.",
    ],
    "shoulderIsolation": [
        "Подъём плеч к ушам и перехват нагрузки верхней трапецией.",
        "Рывок поясницей для старта движения из нижней точки.",
        "Чрезмерно высокий подъём с перегрузкой вращательной манжеты.",
    ],
    "calfRaise": [
        "Пружинящие быстрые отскоки без паузы на растяжение внизу.",
        "Неполный подъём на носок и сокращённая амплитуда.",
        "Сгибание коленей для помощи в верхней точке стоячего подъёма.",
    ],
    "coreFlexion": [
        "Подъём прямого корпуса за счёт сгибателей бедра вместо скручивания позвоночника.",
        "Давление руками на затылок и перегрузка шеи.",
        "Работа по инерции без контроля негативной фазы.",
    ],
    "coreStability": [
        "Провисание поясницы или избыточный подъём таза вверх.",
        "Задержка дыхания до головокружения.",
        "Перекос плеч или таза в антиротационных упражнениях.",
    ],
    "gluteIsolation": [
        "Переразгибание поясницы вместо работы тазобедренного сустава.",
        "Слишком быстрые рывки без паузы в точке пикового сокращения.",
        "Смещение стоп, переносящее нагрузку на квадрицепс или поясницу.",
    ],
    "carry": [
        "Сутулость и выдвижение головы вперёд под тяжёлым весом.",
        "Раскачка корпуса из стороны в сторону при шаге.",
        "Ускорение темпа за счёт потери стабильности кора.",
    ],
}

SAFETY_TEMPLATES = {
    "horizontalPush": "Выполняйте разминку плечевых суставов и лопаток перед тяжёлыми подходами. При дискомфорте в плече уменьшите угол отведения локтей или перейдите на гантели.",
    "verticalPush": "Контролируйте напряжение ягодиц и пресса для защиты поясницы. Избегайте форсированных повторений с прогибом спины.",
    "horizontalPull": "Сохраняйте нейтральную спину и подбирайте вес, позволяющий контролировать паузу в конечной точке без рывка поясницей.",
    "verticalPull": "Не опускайтесь рывком в вис и следите за комфортом в передней части плечевого сустава.",
    "quadDominant": "Следите за положением коленей по направлению носков и контролируйте глубину приседания в соответствии с мобильностью голеностопа и тазобедренных суставов.",
    "hipHinge": "Останавливайте опускание в точке, где сохраняется нейтральная спина. Не округляйте поясницу ради большей глубины.",
    "armFlexion": "Не гонитесь за предельным весом ценой боли в локтевых сухожилиях или запястьях; при дискомфорте используйте изогнутый гриф или гантели.",
    "armExtension": "Перед рабочими подходами разогрейте локтевые суставы лёгким подходом на высокий повторный диапазон.",
    "shoulderIsolation": "Работайте в умеренном весе с чистой техникой; избегайте вращения плеча внутрь в верхней точке.",
    "calfRaise": "Опирайтесь надёжно на платформу, чтобы стопа не соскальзывала, и плавно растягивайте ахиллово сухожилие.",
    "coreFlexion": "Выполняйте скручивания плавно и избегайте избыточной амплитуды при дискомфорте в пояснице.",
    "coreStability": "Прекращайте подход при появлении напряжения в пояснице вместо мышц живота и кора.",
    "gluteIsolation": "Удерживайте рёбра опущенными, а взгляд направленным чуть вперёд, чтобы исключить переразгибание поясницы.",
    "carry": "Поднимайте и ставьте отягощение с ровной спиной и используйте безопасное пространство без препятствий под ногами.",
}

DEFAULT_STEPS = {
    "barbell": 2.5,
    "dumbbell": 2.0,
    "machine": 5.0,
    "cable": 2.5,
    "pullUpBar": 2.5,
    "dipBars": 2.5,
    "bodyweight": 0.0,
    "resistanceBand": 0.0,
}

# Tuple format:
# (id, name, primaryMuscle, secondaryMuscles, equipment, movementPattern, difficulty, isCompound, jointStressTags)
RAW_EXERCISES = [
    # --- CHEST (18) ---
    ("bench_press_barbell", "Жим штанги лёжа на горизонтальной скамье", "chest", ["frontDelts", "triceps"], "barbell", "horizontalPush", "intermediate", True, ["shoulders", "wrists"]),
    ("incline_bench_barbell", "Жим штанги лёжа на наклонной скамье (30°)", "chest", ["frontDelts", "triceps"], "barbell", "horizontalPush", "intermediate", True, ["shoulders", "wrists"]),
    ("decline_bench_barbell", "Жим штанги лёжа с отрицательным наклоном", "chest", ["triceps", "frontDelts"], "barbell", "horizontalPush", "intermediate", True, ["shoulders"]),
    ("bench_press_dumbbell", "Жим гантелей лёжа на горизонтальной скамье", "chest", ["frontDelts", "triceps"], "dumbbell", "horizontalPush", "beginner", True, ["shoulders"]),
    ("incline_bench_dumbbell", "Жим гантелей на наклонной скамье (30°)", "chest", ["frontDelts", "triceps"], "dumbbell", "horizontalPush", "beginner", True, ["shoulders"]),
    ("neutral_grip_db_press", "Жим гантелей нейтральным хватом лёжа", "chest", ["triceps", "frontDelts"], "dumbbell", "horizontalPush", "beginner", True, []),
    ("dumbbell_fly_flat", "Разведение гантелей лёжа на горизонтальной скамье", "chest", ["frontDelts"], "dumbbell", "horizontalPush", "beginner", False, ["shoulders"]),
    ("dumbbell_fly_incline", "Разведение гантелей на наклонной скамье", "chest", ["frontDelts"], "dumbbell", "horizontalPush", "beginner", False, ["shoulders"]),
    ("machine_chest_press", "Жим от груди в рычажном тренажёре сидя", "chest", ["frontDelts", "triceps"], "machine", "horizontalPush", "beginner", True, []),
    ("incline_machine_chest_press", "Наклонный жим в тренажёре Хаммер", "chest", ["frontDelts", "triceps"], "machine", "horizontalPush", "beginner", True, []),
    ("pec_deck_fly", "Сведение рук в тренажёре «Бабочка» (Пек-дек)", "chest", ["frontDelts"], "machine", "horizontalPush", "beginner", False, ["shoulders"]),
    ("cable_crossover_high", "Сведение рук в кроссовере сверху вниз", "chest", ["frontDelts"], "cable", "horizontalPush", "beginner", False, ["shoulders"]),
    ("cable_crossover_low", "Сведение рук в кроссовере снизу вверх", "chest", ["frontDelts"], "cable", "horizontalPush", "beginner", False, ["shoulders"]),
    ("cable_chest_press", "Жим на грудь стоя в кроссовере", "chest", ["triceps", "frontDelts", "core"], "cable", "horizontalPush", "beginner", True, []),
    ("push_up_classic", "Классические отжимания от пола", "chest", ["triceps", "frontDelts", "core"], "bodyweight", "horizontalPush", "beginner", True, ["wrists"]),
    ("push_up_incline_hands", "Отжимания с руками на возвышении", "chest", ["triceps", "frontDelts"], "bodyweight", "horizontalPush", "beginner", True, []),
    ("push_up_decline_feet", "Отжимания с ногами на возвышении", "chest", ["frontDelts", "triceps", "core"], "bodyweight", "horizontalPush", "intermediate", True, ["shoulders", "wrists"]),
    ("dips_chest_lean", "Отжимания на брусьях с акцентом на грудь", "chest", ["triceps", "frontDelts"], "dipBars", "horizontalPush", "intermediate", True, ["shoulders", "elbows"]),

    # --- LATS (16) ---
    ("pull_up_overhand", "Подтягивания прямым широким хватом", "lats", ["upperBack", "biceps", "forearms"], "pullUpBar", "verticalPull", "intermediate", True, ["shoulders"]),
    ("pull_up_neutral", "Подтягивания нейтральным хватом", "lats", ["upperBack", "biceps", "forearms"], "pullUpBar", "verticalPull", "intermediate", True, []),
    ("chin_up_underhand", "Подтягивания обратным хватом", "lats", ["biceps", "upperBack", "forearms"], "pullUpBar", "verticalPull", "intermediate", True, ["elbows"]),
    ("assisted_pull_up_band", "Подтягивания с резиновой петлёй", "lats", ["upperBack", "biceps"], "resistanceBand", "verticalPull", "beginner", True, []),
    ("assisted_pull_up_machine", "Подтягивания в гравитроне", "lats", ["upperBack", "biceps"], "machine", "verticalPull", "beginner", True, []),
    ("lat_pulldown_wide", "Тяга верхнего блока широким хватом к груди", "lats", ["upperBack", "biceps"], "cable", "verticalPull", "beginner", True, []),
    ("lat_pulldown_neutral", "Тяга верхнего блока узким нейтральным хватом", "lats", ["biceps", "upperBack"], "cable", "verticalPull", "beginner", True, []),
    ("lat_pulldown_underhand", "Тяга верхнего блока обратным хватом", "lats", ["biceps", "upperBack"], "cable", "verticalPull", "beginner", True, []),
    ("single_arm_lat_pulldown", "Тяга верхнего блока одной рукой сидя", "lats", ["biceps", "core"], "cable", "verticalPull", "intermediate", True, []),
    ("straight_arm_pulldown", "Пуловер с прямой рукоятью на верхнем блоке", "lats", ["triceps", "core"], "cable", "verticalPull", "beginner", False, []),
    ("dumbbell_pullover", "Пуловер с гантелью лёжа на скамье", "lats", ["chest", "core"], "dumbbell", "verticalPull", "intermediate", False, ["shoulders"]),
    ("one_arm_dumbbell_row", "Тяга гантели одной рукой в наклоне с упором", "lats", ["upperBack", "biceps", "rearDelts"], "dumbbell", "horizontalPull", "beginner", True, []),
    ("barbell_bent_over_row", "Тяга штанги в наклоне к поясу", "lats", ["upperBack", "rearDelts", "biceps", "core"], "barbell", "horizontalPull", "intermediate", True, ["lowerBack"]),
    ("pendlay_row_barbell", "Тяга штанги с пола (тяга Пендли)", "lats", ["upperBack", "rearDelts", "biceps"], "barbell", "horizontalPull", "advanced", True, ["lowerBack"]),
    ("machine_high_row", "Верхняя тяга в рычажном тренажёре Хаммер", "lats", ["upperBack", "biceps"], "machine", "verticalPull", "beginner", True, []),
    ("band_lat_pulldown", "Тяга эспандера сверху на широчайшие", "lats", ["upperBack", "biceps"], "resistanceBand", "verticalPull", "beginner", True, []),

    # --- UPPER BACK (15) ---
    ("seated_cable_row_neutral", "Горизонтальная тяга нижнего блока к поясу", "upperBack", ["lats", "rearDelts", "biceps"], "cable", "horizontalPull", "beginner", True, []),
    ("seated_cable_row_wide", "Тяга нижнего блока широким хватом к груди", "upperBack", ["rearDelts", "lats", "biceps"], "cable", "horizontalPull", "beginner", True, []),
    ("chest_supported_db_row", "Тяга гантелей лёжа грудью на наклонной скамье", "upperBack", ["lats", "rearDelts", "biceps"], "dumbbell", "horizontalPull", "beginner", True, []),
    ("t_bar_row_chest_supported", "Тяга Т-грифа с упором груди в тренажёре", "upperBack", ["lats", "rearDelts", "biceps"], "machine", "horizontalPull", "beginner", True, []),
    ("t_bar_row_free", "Тяга Т-грифа в наклоне", "upperBack", ["lats", "rearDelts", "core"], "barbell", "horizontalPull", "intermediate", True, ["lowerBack"]),
    ("machine_seated_row", "Горизонтальная тяга в тренажёре с упором в грудь", "upperBack", ["lats", "rearDelts", "biceps"], "machine", "horizontalPull", "beginner", True, []),
    ("inverted_row_bar", "Австралийские подтягивания на низкой перекладине", "upperBack", ["lats", "biceps", "core"], "pullUpBar", "horizontalPull", "beginner", True, []),
    ("barbell_seal_row", "Тяга штанги лёжа грудью на высокой скамье", "upperBack", ["lats", "rearDelts", "biceps"], "barbell", "horizontalPull", "intermediate", True, []),
    ("barbell_shrugs", "Шраги со штангой стоя", "upperBack", ["forearms"], "barbell", "horizontalPull", "beginner", False, []),
    ("dumbbell_shrugs", "Шраги с гантелями стоя", "upperBack", ["forearms"], "dumbbell", "horizontalPull", "beginner", False, []),
    ("cable_face_pull_high_trap", "Тяга каната к переносице для верхней спины", "upperBack", ["rearDelts", "sideDelts"], "cable", "horizontalPull", "beginner", False, []),
    ("kelso_shrugs_db", "Шраги Келсо с гантелями на наклонной скамье", "upperBack", ["rearDelts"], "dumbbell", "horizontalPull", "intermediate", False, []),
    ("band_seated_row", "Горизонтальная тяга эспандера сидя", "upperBack", ["lats", "rearDelts"], "resistanceBand", "horizontalPull", "beginner", True, []),
    ("band_pull_apart", "Разведение эспандера перед грудью стоя", "upperBack", ["rearDelts"], "resistanceBand", "horizontalPull", "beginner", False, []),
    ("rack_pull_mid_shin", "Тяга штанги с плинтов на верх спины", "upperBack", ["glutes", "hamstrings", "forearms"], "barbell", "hipHinge", "advanced", True, ["lowerBack"]),

    # --- FRONT DELTS (12) ---
    ("overhead_press_barbell", "Армейский жим штанги стоя", "frontDelts", ["sideDelts", "triceps", "core"], "barbell", "verticalPush", "intermediate", True, ["shoulders", "lowerBack"]),
    ("seated_barbell_press", "Жим штанги сидя со скамьи 80°", "frontDelts", ["sideDelts", "triceps"], "barbell", "verticalPush", "intermediate", True, ["shoulders"]),
    ("seated_dumbbell_press", "Жим гантелей сидя вверх", "frontDelts", ["sideDelts", "triceps"], "dumbbell", "verticalPush", "beginner", True, ["shoulders"]),
    ("standing_dumbbell_press", "Жим гантелей стоя вверх", "frontDelts", ["sideDelts", "triceps", "core"], "dumbbell", "verticalPush", "beginner", True, ["shoulders"]),
    ("arnold_press_dumbbell", "Жим Арнольда сидя с гантелями", "frontDelts", ["sideDelts", "triceps"], "dumbbell", "verticalPush", "intermediate", True, ["shoulders"]),
    ("machine_shoulder_press", "Жим вверх в тренажёре для плеч", "frontDelts", ["sideDelts", "triceps"], "machine", "verticalPush", "beginner", True, []),
    ("landmine_press_single", "Жим одной рукой в тренажёре Лэндмайн", "frontDelts", ["chest", "triceps", "core"], "barbell", "verticalPush", "beginner", True, []),
    ("front_raise_dumbbell", "Подъём гантелей перед собой стоя", "frontDelts", ["sideDelts"], "dumbbell", "shoulderIsolation", "beginner", False, []),
    ("front_raise_cable", "Подъём рукояти нижнего блока перед собой", "frontDelts", ["sideDelts"], "cable", "shoulderIsolation", "beginner", False, []),
    ("front_raise_barbell", "Подъём штанги или диска перед собой", "frontDelts", ["sideDelts"], "barbell", "shoulderIsolation", "beginner", False, []),
    ("pike_push_up", "Отжимания «домиком» (акцент на плечи)", "frontDelts", ["triceps", "sideDelts", "core"], "bodyweight", "verticalPush", "intermediate", True, ["wrists", "shoulders"]),
    ("band_overhead_press", "Жим эспандера стоя над головой", "frontDelts", ["sideDelts", "triceps"], "resistanceBand", "verticalPush", "beginner", True, []),

    # --- SIDE DELTS (12) ---
    ("lateral_raise_dumbbell", "Махи гантелями в стороны стоя", "sideDelts", ["frontDelts", "upperBack"], "dumbbell", "shoulderIsolation", "beginner", False, []),
    ("seated_lateral_raise_db", "Махи гантелями в стороны сидя", "sideDelts", ["frontDelts"], "dumbbell", "shoulderIsolation", "beginner", False, []),
    ("leaning_db_lateral_raise", "Отведение гантели в сторону в наклоне с опорой", "sideDelts", [], "dumbbell", "shoulderIsolation", "intermediate", False, []),
    ("cable_lateral_raise_single", "Отведение руки в сторону на нижнем блоке", "sideDelts", [], "cable", "shoulderIsolation", "beginner", False, []),
    ("cable_lateral_raise_behind", "Отведение в сторону на блоке сзади корпуса", "sideDelts", [], "cable", "shoulderIsolation", "intermediate", False, []),
    ("machine_lateral_raise", "Отведение рук в стороны в тренажёре", "sideDelts", [], "machine", "shoulderIsolation", "beginner", False, []),
    ("upright_row_ez_wide", "Протяжка штанги широким хватом к нижней груди", "sideDelts", ["upperBack", "frontDelts", "biceps"], "barbell", "shoulderIsolation", "intermediate", True, ["shoulders"]),
    ("upright_row_cable_rope", "Протяжка каната в нижнем блоке широким захватом", "sideDelts", ["upperBack", "biceps"], "cable", "shoulderIsolation", "beginner", True, []),
    ("upright_row_dumbbell", "Протяжка гантелей вдоль корпуса", "sideDelts", ["upperBack", "frontDelts"], "dumbbell", "shoulderIsolation", "beginner", True, []),
    ("lu_raises_dumbbell", "Полные дуговые подъёмы гантелей (Lu Raises)", "sideDelts", ["frontDelts", "upperBack"], "dumbbell", "shoulderIsolation", "intermediate", False, ["shoulders"]),
    ("band_lateral_raise", "Отведение рук в стороны с эспандером", "sideDelts", [], "resistanceBand", "shoulderIsolation", "beginner", False, []),
    ("y_raise_incline_db", "Подъёмы гантелей Y-формой лёжа на наклонной скамье", "sideDelts", ["rearDelts", "upperBack"], "dumbbell", "shoulderIsolation", "beginner", False, []),

    # --- REAR DELTS (12) ---
    ("rear_delt_fly_dumbbell", "Разведение гантелей в наклоне на задние дельты", "rearDelts", ["upperBack"], "dumbbell", "shoulderIsolation", "beginner", False, []),
    ("rear_delt_chest_supported", "Разведение гантелей лёжа грудью на скамье", "rearDelts", ["upperBack"], "dumbbell", "shoulderIsolation", "beginner", False, []),
    ("reverse_pec_deck", "Обратные разведения в тренажёре «Бабочка»", "rearDelts", ["upperBack"], "machine", "shoulderIsolation", "beginner", False, []),
    ("cable_face_pull_rope", "Лицевая тяга каната с разворотом плеча наружу", "rearDelts", ["upperBack", "sideDelts"], "cable", "horizontalPull", "beginner", False, []),
    ("cable_rear_delt_crossover", "Скрестные отведения назад в верхнем блоке", "rearDelts", ["upperBack"], "cable", "shoulderIsolation", "beginner", False, []),
    ("single_arm_cable_rear_fly", "Обратное отведение одной рукой в кроссовере", "rearDelts", ["upperBack"], "cable", "shoulderIsolation", "beginner", False, []),
    ("rear_delt_barbell_row", "Тяга штанги в наклоне к груди широким хватом", "rearDelts", ["upperBack", "lats"], "barbell", "horizontalPull", "intermediate", True, ["lowerBack"]),
    ("rear_delt_machine_row", "Высокая тяга широким хватом в тренажёре", "rearDelts", ["upperBack", "lats"], "machine", "horizontalPull", "beginner", True, []),
    ("band_face_pull", "Лицевая тяга с эспандером", "rearDelts", ["upperBack"], "resistanceBand", "horizontalPull", "beginner", False, []),
    ("band_reverse_fly", "Обратные разведения рук с эспандером", "rearDelts", ["upperBack"], "resistanceBand", "shoulderIsolation", "beginner", False, []),
    ("prone_w_raise", "W-подъёмы на наклонной скамье без веса или с малыми гантелями", "rearDelts", ["upperBack"], "bodyweight", "shoulderIsolation", "beginner", False, []),
    ("cable_external_rotation", "Наружное вращение плеча на блоке", "rearDelts", ["upperBack"], "cable", "shoulderIsolation", "beginner", False, []),

    # --- BICEPS (15) ---
    ("barbell_curl_straight", "Подъём прямой штанги на бицепс стоя", "biceps", ["forearms"], "barbell", "armFlexion", "beginner", False, ["wrists"]),
    ("ez_bar_curl", "Подъём EZ-штанги на бицепс стоя", "biceps", ["forearms"], "barbell", "armFlexion", "beginner", False, []),
    ("preacher_curl_ez", "Сгибания рук со штангой на скамье Скотта", "biceps", ["forearms"], "barbell", "armFlexion", "beginner", False, ["elbows"]),
    ("dumbbell_curl_standing", "Подъём гантелей на бицепс с супинацией стоя", "biceps", ["forearms"], "dumbbell", "armFlexion", "beginner", False, []),
    ("incline_dumbbell_curl", "Подъём гантелей на бицепс на наклонной скамье", "biceps", ["forearms"], "dumbbell", "armFlexion", "intermediate", False, ["shoulders"]),
    ("hammer_curl_dumbbell", "«Молотки» с гантелями стоя", "biceps", ["forearms"], "dumbbell", "armFlexion", "beginner", False, []),
    ("concentration_curl_db", "Концентрированный подъём гантели сидя", "biceps", ["forearms"], "dumbbell", "armFlexion", "beginner", False, []),
    ("spider_curl_db", "Паучьи сгибания с гантелями на наклонной скамье", "biceps", ["forearms"], "dumbbell", "armFlexion", "intermediate", False, []),
    ("cable_curl_straight", "Сгибания рук на нижнем блоке с прямой рукоятью", "biceps", ["forearms"], "cable", "armFlexion", "beginner", False, []),
    ("cable_hammer_curl_rope", "Сгибания рук «молоток» с канатом на нижнем блоке", "biceps", ["forearms"], "cable", "armFlexion", "beginner", False, []),
    ("bayesian_cable_curl", "Байесовские сгибания на бицепс на блоке (рука сзади)", "biceps", ["forearms"], "cable", "armFlexion", "intermediate", False, []),
    ("machine_bicep_curl", "Сгибания рук в тренажёре на бицепс", "biceps", ["forearms"], "machine", "armFlexion", "beginner", False, []),
    ("machine_preacher_curl", "Сгибания на скамье Скотта в тренажёре", "biceps", ["forearms"], "machine", "armFlexion", "beginner", False, []),
    ("pelican_curl_bodyweight", "Подтягивания узким обратным хватом с акцентом на бицепс", "biceps", ["lats", "forearms"], "pullUpBar", "armFlexion", "intermediate", True, ["elbows"]),
    ("band_bicep_curl", "Сгибания рук на бицепс с эспандером", "biceps", ["forearms"], "resistanceBand", "armFlexion", "beginner", False, []),

    # --- TRICEPS (15) ---
    ("close_grip_bench_barbell", "Жим штанги лёжа узким хватом", "triceps", ["chest", "frontDelts"], "barbell", "horizontalPush", "intermediate", True, ["wrists", "elbows"]),
    ("skull_crusher_ez", "Французский жим с EZ-штангой лёжа", "triceps", ["forearms"], "barbell", "armExtension", "intermediate", False, ["elbows"]),
    ("jm_press_barbell", "Жим JM со штангой на трицепс", "triceps", ["chest", "frontDelts"], "barbell", "armExtension", "advanced", True, ["elbows"]),
    ("overhead_db_tricep_ext", "Французский жим с одной гантелью из-за головы", "triceps", [], "dumbbell", "armExtension", "beginner", False, ["elbows", "shoulders"]),
    ("dumbbell_skull_crusher", "Разгибание рук с гантелями лёжа", "triceps", [], "dumbbell", "armExtension", "beginner", False, ["elbows"]),
    ("dumbbell_tricep_kickback", "Отведение руки с гантелью назад в наклоне", "triceps", [], "dumbbell", "armExtension", "beginner", False, []),
    ("cable_tricep_pushdown_rope", "Разгибание рук на верхнем блоке с канатом", "triceps", [], "cable", "armExtension", "beginner", False, []),
    ("cable_tricep_pushdown_bar", "Разгибание рук на верхнем блоке с прямой рукоятью", "triceps", [], "cable", "armExtension", "beginner", False, []),
    ("cable_overhead_tricep_rope", "Разгибания из-за головы с канатом на блоке", "triceps", [], "cable", "armExtension", "beginner", False, []),
    ("single_arm_cable_pushdown", "Разгибание одной рукой на верхнем блоке", "triceps", [], "cable", "armExtension", "beginner", False, []),
    ("dips_tricep_upright", "Отжимания на брусьях в вертикальном положении корпуса", "triceps", ["chest", "frontDelts"], "dipBars", "armExtension", "intermediate", True, ["shoulders", "elbows"]),
    ("machine_tricep_dip", "Жим вниз в тренажёре «имитация брусьев»", "triceps", ["chest", "frontDelts"], "machine", "armExtension", "beginner", True, []),
    ("machine_tricep_extension", "Разгибания рук сидя в тренажёре на трицепс", "triceps", [], "machine", "armExtension", "beginner", False, []),
    ("diamond_push_up", "Алмазные отжимания (узкая постановка рук)", "triceps", ["chest", "frontDelts"], "bodyweight", "horizontalPush", "intermediate", True, ["wrists", "elbows"]),
    ("band_tricep_pushdown", "Разгибания на трицепс с эспандером сверху", "triceps", [], "resistanceBand", "armExtension", "beginner", False, []),

    # --- FOREARMS (10) ---
    ("barbell_wrist_curl", "Сгибания запястий со штангой сидя ладонями вверх", "forearms", [], "barbell", "armFlexion", "beginner", False, ["wrists"]),
    ("barbell_reverse_wrist_curl", "Разгибания запястий со штангой ладонями вниз", "forearms", [], "barbell", "armExtension", "beginner", False, ["wrists"]),
    ("reverse_barbell_curl", "Подъём штанги на бицепс обратным хватом", "forearms", ["biceps"], "barbell", "armFlexion", "beginner", False, ["wrists"]),
    ("dumbbell_wrist_curl", "Сгибания запястий с гантелями на коленях", "forearms", [], "dumbbell", "armFlexion", "beginner", False, ["wrists"]),
    ("zottman_curl_db", "Сгибания Зоттмана с гантелями", "forearms", ["biceps"], "dumbbell", "armFlexion", "intermediate", False, []),
    ("farmers_walk_db", "Прогулка фермера с тяжёлыми гантелями", "forearms", ["core", "upperBack"], "dumbbell", "carry", "beginner", True, []),
    ("dead_hang_bar", "Вис на перекладине на время", "forearms", ["lats", "core"], "pullUpBar", "coreStability", "beginner", False, ["shoulders"]),
    ("cable_wrist_curl", "Сгибания запястий на нижнем блоке", "forearms", [], "cable", "armFlexion", "beginner", False, ["wrists"]),
    ("machine_grip_squeeze", "Сведения кистей в тренажёре для хвата", "forearms", [], "machine", "armFlexion", "beginner", False, []),
    ("band_wrist_extension", "Разгибания запястий с эспандером", "forearms", [], "resistanceBand", "armExtension", "beginner", False, []),

    # --- QUADS (18) ---
    ("back_squat_barbell", "Приседания со штангой на спине", "quads", ["glutes", "core", "hamstrings"], "barbell", "quadDominant", "intermediate", True, ["knees", "lowerBack"]),
    ("front_squat_barbell", "Фронтальные приседания со штангой на груди", "quads", ["glutes", "core", "upperBack"], "barbell", "quadDominant", "advanced", True, ["knees", "wrists"]),
    ("pause_squat_barbell", "Приседания со штангой с паузой внизу", "quads", ["glutes", "core"], "barbell", "quadDominant", "advanced", True, ["knees", "lowerBack"]),
    ("goblet_squat_db", "Гоблет-приседания с гантелью перед грудью", "quads", ["glutes", "core"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("bulgarian_split_squat_db", "Болгарские сплит-приседания с гантелями", "quads", ["glutes", "hamstrings"], "dumbbell", "quadDominant", "intermediate", True, ["knees"]),
    ("walking_lunges_db", "Выпады в движении с гантелями", "quads", ["glutes", "hamstrings"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("reverse_lunge_db", "Выпады назад с гантелями на месте", "quads", ["glutes"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("step_up_dumbbell", "Зашагивания на тумбу с гантелями", "quads", ["glutes"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("leg_press_45", "Жим ногами в тренажёре под углом 45°", "quads", ["glutes", "hamstrings"], "machine", "quadDominant", "beginner", True, ["knees"]),
    ("hack_squat_machine", "Гакк-приседания в тренажёре", "quads", ["glutes"], "machine", "quadDominant", "intermediate", True, ["knees"]),
    ("pendulum_squat_machine", "Маятниковые приседания в тренажёре", "quads", ["glutes"], "machine", "quadDominant", "intermediate", True, ["knees"]),
    ("leg_extension_machine", "Разгибания ног сидя в тренажёре", "quads", [], "machine", "quadDominant", "beginner", False, ["knees"]),
    ("smith_squat_quad", "Приседания в тренажёре Смита со смещением стоп вперёд", "quads", ["glutes"], "machine", "quadDominant", "beginner", True, ["knees"]),
    ("cable_goblet_squat", "Приседания с нижнего блока перед грудью", "quads", ["glutes", "core"], "cable", "quadDominant", "beginner", True, ["knees"]),
    ("sissy_squat_bodyweight", "Сисси-приседания с поддержкой", "quads", [], "bodyweight", "quadDominant", "advanced", False, ["knees"]),
    ("bodyweight_squat", "Классические приседания с собственным весом", "quads", ["glutes"], "bodyweight", "quadDominant", "beginner", True, []),
    ("split_squat_bodyweight", "Статические сплит-приседания без веса", "quads", ["glutes"], "bodyweight", "quadDominant", "beginner", True, []),
    ("band_squat_high_rep", "Приседания с эспандером под стопами", "quads", ["glutes"], "resistanceBand", "quadDominant", "beginner", True, []),

    # --- HAMSTRINGS (15) ---
    ("romanian_deadlift_barbell", "Румынская тяга со штангой", "hamstrings", ["glutes", "upperBack", "core"], "barbell", "hipHinge", "intermediate", True, ["lowerBack"]),
    ("stiff_leg_deadlift_barbell", "Становая тяга на прямых ногах со штангой", "hamstrings", ["glutes", "upperBack"], "barbell", "hipHinge", "intermediate", True, ["lowerBack"]),
    ("conventional_deadlift", "Классическая становая тяга со штангой", "hamstrings", ["glutes", "quads", "upperBack", "core"], "barbell", "hipHinge", "advanced", True, ["lowerBack"]),
    ("good_morning_barbell", "Наклоны со штангой на плечах (Good Morning)", "hamstrings", ["glutes", "core"], "barbell", "hipHinge", "advanced", True, ["lowerBack"]),
    ("romanian_deadlift_db", "Румынская тяга с гантелями", "hamstrings", ["glutes", "upperBack"], "dumbbell", "hipHinge", "beginner", True, ["lowerBack"]),
    ("single_leg_rdl_db", "Румынская тяга на одной ноге с гантелью", "hamstrings", ["glutes", "core"], "dumbbell", "hipHinge", "intermediate", True, []),
    ("seated_leg_curl_machine", "Сгибания ног сидя в тренажёре", "hamstrings", ["calves"], "machine", "hipHinge", "beginner", False, []),
    ("lying_leg_curl_machine", "Сгибания ног лёжа в тренажёре", "hamstrings", ["calves"], "machine", "hipHinge", "beginner", False, []),
    ("standing_leg_curl_machine", "Сгибания одной ноги стоя в тренажёре", "hamstrings", [], "machine", "hipHinge", "beginner", False, []),
    ("back_extension_hamstring", "Гиперэкстензия с акцентом на бицепс бедра", "hamstrings", ["glutes"], "machine", "hipHinge", "beginner", True, ["lowerBack"]),
    ("cable_pull_through_ham", "Тяга нижнего блока между ног (акцент на заднюю поверхность)", "hamstrings", ["glutes"], "cable", "hipHinge", "beginner", True, []),
    ("cable_standing_leg_curl", "Сгибание голени стоя с манжетой на нижнем блоке", "hamstrings", [], "cable", "hipHinge", "beginner", False, []),
    ("nordic_hamstring_eccentric", "Эксцентрические нордические опускания", "hamstrings", ["glutes", "core"], "bodyweight", "hipHinge", "advanced", False, ["knees"]),
    ("glute_ham_bridge_floor", "Скользящие сгибания ног на полу на ягодичном мостике", "hamstrings", ["glutes"], "bodyweight", "hipHinge", "intermediate", False, []),
    ("band_good_morning", "Наклоны вперёд с эспандером", "hamstrings", ["glutes"], "resistanceBand", "hipHinge", "beginner", True, []),

    # --- GLUTES (15) ---
    ("hip_thrust_barbell", "Ягодичный мост со штангой от скамьи", "glutes", ["hamstrings", "quads"], "barbell", "gluteIsolation", "intermediate", True, []),
    ("sumo_deadlift_barbell", "Становая тяга в стиле сумо со штангой", "glutes", ["quads", "hamstrings", "upperBack"], "barbell", "hipHinge", "advanced", True, ["lowerBack"]),
    ("glute_bridge_barbell", "Ягодичный мостик со штангой с пола", "glutes", ["hamstrings"], "barbell", "gluteIsolation", "beginner", True, []),
    ("hip_thrust_dumbbell", "Ягодичный мост с гантелью на тазу", "glutes", ["hamstrings"], "dumbbell", "gluteIsolation", "beginner", True, []),
    ("sumo_squat_dumbbell", "Приседания плие с гантелью между ног", "glutes", ["quads", "hamstrings"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("curtsy_lunge_db", "Реверанс-выпады с гантелями", "glutes", ["quads"], "dumbbell", "quadDominant", "beginner", True, ["knees"]),
    ("hip_thrust_machine", "Ягодичный мост в специализированном тренажёре", "glutes", ["hamstrings"], "machine", "gluteIsolation", "beginner", True, []),
    ("hip_abduction_machine", "Разведение ног сидя в тренажёре", "glutes", [], "machine", "gluteIsolation", "beginner", False, []),
    ("glute_kickback_machine", "Отведение ноги назад в тренажёре на ягодицы", "glutes", ["hamstrings"], "machine", "gluteIsolation", "beginner", False, []),
    ("cable_glute_kickback", "Отведение ноги назад в кроссовере с манжетой", "glutes", ["hamstrings"], "cable", "gluteIsolation", "beginner", False, []),
    ("cable_hip_abduction", "Отведение ноги в сторону на нижнем блоке", "glutes", [], "cable", "gluteIsolation", "beginner", False, []),
    ("cable_pull_through_glute", "Протяжка каната между ног на ягодицы", "glutes", ["hamstrings"], "cable", "hipHinge", "beginner", True, []),
    ("single_leg_glute_bridge", "Ягодичный мостик на одной ноге от пола", "glutes", ["hamstrings", "core"], "bodyweight", "gluteIsolation", "beginner", False, []),
    ("frog_pump_bodyweight", "Ягодичные подъёмы «лягушка»", "glutes", [], "bodyweight", "gluteIsolation", "beginner", False, []),
    ("band_clamshell_side", "Отведение колена лёжа на боку с мини-лентой", "glutes", [], "resistanceBand", "gluteIsolation", "beginner", False, []),

    # --- CALVES (10) ---
    ("standing_calf_raise_machine", "Подъёмы на носки стоя в тренажёре", "calves", [], "machine", "calfRaise", "beginner", False, []),
    ("seated_calf_raise_machine", "Подъёмы на носки сидя в тренажёре", "calves", [], "machine", "calfRaise", "beginner", False, []),
    ("leg_press_calf_raise", "Жим носками в тренажёре для жима ногами", "calves", [], "machine", "calfRaise", "beginner", False, []),
    ("smith_standing_calf_raise", "Подъёмы на носки стоя в тренажёре Смита на подставке", "calves", [], "machine", "calfRaise", "beginner", False, []),
    ("standing_calf_raise_barbell", "Подъёмы на носки со штангой на плечах", "calves", [], "barbell", "calfRaise", "intermediate", False, ["lowerBack"]),
    ("single_leg_calf_raise_db", "Подъёмы на носок одной ноги с гантелью", "calves", [], "dumbbell", "calfRaise", "beginner", False, []),
    ("seated_calf_raise_db", "Подъёмы на носки сидя с гантелями на коленях", "calves", [], "dumbbell", "calfRaise", "beginner", False, []),
    ("donkey_calf_raise_bw", "Подъёмы на носки в наклоне с опорой (осёл)", "calves", [], "bodyweight", "calfRaise", "beginner", False, []),
    ("single_leg_calf_bw", "Подъёмы на носок одной ноги на ступеньке без веса", "calves", [], "bodyweight", "calfRaise", "beginner", False, []),
    ("band_calf_press", "Разгибание голеностопа с эспандером сидя", "calves", [], "resistanceBand", "calfRaise", "beginner", False, []),

    # --- ABS (15) ---
    ("hanging_leg_raise", "Подъёмы ног в висе на перекладине", "abs", ["core", "forearms"], "pullUpBar", "coreFlexion", "intermediate", True, ["shoulders"]),
    ("hanging_knee_raise", "Подъёмы коленей к груди в висе на турнике", "abs", ["core", "forearms"], "pullUpBar", "coreFlexion", "beginner", False, []),
    ("captains_chair_leg_raise", "Подъёмы ног на брусьях с упором на предплечья", "abs", ["core"], "dipBars", "coreFlexion", "beginner", False, []),
    ("cable_crunch_kneeling", "Скручивания на верхнем блоке с канатом на коленях", "abs", ["core"], "cable", "coreFlexion", "beginner", False, []),
    ("cable_woodchop_high_to_low", "Диагональные скручивания «дровосек» на блоке", "abs", ["core"], "cable", "coreFlexion", "intermediate", True, []),
    ("machine_ab_crunch", "Скручивания в тренажёре для пресса", "abs", [], "machine", "coreFlexion", "beginner", False, []),
    ("decline_bench_crunch", "Скручивания на наклонной скамье для пресса", "abs", [], "bodyweight", "coreFlexion", "beginner", False, []),
    ("weighted_decline_crunch", "Скручивания на наклонной скамье с гантелью у груди", "abs", [], "dumbbell", "coreFlexion", "intermediate", False, []),
    ("floor_crunch_classic", "Классические скручивания на полу", "abs", [], "bodyweight", "coreFlexion", "beginner", False, []),
    ("reverse_crunch_floor", "Обратные скручивания лёжа на коврике", "abs", ["core"], "bodyweight", "coreFlexion", "beginner", False, []),
    ("bicycle_crunch", "Скручивания «велосипед»", "abs", ["core"], "bodyweight", "coreFlexion", "beginner", False, []),
    ("dead_bug_bodyweight", "Упражнение «Мёртвый жук»", "abs", ["core"], "bodyweight", "coreStability", "beginner", False, []),
    ("russian_twist_db", "Русские скручивания сидя с гантелью", "abs", ["core"], "dumbbell", "coreFlexion", "intermediate", False, ["lowerBack"]),
    ("barbell_ab_rollout", "Выкаты со штангой на пресс с колен", "abs", ["core", "lats"], "barbell", "coreStability", "intermediate", True, ["lowerBack"]),
    ("band_standing_crunch", "Скручивания стоя с эспандером сверху", "abs", ["core"], "resistanceBand", "coreFlexion", "beginner", False, []),

    # --- CORE (14) ---
    ("plank_forearm", "Классическая планка на предплечьях", "core", ["abs"], "bodyweight", "coreStability", "beginner", False, []),
    ("side_plank_forearm", "Боковая планка на предплечье", "core", ["abs"], "bodyweight", "coreStability", "beginner", False, []),
    ("pallof_press_cable", "Жим Паллофа стоя на блоке (антиротация)", "core", ["abs"], "cable", "coreStability", "beginner", False, []),
    ("pallof_press_band", "Жим Паллофа с эспандером", "core", ["abs"], "resistanceBand", "coreStability", "beginner", False, []),
    ("suitcase_carry_db", "Чемоданная переноска одной гантели", "core", ["forearms", "abs"], "dumbbell", "carry", "beginner", True, []),
    ("suitcase_carry_barbell", "Асимметричная переноска с гантелями разного веса", "core", ["forearms"], "dumbbell", "carry", "intermediate", True, []),
    ("bird_dog_bodyweight", "Упражнение «Птица-собака» в упоре на колени", "core", ["glutes", "abs"], "bodyweight", "coreStability", "beginner", False, []),
    ("hollow_body_hold", "Удержание положения «лодочка» (Hollow Hold)", "core", ["abs"], "bodyweight", "coreStability", "intermediate", False, []),
    ("hyperextension_back", "Гиперэкстензия в римском стуле для разгибателей спины", "core", ["glutes", "hamstrings"], "machine", "hipHinge", "beginner", True, ["lowerBack"]),
    ("weighted_hyperextension", "Гиперэкстензия с гантелью у груди", "core", ["glutes", "hamstrings"], "dumbbell", "hipHinge", "intermediate", True, ["lowerBack"]),
    ("l_sit_dip_bars", "Удержание угла «L-sit» на брусьях", "core", ["abs", "triceps"], "dipBars", "coreStability", "advanced", False, []),
    ("landmine_rotation_bar", "Скручивания со штангой в Лэндмайн стоя", "core", ["abs", "frontDelts"], "barbell", "coreStability", "intermediate", True, ["lowerBack"]),
    ("cable_anti_rotation_chop", "Стабилизационная тяга на блоке в выпаде", "core", ["abs"], "cable", "coreStability", "intermediate", False, []),
    ("superman_hold_bw", "Разгибание корпуса лёжа на животе «Супермен»", "core", ["glutes"], "bodyweight", "coreStability", "beginner", False, []),
]


def build_exercises():
    # Group by (primaryMuscle, movementPattern) and primaryMuscle to build valid alternatives
    by_muscle = {}
    for row in RAW_EXERCISES:
        ex_id, name, primary, secondary, equip, pattern, diff, compound, stress = row
        by_muscle.setdefault(primary, []).append(row)

    exercises = []
    for row in RAW_EXERCISES:
        ex_id, name, primary, secondary, equip, pattern, diff, compound, stress = row
        # Find 3-4 realistic alternatives: prioritize same primary + same pattern, different equipment
        candidates = [c for c in by_muscle[primary] if c[0] != ex_id]
        candidates.sort(key=lambda c: (0 if c[5] == pattern else 1, 0 if c[4] != equip else 1, 0 if c[7] == compound else 1))
        alternatives = [c[0] for c in candidates[:4]]

        exercises.append(
            {
                "id": ex_id,
                "name": name,
                "primaryMuscle": primary,
                "secondaryMuscles": secondary,
                "equipment": equip,
                "movementPattern": pattern,
                "difficulty": diff,
                "isCompound": compound,
                "minWeightIncrementKg": DEFAULT_STEPS[equip],
                "jointStressTags": stress,
                "techniqueSteps": TECHNIQUE_TEMPLATES[pattern],
                "commonMistakes": MISTAKES_TEMPLATES[pattern],
                "safetyNotes": SAFETY_TEMPLATES[pattern],
                "alternativeIds": alternatives,
            }
        )
    return exercises
