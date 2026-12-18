import Foundation

enum GenderOption: String, Codable, CaseIterable, Identifiable {
    case notSpecified
    case male
    case female

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .notSpecified: return "Не указывать"
        case .male: return "Мужской"
        case .female: return "Женский"
        }
    }
}

enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case chest
    case lats
    case upperBack
    case frontDelts
    case sideDelts
    case rearDelts
    case biceps
    case triceps
    case forearms
    case quads
    case hamstrings
    case glutes
    case calves
    case abs
    case core

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chest: return "Грудные мышцы"
        case .lats: return "Широчайшие мышцы спины"
        case .upperBack: return "Верхняя часть спины"
        case .frontDelts: return "Передние дельты"
        case .sideDelts: return "Средние дельты"
        case .rearDelts: return "Задние дельты"
        case .biceps: return "Бицепс"
        case .triceps: return "Трицепс"
        case .forearms: return "Предплечья"
        case .quads: return "Квадрицепс"
        case .hamstrings: return "Бицепс бедра"
        case .glutes: return "Ягодичные мышцы"
        case .calves: return "Икроножные мышцы"
        case .abs: return "Мышцы живота"
        case .core: return "Мышцы кора"
        }
    }

    var shortName: String {
        switch self {
        case .chest: return "Грудь"
        case .lats: return "Широчайшие"
        case .upperBack: return "Верх спины"
        case .frontDelts: return "Передн. дельты"
        case .sideDelts: return "Средн. дельты"
        case .rearDelts: return "Задн. дельты"
        case .biceps: return "Бицепс"
        case .triceps: return "Трицепс"
        case .forearms: return "Предплечья"
        case .quads: return "Квадрицепс"
        case .hamstrings: return "Бицепс бедра"
        case .glutes: return "Ягодицы"
        case .calves: return "Икры"
        case .abs: return "Пресс"
        case .core: return "Кор"
        }
    }

    var isLargeGroup: Bool {
        switch self {
        case .chest, .lats, .upperBack, .quads, .hamstrings, .glutes:
            return true
        default:
            return false
        }
    }
}

enum Equipment: String, Codable, CaseIterable, Identifiable {
    case barbell
    case dumbbell
    case machine
    case cable
    case pullUpBar
    case dipBars
    case bodyweight
    case resistanceBand

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .barbell: return "Штанга"
        case .dumbbell: return "Гантели"
        case .machine: return "Тренажёры"
        case .cable: return "Блочные тренажёры"
        case .pullUpBar: return "Турник"
        case .dipBars: return "Брусья"
        case .bodyweight: return "Собственный вес"
        case .resistanceBand: return "Эспандеры"
        }
    }

    var systemImage: String {
        switch self {
        case .barbell: return "dumbbell.fill"
        case .dumbbell: return "dumbbell"
        case .machine: return "gearshape.2.fill"
        case .cable: return "arrow.up.and.down.circle.fill"
        case .pullUpBar: return "figure.strengthtraining.traditional"
        case .dipBars: return "figure.gymnastics"
        case .bodyweight: return "figure.core.training"
        case .resistanceBand: return "infinity"
        }
    }

    var defaultIncrementKg: Double {
        switch self {
        case .barbell, .cable, .pullUpBar, .dipBars: return 2.5
        case .dumbbell: return 2.0
        case .machine: return 5.0
        case .bodyweight, .resistanceBand: return 0.0
        }
    }
}

enum MovementPattern: String, Codable, CaseIterable, Identifiable {
    case horizontalPush
    case verticalPush
    case horizontalPull
    case verticalPull
    case quadDominant
    case hipHinge
    case armFlexion
    case armExtension
    case shoulderIsolation
    case calfRaise
    case coreFlexion
    case coreStability
    case gluteIsolation
    case carry

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .horizontalPush: return "Горизонтальный жим"
        case .verticalPush: return "Вертикальный жим"
        case .horizontalPull: return "Горизонтальная тяга"
        case .verticalPull: return "Вертикальная тяга"
        case .quadDominant: return "Коленно-доминантное (присед/жим)"
        case .hipHinge: return "Тазово-доминантное (тяга)"
        case .armFlexion: return "Сгибание рук"
        case .armExtension: return "Разгибание рук"
        case .shoulderIsolation: return "Изоляция дельт"
        case .calfRaise: return "Подъём на носки"
        case .coreFlexion: return "Сгибание корпуса"
        case .coreStability: return "Стабилизация кора"
        case .gluteIsolation: return "Изоляция ягодичных"
        case .carry: return "Переноска веса"
        }
    }
}

enum ExperienceLevel: String, Codable, CaseIterable, Identifiable {
    case beginner
    case intermediate
    case advanced

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .beginner: return "Новичок"
        case .intermediate: return "Средний"
        case .advanced: return "Продвинутый"
        }
    }

    var descriptionText: String {
        switch self {
        case .beginner: return "Менее 6 месяцев регулярных силовых тренировок"
        case .intermediate: return "От 6 месяцев до 2 лет системного тренинга"
        case .advanced: return "Более 2 лет опыта и стабильной техники"
        }
    }

    var rank: Int {
        switch self {
        case .beginner: return 0
        case .intermediate: return 1
        case .advanced: return 2
        }
    }
}

enum TrainingGoal: String, Codable, CaseIterable, Identifiable {
    case hypertrophy
    case strength
    case generalFitness
    case maintenance
    case endurance
    case returnAfterBreak
    case bodyRecomposition
    case powerbuilding

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hypertrophy: return "Набор мышечной массы"
        case .strength: return "Увеличение силовых показателей"
        case .generalFitness: return "Улучшение общей физической подготовки"
        case .maintenance: return "Поддержание спортивной формы"
        case .endurance: return "Улучшение выносливости"
        case .returnAfterBreak: return "Возвращение к тренировкам после перерыва"
        case .bodyRecomposition: return "Изменение состава тела (18+)"
        case .powerbuilding: return "Сила + гипертрофия"
        }
    }

    static func availableGoals(forAge age: Int) -> [TrainingGoal] {
        if age < 18 {
            return [.hypertrophy, .strength, .generalFitness, .maintenance, .endurance, .returnAfterBreak]
        }
        return [.hypertrophy, .strength, .generalFitness, .maintenance, .endurance, .returnAfterBreak, .bodyRecomposition]
    }
}

enum SplitType: String, Codable, CaseIterable, Identifiable {
    case fullBody
    case upperLower
    case pushPullLegs
    case broSplit
    case strengthFocus
    case hypertrophyFocus
    case combined
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fullBody: return "Full Body (всё тело)"
        case .upperLower: return "Upper / Lower (Верх / Низ)"
        case .pushPullLegs: return "Push / Pull / Legs"
        case .broSplit: return "Классический сплит по мышцам"
        case .strengthFocus: return "Силовая программа"
        case .hypertrophyFocus: return "Программа на гипертрофию"
        case .combined: return "Комбинированная программа"
        case .custom: return "Индивидуальная программа"
        }
    }
}

enum PeriodizationType: String, Codable, CaseIterable, Identifiable {
    case linear
    case undulating
    case block
    case strengthCycle
    case hypertrophyCycle
    case deload

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .linear: return "Линейная периодизация"
        case .undulating: return "Волнообразная периодизация"
        case .block: return "Блочная периодизация"
        case .strengthCycle: return "Силовой цикл"
        case .hypertrophyCycle: return "Цикл гипертрофии"
        case .deload: return "Разгрузочная неделя"
        }
    }
}

enum ProgressionMode: String, Codable, CaseIterable, Identifiable {
    case doubleProgression
    case linearWeight
    case conservativeRIR
    case customStep

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .doubleProgression: return "Двойная прогрессия (повторы → вес)"
        case .linearWeight: return "Линейное добавление веса"
        case .conservativeRIR: return "Щадящая по запасу повторений (RIR)"
        case .customStep: return "Свой шаг изменения веса"
        }
    }
}

enum RecoveryLevel: String, Codable, CaseIterable, Identifiable {
    case low
    case normal
    case high

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .low: return "Пониженное (много стресса / мало сна)"
        case .normal: return "Нормальное"
        case .high: return "Высокое (отличный сон и режим)"
        }
    }
}

enum ActivityLevel: String, Codable, CaseIterable, Identifiable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sedentary: return "Сидячий образ жизни + тренировки"
        case .light: return "Умеренная бытовая активность"
        case .moderate: return "Средняя активность (7–10 тыс. шагов)"
        case .active: return "Высокая активность (10+ тыс. шагов)"
        case .veryActive: return "Очень высокая физическая нагрузка"
        }
    }

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.32
        case .light: return 1.45
        case .moderate: return 1.55
        case .active: return 1.68
        case .veryActive: return 1.80
        }
    }
}

enum InjuryLimitation: String, Codable, CaseIterable, Identifiable {
    case lowerBack
    case shoulders
    case knees
    case wrists
    case elbows

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lowerBack: return "Ограничения по пояснице"
        case .shoulders: return "Ограничения по плечевым суставам"
        case .knees: return "Ограничения по коленным суставам"
        case .wrists: return "Дискомфорт в запястьях"
        case .elbows: return "Дискомфорт в локтевых суставах"
        }
    }
}

enum DayOfWeek: String, Codable, CaseIterable, Identifiable {
    case mon, tue, wed, thu, fri, sat, sun

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .mon: return "Пн"
        case .tue: return "Вт"
        case .wed: return "Ср"
        case .thu: return "Чт"
        case .fri: return "Пт"
        case .sat: return "Сб"
        case .sun: return "Вс"
        }
    }

    var fullName: String {
        switch self {
        case .mon: return "Понедельник"
        case .tue: return "Вторник"
        case .wed: return "Среда"
        case .thu: return "Четверг"
        case .fri: return "Пятница"
        case .sat: return "Суббота"
        case .sun: return "Воскресенье"
        }
    }

    var calendarWeekday: Int {
        switch self {
        case .sun: return 1
        case .mon: return 2
        case .tue: return 3
        case .wed: return 4
        case .thu: return 5
        case .fri: return 6
        case .sat: return 7
        }
    }
}

enum SetType: String, Codable, CaseIterable, Identifiable {
    case warmup
    case working
    case dropSet

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .warmup: return "Разминка"
        case .working: return "Рабочий"
        case .dropSet: return "Дроп-сет"
        }
    }

    var shortBadge: String {
        switch self {
        case .warmup: return "Р"
        case .working: return ""
        case .dropSet: return "Д"
        }
    }
}

enum MealSlot: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "Завтрак"
        case .lunch: return "Обед"
        case .dinner: return "Ужин"
        case .snack: return "Перекус"
        }
    }

    var systemImage: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.stars.fill"
        case .snack: return "leaf.fill"
        }
    }
}

enum RecipeCategory: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack
    case meat
    case fishSeafood
    case salad
    case soup
    case pasta
    case sideDish
    case bakery
    case dessert
    case asian
    case european
    case russian
    case highProtein
    case homeStyle
    case fastFood
    case drinks
    case quickBudget
    case simple
    case budget
    case mealPrep
    case meatless
    case smoothie

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "Завтраки"
        case .lunch: return "Обеды"
        case .dinner: return "Ужины"
        case .snack: return "Перекусы"
        case .meat: return "Мясные блюда"
        case .fishSeafood: return "Рыба и морепродукты"
        case .salad: return "Салаты"
        case .soup: return "Супы"
        case .pasta: return "Паста"
        case .sideDish: return "Гарниры"
        case .bakery: return "Выпечка"
        case .dessert: return "Десерты"
        case .asian: return "Азиатская кухня"
        case .european: return "Европейская кухня"
        case .russian: return "Русская кухня"
        case .highProtein: return "Высокий белок"
        case .homeStyle: return "Домашняя еда"
        case .fastFood: return "Фастфуд"
        case .drinks: return "Напитки и коктейли"
        case .quickBudget: return "Быстрые и бюджетные"
        case .simple: return "Простые"
        case .budget: return "Бюджетные"
        case .mealPrep: return "Заранее (Meal Prep)"
        case .meatless: return "Без мяса"
        case .smoothie: return "Смузи и коктейли"
        }
    }
}

enum Allergen: String, Codable, CaseIterable, Identifiable {
    case dairy
    case eggs
    case gluten
    case fish
    case shellfish
    case peanuts
    case treeNuts
    case soy
    case sesame

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dairy: return "Молочные продукты"
        case .eggs: return "Яйца"
        case .gluten: return "Глютен"
        case .fish: return "Рыба"
        case .shellfish: return "Морепродукты"
        case .peanuts: return "Арахис"
        case .treeNuts: return "Орехи"
        case .soy: return "Соя"
        case .sesame: return "Кунжут"
        }
    }
}

enum DietaryPreference: String, Codable, CaseIterable, Identifiable {
    case balanced
    case vegetarian
    case vegan
    case glutenFree
    case lactoseFree
    case highProtein

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .balanced: return "Сбалансированное"
        case .vegetarian: return "Вегетарианское"
        case .vegan: return "Веганское"
        case .glutenFree: return "Без глютена"
        case .lactoseFree: return "Без лактозы"
        case .highProtein: return "Повышенный белок"
        }
    }
}

enum BudgetTier: String, Codable, CaseIterable, Identifiable {
    case budget
    case standard
    case premium

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .budget: return "Бюджетный"
        case .standard: return "Стандартный"
        case .premium: return "Расширенный"
        }
    }

    var rank: Int {
        switch self {
        case .budget: return 0
        case .standard: return 1
        case .premium: return 2
        }
    }
}

enum ProgramSourceType: String, Codable {
    case builtIn
    case generated
    case custom
}

enum PersonalRecordType: String, Codable {
    case maxWeight
    case estimated1RM
    case maxVolumeSet

    var displayName: String {
        switch self {
        case .maxWeight: return "Макс. вес"
        case .estimated1RM: return "Расчётный 1ПМ"
        case .maxVolumeSet: return "Тоннаж подхода"
        }
    }
}
