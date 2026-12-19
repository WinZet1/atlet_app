import Foundation
import SwiftData

/// Edits are applied to identified rows. A sheet may outlive the row it was opened from.
extension FoodAnalysisResult {
    mutating func setWeight(_ grams: Double) {
        guard !components.isEmpty else { totalGrams = grams; return }
        let scaled = FoodVisionEngine.rescale(components, to: grams)
        guard scaled.count == components.count else { return }
        components = scaled
        totalGrams = totalWeight
    }

    mutating func change(_ id: UUID, to replacements: [RecognizedFoodComponent]) {
        guard let index = components.firstIndex(where: { $0.id == id }) else { return }
        components.replaceSubrange(index...index, with: replacements)
        refreshTitle()
    }

    mutating func add(_ component: RecognizedFoodComponent) {
        components.append(component)
        refreshTitle()
    }

    private mutating func refreshTitle() {
        totalGrams = totalWeight
        dishTitle = components.prefix(3).map(\.name).joined(separator: " + ")
        matchedFromPersonalMemory = false
        clarifyingQuestions = []
        uncertaintyNote = "Проверьте состав и массу перед сохранением."
    }

    var memoryComponents: [PersonalFoodMemoryComponent] {
        let mass = totalWeight
        guard canLog, mass > 0 else { return [] }
        return components.map {
            PersonalFoodMemoryComponent(name: $0.name, foodKey: $0.foodKey, proportion: $0.grams / mass,
                                        cookingMethod: $0.cookingMethod.rawValue, taxonomyId: $0.taxonomyId)
        }
    }

    @MainActor
    func makeEntries(dayKey: String, slot: MealSlot) -> [NutritionEntryRecord] {
        guard canLog else { return [] }
        return components.map { component in
            let row = NutritionEntryRecord()
            row.dateDayKey = dayKey
            row.mealSlot = slot
            row.itemName = component.name
            row.foodKey = component.foodKey
            row.grams = component.grams
            row.servings = component.grams / 100
            row.kcal = component.kcal
            row.protein = component.protein
            row.fat = component.fat
            row.carbs = component.carbs
            row.fiber = component.fiber
            return row
        }
    }
}

struct LabelDraft: Equatable {
    var name = ""
    var kcal = ""
    var protein = ""
    var fat = ""
    var carbs = ""
    var fiber = ""
    var reference = "100"
    var portion = "100"
    var rawText = ""

    init(_ ocr: LabelOCRResult) {
        name = ocr.productTitleGuess
        kcal = Self.number(ocr.kcalPer100g)
        protein = Self.number(ocr.proteinPer100g)
        fat = Self.number(ocr.fatPer100g)
        carbs = Self.number(ocr.carbsPer100g)
        fiber = Self.number(ocr.fiberPer100g)
        reference = Self.number(ocr.referenceGrams ?? 100)
        portion = Self.number(ocr.netWeightGrams ?? ocr.referenceGrams ?? 100)
        rawText = ocr.rawText
    }

    static func number(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        return value.formatted(.number.locale(Locale(identifier: "ru_RU")).grouping(.never).precision(.fractionLength(0...2)))
    }

    static func decimal(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(clean), value.isFinite, value >= 0 else { return nil }
        return value
    }

    var values: (base: Double, amount: Double, energy: Double, p: Double, f: Double, c: Double, fiber: Double)? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let base = Self.decimal(reference), (1...10000).contains(base),
              let amount = Self.decimal(portion), (0.1...10000).contains(amount),
              let p = Self.decimal(protein), let f = Self.decimal(fat), let c = Self.decimal(carbs),
              let fiberValue = Self.decimal(fiber.isEmpty ? "0" : fiber),
              p + f + c <= base * 1.03, fiberValue <= base,
              let energy = kcal.isEmpty ? Optional((p + c) * 4 + f * 9) : Self.decimal(kcal),
              energy <= base * 9.5, energy > 0 || p + f + c == 0 else { return nil }
        return (base, amount, energy, p, f, c, fiberValue)
    }

    @MainActor
    func entry(dayKey: String, slot: MealSlot) -> NutritionEntryRecord? {
        guard let v = values else { return nil }
        func scaled(_ n: Double) -> Double { (n * v.amount / v.base * 10).rounded() / 10 }
        let row = NutritionEntryRecord()
        row.itemName = String(name.prefix(100))
        row.mealSlot = slot
        row.dateDayKey = dayKey
        row.grams = v.amount
        row.servings = v.amount / v.base
        row.kcal = scaled(v.energy)
        row.protein = scaled(v.p)
        row.fat = scaled(v.f)
        row.carbs = scaled(v.c)
        row.fiber = scaled(v.fiber)
        return row
    }
}
