import CoreGraphics
import Foundation

enum CookingMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case raw
    case boiled
    case steamed
    case baked
    case grilled
    case fried
    case stewed
    case ready

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .raw: return "Свежий / сырой"
        case .boiled: return "Варёный"
        case .steamed: return "На пару"
        case .baked: return "Запечённый"
        case .grilled: return "На гриле"
        case .fried: return "Жареный"
        case .stewed: return "Тушёный"
        case .ready: return "Готовый"
        }
    }

}

struct FoodTaxonomyComponent: Codable, Hashable, Sendable {
    let foodId: String
    let nameRu: String
    let share: Double
    let cookingState: String?
}

struct FoodTaxonomyClass: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let nameRu: String
    let category: String
    let prompts: [String]
    let densityGPerCm3: Double
    let typicalHeightCm: Double
    let shapeFactor: Double
    let cookingState: String?
    let foodId: String?
    let components: [FoodTaxonomyComponent]?
    let confusableWith: [String]?
    let clarifyHidden: [String]?
    let mealRole: String?
}

struct FoodTaxonomyDocument: Codable, Sendable {
    let version: Int?
    let count: Int?
    let classes: [FoodTaxonomyClass]
}

struct RecognizedFoodComponent: Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var foodKey: String?
    var taxonomyId: String?
    var confidence: Double
    var grams: Double
    var areaFraction: Double
    var densityGPerCm3: Double
    var typicalHeightCm: Double
    var shapeFactor: Double
    var boundingBoxNormalized: CGRect // normalized (0...1) origin top-left
    var kcalPer100g: Double
    var proteinPer100g: Double
    var fatPer100g: Double
    var carbsPer100g: Double
    var fiberPer100g: Double
    var cookingMethod: CookingMethod
    var alternatives: [String]
    var confusableWith: [String]
    var isOilOrSauce: Bool = false

    // Composition already refers to the prepared food. Oil is a separate, editable item.
    var kcal: Double { (kcalPer100g * grams / 100.0 * 10).rounded() / 10 }
    var protein: Double { (proteinPer100g * grams / 100.0 * 10).rounded() / 10 }
    var fat: Double { (fatPer100g * grams / 100.0 * 10).rounded() / 10 }
    var carbs: Double { (carbsPer100g * grams / 100.0 * 10).rounded() / 10 }
    var fiber: Double { (fiberPer100g * grams / 100.0 * 10).rounded() / 10 }
}

struct FoodAnalysisResult: Sendable {
    var dishTitle: String
    var components: [RecognizedFoodComponent]
    var totalGrams: Double
    var imageQualityNote: String?
    var uncertaintyNote: String
    var clarifyingQuestions: [String]
    var modeUsed: FoodVisionMode
    var matchedFromPersonalMemory: Bool
    var featurePrintData: Data?
    var colorSignature: [Float]
    var suggestedIDs: [String] = []
    var isPackage = false
    var totalWeight: Double { components.reduce(0) { $0 + $1.grams } }
    var canLog: Bool {
        !components.isEmpty && components.allSatisfy {
            ($0.foodKey != nil || $0.taxonomyId != nil) && $0.grams.isFinite && (0.1...10000).contains($0.grams)
        }
    }

    var totalKcal: Double { components.reduce(0) { $0 + $1.kcal } }
    var totalProtein: Double { components.reduce(0) { $0 + $1.protein } }
    var totalFat: Double { components.reduce(0) { $0 + $1.fat } }
    var totalCarbs: Double { components.reduce(0) { $0 + $1.carbs } }
    var totalFiber: Double { components.reduce(0) { $0 + $1.fiber } }
}

struct LabelOCRResult: Equatable, Sendable {
    var kcalPer100g: Double? = nil
    var proteinPer100g: Double? = nil
    var fatPer100g: Double? = nil
    var carbsPer100g: Double? = nil
    var fiberPer100g: Double? = nil
    var netWeightGrams: Double? = nil
    var productTitleGuess: String
    var rawText: String
    var referenceGrams: Double? = nil

    var hasMacros: Bool {
        kcalPer100g != nil || proteinPer100g != nil || fatPer100g != nil || carbsPer100g != nil
    }
}
