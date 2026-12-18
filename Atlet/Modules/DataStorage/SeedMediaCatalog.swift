import Foundation

struct RecipeRichMetadata: Hashable {
    let description: String
    let prepMinutes: Int
    let cookMinutes: Int
    let difficulty: String
    let equipment: [String]
    let storageAdvice: String
    let totalWeightGrams: Double
    let kcalPer100g: Double
    let proteinPer100g: Double
    let fatPer100g: Double
    let carbsPer100g: Double
    let fiberPer100g: Double
    let nutritionSource: String
    let dishImage: String?

    var difficultyDisplayName: String {
        switch difficulty.lowercased() {
        case "easy": return "Лёгкий"
        case "medium": return "Средний"
        case "hard": return "Сложный"
        default: return difficulty.capitalized
        }
    }
}

@MainActor
final class SeedMediaCatalog {
    static let shared = SeedMediaCatalog()

    private var exerciseStartMap: [String: String] = [:]
    private var exerciseEndMap: [String: String] = [:]
    private var programCoverMap: [String: String] = [:]
    private var recipeMetaMap: [String: RecipeRichMetadata] = [:]
    private var isLoaded = false

    private init() {}

    func preloadIfNeeded(bundle: Bundle = .main) {
        guard !isLoaded else { return }
        let exercises: [SeedExerciseDTO] = SeedDataLoader.shared.decodeSeedArray("exercises", bundle: bundle)
        for ex in exercises {
            if let s = ex.startImage, !s.isEmpty { exerciseStartMap[ex.id] = s }
            if let e = ex.endImage, !e.isEmpty { exerciseEndMap[ex.id] = e }
        }

        let programs: [SeedProgramDTO] = SeedDataLoader.shared.decodeSeedArray("programs", bundle: bundle)
        for prog in programs {
            if let cover = prog.coverImage, !cover.isEmpty {
                programCoverMap[prog.id] = cover
            }
        }

        let recipes: [SeedRecipeDTO] = SeedDataLoader.shared.decodeSeedArray("recipes", bundle: bundle)
        for rec in recipes {
            recipeMetaMap[rec.id] = RecipeRichMetadata(
                description: rec.description ?? "",
                prepMinutes: rec.prepMinutes ?? rec.prepTimeMinutes,
                cookMinutes: rec.cookMinutes ?? 0,
                difficulty: rec.difficulty ?? "easy",
                equipment: rec.equipment ?? [],
                storageAdvice: rec.storageAdvice ?? "Хранить в герметичном контейнере в холодильнике до 48 часов.",
                totalWeightGrams: rec.totalWeightGrams ?? 0,
                kcalPer100g: rec.kcalPer100g ?? 0,
                proteinPer100g: rec.proteinPer100g ?? 0,
                fatPer100g: rec.fatPer100g ?? 0,
                carbsPer100g: rec.carbsPer100g ?? 0,
                fiberPer100g: rec.fiberPer100g ?? 0,
                nutritionSource: rec.nutritionSource ?? "Расчёт по базе продуктов РФ / USDA",
                dishImage: rec.dishImage
            )
        }

        isLoaded = true
    }

    func exerciseMedia(forKey key: String) -> (start: String?, end: String?) {
        if !isLoaded { preloadIfNeeded() }
        return (exerciseStartMap[key], exerciseEndMap[key])
    }

    func programCover(forKey key: String) -> String? {
        if !isLoaded { preloadIfNeeded() }
        return programCoverMap[key]
    }

    func programCover(for program: WorkoutProgramRecord) -> String? {
        if !isLoaded { preloadIfNeeded() }
        if let direct = programCoverMap[program.key] {
            return direct
        }
        switch program.splitType {
        case .fullBody: return "./media/programs/cover_fullbody.jpg"
        case .upperLower: return "./media/programs/cover_upper_lower.jpg"
        case .pushPullLegs: return "./media/programs/cover_ppl.jpg"
        case .strengthFocus: return "./media/programs/cover_strength.jpg"
        case .hypertrophyFocus: return "./media/programs/cover_hypertrophy.jpg"
        case .broSplit: return "./media/programs/cover_split_3d.jpg"
        case .combined, .custom:
            if program.goal == .returnAfterBreak {
                return "./media/programs/cover_return_after_break.jpg"
            }
            if program.requiredEquipment == [.dumbbell] {
                return "./media/programs/cover_dumbbell_only.jpg"
            }
            return "./media/programs/cover_fullbody.jpg"
        }
    }

    func recipeMeta(forKey key: String) -> RecipeRichMetadata? {
        if !isLoaded { preloadIfNeeded() }
        return recipeMetaMap[key]
    }

    func dishImage(forKey key: String) -> String? {
        if !isLoaded { preloadIfNeeded() }
        return recipeMetaMap[key]?.dishImage
    }
}
