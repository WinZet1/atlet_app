import Foundation

struct NutritionTargets {
    let isMinorSafeMode: Bool
    let targetKcal: Double?
    let proteinGrams: Double?
    let fatGrams: Double?
    let carbsGrams: Double?
    let fiberGrams: Double
    let waterMilliliters: Int
    let headlineNote: String
    let detailedGuidance: String
    let teenChecklist: [String]
}

enum NutritionCalculator {
    static func dayKey(for date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func calculateTargets(for profile: UserProfile, showCaloriesForAdult: Bool = true) -> NutritionTargets {
        let waterMl = max(1600, min(4000, Int((profile.weightKg * 33.0 / 50.0).rounded()) * 50))
        let fiber = profile.isMinor ? 26.0 : max(25.0, min(38.0, (profile.weightKg * 0.38).rounded()))

        // Strict Under-18 Safe Mode: no calorie targets, no calorie deficits, no weight-loss plans
        if profile.isMinor {
            return NutritionTargets(
                isMinorSafeMode: true,
                targetKcal: nil,
                proteinGrams: nil,
                fatGrams: nil,
                carbsGrams: nil,
                fiberGrams: fiber,
                waterMilliliters: waterMl,
                headlineNote: "Безопасный режим питания для пользователей младше 18 лет",
                detailedGuidance: "В подростковом возрасте организм активно растёт и восстанавливается. В этом режиме отключены расчёт дефицита калорий, ограничительные диеты и цели снижения веса. При необходимости индивидуальной настройки рациона обратитесь к специалисту по питанию подростков или педиатру.",
                teenChecklist: [
                    "Регулярный завтрак, обед и ужин + 1–2 питательных перекуса",
                    "Достаточный источник белка в каждом основном приёме пищи",
                    "Сложные углеводы (крупы, хлеб, картофель) для энергии на тренировках",
                    "Овощи, фрукты, молочные или обогащённые продукты для роста и кальция",
                    "Вода в течение дня без жёстких ограничений и пропусков еды"
                ]
            )
        }

        // Adult Mifflin-St Jeor calculation
        let genderOffset: Double
        switch profile.gender {
        case .male: genderOffset = 5.0
        case .female: genderOffset = -161.0
        case .notSpecified: genderOffset = -78.0
        }

        let bmr = 10.0 * profile.weightKg + 6.25 * profile.heightCm - 5.0 * Double(profile.age) + genderOffset
        let trainingBonus = Double(max(0, profile.trainingDaysPerWeek - 2)) * 0.03
        let tdee = bmr * (profile.activityLevel.multiplier + trainingBonus)

        let goalDelta: Double
        switch profile.primaryGoal {
        case .hypertrophy:
            goalDelta = 220
        case .strength, .powerbuilding:
            goalDelta = 150
        case .bodyRecomposition:
            goalDelta = -300
        default:
            goalDelta = 0
        }

        let targetKcal = max(1400, ((tdee + goalDelta) / 10.0).rounded() * 10.0)
        let proteinPerKg: Double = (profile.primaryGoal == .hypertrophy || profile.primaryGoal == .bodyRecomposition || profile.primaryGoal == .strength) ? 1.8 : 1.5
        let protein = (profile.weightKg * proteinPerKg).rounded()
        let fat = max((profile.weightKg * 0.75).rounded(), (profile.weightKg * 0.9).rounded())
        let remainingKcal = max(200, targetKcal - (protein * 4.0 + fat * 9.0))
        let carbs = (remainingKcal / 4.0).rounded()

        return NutritionTargets(
            isMinorSafeMode: false,
            targetKcal: showCaloriesForAdult ? targetKcal : nil,
            proteinGrams: protein,
            fatGrams: fat,
            carbsGrams: carbs,
            fiberGrams: fiber,
            waterMilliliters: waterMl,
            headlineNote: "Ориентировочный расчёт по формуле Миффлина — Сан-Жеора (18+)",
            detailedGuidance: "Расчётные значения энергии и БЖУ являются приблизительным ориентиром и зависят от индивидуального обмена веществ, сна и повседневной активности.",
            teenChecklist: []
        )
    }

    static func macrosForGrams(food: FoodProductRecord, grams: Double) -> (kcal: Double, protein: Double, fat: Double, carbs: Double, fiber: Double) {
        let factor = max(0, grams) / 100.0
        return (
            kcal: (food.kcalPer100g * factor * 10).rounded() / 10,
            protein: (food.proteinPer100g * factor * 10).rounded() / 10,
            fat: (food.fatPer100g * factor * 10).rounded() / 10,
            carbs: (food.carbsPer100g * factor * 10).rounded() / 10,
            fiber: (food.fiberPer100g * factor * 10).rounded() / 10
        )
    }
}
