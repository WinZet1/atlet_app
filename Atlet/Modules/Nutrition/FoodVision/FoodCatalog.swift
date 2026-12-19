import Foundation

/// Immutable values are safe to use away from the SwiftData context.
struct FoodSnapshot: Sendable {
    let key: String
    let name: String
    let kcal: Double
    let protein: Double
    let fat: Double
    let carbs: Double
    let fiber: Double
    let serving: Double
    let words: [String]

    init(_ food: FoodProductRecord) {
        key = food.key
        name = food.name
        kcal = food.kcalPer100g
        protein = food.proteinPer100g
        fat = food.fatPer100g
        carbs = food.carbsPer100g
        fiber = food.fiberPer100g
        serving = food.defaultServingGrams
        words = FoodCatalog.words(food.name)
    }

    func component(grams: Double) -> RecognizedFoodComponent {
        RecognizedFoodComponent(
            name: name, foodKey: key, taxonomyId: nil, confidence: 1, grams: grams,
            areaFraction: 1, densityGPerCm3: 1, typicalHeightCm: 1, shapeFactor: 1,
            boundingBoxNormalized: .zero, kcalPer100g: kcal, proteinPer100g: protein,
            fatPer100g: fat, carbsPer100g: carbs, fiberPer100g: fiber, cookingMethod: .ready,
            alternatives: [], confusableWith: []
        )
    }
}

struct FoodCatalog: Sendable {
    let products: [String: FoodSnapshot]
    let dishes: [String: FoodTaxonomyClass]

    init(foods: [FoodProductRecord], taxonomy: [FoodTaxonomyClass] = FoodVisionEngine.loadTaxonomy()) {
        products = Dictionary(foods.map { ($0.key, FoodSnapshot($0)) }, uniquingKeysWith: { first, _ in first })
        dishes = Dictionary(taxonomy.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func ingredientList(for id: String, grams: Double) -> [RecognizedFoodComponent] {
        guard let dish = dishes[id] else { return [] }
        if let key = dish.foodId, let food = products[key] {
            return [food.component(grams: grams)]
        }
        guard let ingredients = dish.components, !ingredients.isEmpty else { return [] }
        let components = ingredients.compactMap { ingredient -> RecognizedFoodComponent? in
            guard ingredient.share.isFinite, ingredient.share > 0,
                  let food = products[ingredient.foodId] else { return nil }
            var row = food.component(grams: ingredient.share)
            row.cookingMethod = CookingMethod(rawValue: ingredient.cookingState ?? "") ?? .ready
            return row
        }
        guard components.count == ingredients.count else { return [] }
        return FoodVisionEngine.rescale(components, to: grams)
    }

    /// A composite dish has no single product key. Compute its nutrition from all shares.
    func dish(_ id: String, grams: Double, alternatives: [String] = [], score: Double = 1) -> RecognizedFoodComponent? {
        guard let item = dishes[id] else { return nil }
        let portions: [(FoodSnapshot, Double)]
        if let key = item.foodId, let single = products[key] {
            portions = [(single, 1)]
        } else if let ingredients = item.components, !ingredients.isEmpty {
            portions = ingredients.compactMap { part in
                guard part.share.isFinite, part.share > 0, let food = products[part.foodId] else { return nil }
                return (food, part.share)
            }
            guard portions.count == ingredients.count else { return nil }
        } else {
            return nil
        }
        let total = portions.reduce(0.0) { $0 + $1.1 }
        func weighted(_ field: KeyPath<FoodSnapshot, Double>) -> Double {
            portions.reduce(0.0) { $0 + $1.0[keyPath: field] * $1.1 } / total
        }
        var seen: Set<String> = [id]
        let candidates = (alternatives + (item.confusableWith ?? [])).filter {
            dishes[$0] != nil && seen.insert($0).inserted
        }
        return RecognizedFoodComponent(
            name: item.nameRu, foodKey: item.foodId, taxonomyId: item.id, confidence: score,
            grams: grams, areaFraction: 1, densityGPerCm3: item.densityGPerCm3,
            typicalHeightCm: item.typicalHeightCm, shapeFactor: item.shapeFactor,
            boundingBoxNormalized: .zero, kcalPer100g: weighted(\.kcal),
            proteinPer100g: weighted(\.protein), fatPer100g: weighted(\.fat),
            carbsPer100g: weighted(\.carbs), fiberPer100g: weighted(\.fiber),
            cookingMethod: CookingMethod(rawValue: item.cookingState ?? "") ?? .ready,
            alternatives: Array(candidates.prefix(5)), confusableWith: item.confusableWith ?? []
        )
    }

    func restored(_ memory: PersonalFoodMemoryItem, grams: Double) -> [RecognizedFoodComponent] {
        let rows = memory.components.compactMap { saved -> RecognizedFoodComponent? in
            guard saved.proportion.isFinite, saved.proportion > 0 else { return nil }
            var row = saved.taxonomyId.flatMap { dish($0, grams: saved.proportion) }
                ?? saved.foodKey.flatMap { products[$0]?.component(grams: saved.proportion) }
            row?.cookingMethod = CookingMethod(rawValue: saved.cookingMethod) ?? .ready
            return row
        }
        guard rows.count == memory.components.count else { return [] }
        return FoodVisionEngine.rescale(rows, to: grams)
    }

    static func words(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init).filter { $0.count >= 3 }
    }

    /// A match needs a product word. A generic qualifier like "варёный" is insufficient.
    func lookup(_ name: String) -> FoodSnapshot? {
        let tokens = Self.words(name)
        let qualifiers = ["свеж", "готов", "обезж", "запеч", "жарен", "отвар", "варен", "сырой",
                          "тушен", "вес", "масса", "сух", "ложк", "штук", "грамм", "порци"]
        let nouns = tokens.filter { word in !qualifiers.contains(where: { word.hasPrefix($0) }) }
        guard !nouns.isEmpty else { return nil }

        func matches(_ lhs: String, _ rhs: String) -> Bool {
            if lhs == rhs { return true }
            let n = min(lhs.count, rhs.count)
            guard n >= 4 else { return false }
            let common = max(4, n - 2)
            return lhs.prefix(common) == rhs.prefix(common)
        }

        var best: FoodSnapshot?
        var highest = 0
        let compactName = name.lowercased().replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")
        let fatPercent = compactName.range(of: #"\d+(?:\.\d+)?%"#, options: .regularExpression).map { String(compactName[$0]) }
        let rawRequested = tokens.contains { $0.hasPrefix("сырой") || $0.hasPrefix("сырого") || $0.hasPrefix("сух") }
        for candidate in products.values {
            let matched = nouns.filter { word in candidate.words.contains { matches(word, $0) } }
            guard !matched.isEmpty else { continue }
            var score = matched.count * 12
            if let first = candidate.words.first, matched.contains(where: { matches($0, first) }) { score += 5 }
            for token in tokens where candidate.words.contains(token) { score += 3 }
            if candidate.words == tokens { score += 20 }
            if let fatPercent, candidate.name.replacingOccurrences(of: " ", with: "").contains(fatPercent) { score += 18 }
            if candidate.key.hasSuffix("_cooked") { score += rawRequested ? -10 : 4 }
            if candidate.key.hasSuffix("_raw") || candidate.key.hasSuffix("_dry") { score += rawRequested ? 8 : -2 }
            if score > highest || (score == highest && candidate.key < (best?.key ?? "")) {
                highest = score
                best = candidate
            }
        }
        return best
    }
}
