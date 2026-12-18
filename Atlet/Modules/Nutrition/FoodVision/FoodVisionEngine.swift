import CoreImage
import Foundation
import UIKit
@preconcurrency import Vision

enum FoodVisionEngine {

    private struct VisionLabelScore: Sendable {
        let id: String
        let conf: Double
    }

    private struct FoodNutritionSnapshot: Sendable {
        let key: String
        let name: String
        let kcalPer100g: Double
        let proteinPer100g: Double
        let fatPer100g: Double
        let carbsPer100g: Double
        let fiberPer100g: Double
    }

    // MARK: - Taxonomy Loading (Cached)

    private static var cachedTaxonomy: [FoodTaxonomyClass]?
    private static let taxLock = NSLock()

    static func loadTaxonomy(bundle: Bundle = .main) -> [FoodTaxonomyClass] {
        taxLock.lock()
        if let cachedTaxonomy {
            taxLock.unlock()
            return cachedTaxonomy
        }
        taxLock.unlock()

        let url = bundle.url(forResource: "food_taxonomy", withExtension: "json", subdirectory: "SeedData")
            ?? bundle.url(forResource: "food_taxonomy", withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let doc = try? JSONDecoder().decode(FoodTaxonomyDocument.self, from: data) else {
            return []
        }

        taxLock.lock()
        cachedTaxonomy = doc.classes
        taxLock.unlock()
        return doc.classes
    }

    // MARK: - Density & Volume-Weighted Mass Distribution

    static func distributeMass(components: [RecognizedFoodComponent], totalGrams: Double) -> [RecognizedFoodComponent] {
        let clampedTotal = max(10.0, totalGrams)
        guard !components.isEmpty else { return [] }

        var result = components
        let rawScores = result.map { comp -> Double in
            let area = max(0.05, comp.areaFraction)
            let density = max(0.25, comp.densityGPerCm3)
            let height = max(0.8, comp.typicalHeightCm)
            let shape = max(0.4, comp.shapeFactor)
            return area * density * height * shape
        }

        let scoreSum = max(0.0001, rawScores.reduce(0, +))
        var assignedSum = 0.0
        for idx in result.indices {
            if idx == result.count - 1 {
                result[idx].grams = max(5.0, (clampedTotal - assignedSum).rounded())
            } else {
                let share = (clampedTotal * (rawScores[idx] / scoreSum)).rounded()
                result[idx].grams = max(5.0, share)
                assignedSum += result[idx].grams
            }
        }
        return result
    }

    // MARK: - On-Device Packaging Label OCR (Russian + English)

    static func analyzeNutritionLabel(image: UIImage) async -> LabelOCRResult {
        guard let cgImage = image.cgImage else {
            return LabelOCRResult(productTitleGuess: "Продукт с этикетки", rawText: "")
        }

        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLanguages = ["ru-RU", "en-US"]
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])

            let lines = (request.results ?? [])
                .compactMap { $0.topCandidates(1).first?.string }
            let rawText = lines.joined(separator: "\n")
            return parseNutritionLabelText(rawText)
        }.value
    }

    static func parseNutritionLabelText(_ rawText: String) -> LabelOCRResult {
        let normalized = rawText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "\u{00A0}", with: " ")

        func extractNumber(patterns: [String]) -> Double? {
            for pattern in patterns {
                guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
                let range = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
                if let match = regex.firstMatch(in: normalized, range: range),
                   match.numberOfRanges >= 2,
                   let r = Range(match.range(at: 1), in: normalized),
                   let val = Double(normalized[r]) {
                    return val
                }
            }
            return nil
        }

        let kcal = extractNumber(patterns: [
            #"(\d{1,4}(?:\.\d+)?)\s*(?:ккал|kcal)"#,
            #"(?:энергетическая\s*ценность|калорийность|calories)[^\d]{0,18}(\d{1,4}(?:\.\d+)?)"#
        ])
        let protein = extractNumber(patterns: [
            #"(?:белк\w*|protein\w*)[^\d]{0,12}(\d{1,3}(?:\.\d+)?)"#,
            #"(\d{1,3}(?:\.\d+)?)\s*г\s*(?:белк|protein)"#
        ])
        let fat = extractNumber(patterns: [
            #"(?:жир\w*|total\s*fat|fat\b)[^\d]{0,12}(\d{1,3}(?:\.\d+)?)"#,
            #"(\d{1,3}(?:\.\d+)?)\s*г\s*(?:жир|fat)"#
        ])
        let carbs = extractNumber(patterns: [
            #"(?:углевод\w*|carbohydrat\w*|carbs\b)[^\d]{0,12}(\d{1,3}(?:\.\d+)?)"#,
            #"(\d{1,3}(?:\.\d+)?)\s*г\s*(?:углевод|carb)"#
        ])
        let fiber = extractNumber(patterns: [
            #"(?:пищевые\s*волокна|клетчатка|fiber\b)[^\d]{0,12}(\d{1,2}(?:\.\d+)?)"#
        ])
        let netWeight = extractNumber(patterns: [
            #"(?:масса\s*нетто|нетто|вес|net\s*wt)[^\d]{0,10}(\d{1,4}(?:\.\d+)?)"#,
            #"(\d{2,4})\s*(?:г|гр|g)\b"#
        ])

        let firstMeaningfulLine = rawText
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.count >= 4 && !$0.lowercased().contains("пищевая ценность") && !$0.lowercased().contains("состав") }
            ?? "Продукт с упаковки"

        return LabelOCRResult(
            kcalPer100g: kcal,
            proteinPer100g: protein,
            fatPer100g: fat,
            carbsPer100g: carbs,
            fiberPer100g: fiber,
            netWeightGrams: netWeight,
            productTitleGuess: String(firstMeaningfulLine.prefix(60)),
            rawText: rawText
        )
    }

    // MARK: - Meal Text Description Parser

    static func parseMealTextDescription(
        _ text: String,
        foods: [FoodProductRecord],
        fallbackTotalGrams: Double = 300
    ) -> [RecognizedFoodComponent] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let parts = trimmed
            .replacingOccurrences(of: " и ", with: ", ")
            .replacingOccurrences(of: " с ", with: ", ")
            .replacingOccurrences(of: "+", with: ", ")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var output: [RecognizedFoodComponent] = []
        let gramsRegex = try? NSRegularExpression(pattern: #"(\d{1,4}(?:[.,]\d+)?)\s*(?:г|гр|ml|мл|кг)?"#)

        for (idx, chunk) in parts.enumerated() {
            var extractedGrams: Double = 0
            if let gramsRegex {
                let nsRange = NSRange(chunk.startIndex..<chunk.endIndex, in: chunk)
                if let match = gramsRegex.firstMatch(in: chunk, range: nsRange),
                   let r = Range(match.range(at: 1), in: chunk) {
                    extractedGrams = Double(chunk[r].replacingOccurrences(of: ",", with: ".")) ?? 0
                    if chunk.lowercased().contains("кг") { extractedGrams *= 1000 }
                }
            }

            let lowered = chunk.lowercased()
            if lowered.contains("ложк") && lowered.contains("масл") && extractedGrams == 0 {
                extractedGrams = 10
            }

            let tokens = lowered
                .split { !$0.isLetter }
                .map { String($0) }
                .filter { $0.count >= 3 }

            let matchedFood: FoodProductRecord? = foods.max { a, b in
                scoreFoodMatch(name: a.name.lowercased(), tokens: tokens) < scoreFoodMatch(name: b.name.lowercased(), tokens: tokens)
            }

            let bestScore = matchedFood.map { scoreFoodMatch(name: $0.name.lowercased(), tokens: tokens) } ?? 0
            let chosen = bestScore > 0 ? matchedFood : nil

            let grams = extractedGrams > 0 ? extractedGrams : max(40.0, (fallbackTotalGrams / Double(max(1, parts.count))).rounded())
            let colWidth = 1.0 / Double(max(1, parts.count))
            let box = CGRect(x: Double(idx) * colWidth + 0.05, y: 0.25, width: max(0.18, colWidth - 0.1), height: 0.5)

            output.append(
                RecognizedFoodComponent(
                    name: chosen?.name ?? chunk.capitalized,
                    foodKey: chosen?.key,
                    taxonomyId: nil,
                    confidence: chosen != nil ? 0.86 : 0.55,
                    grams: grams,
                    areaFraction: 1.0 / Double(max(1, parts.count)),
                    densityGPerCm3: 0.95,
                    typicalHeightCm: 2.5,
                    shapeFactor: 0.78,
                    boundingBoxNormalized: box,
                    kcalPer100g: chosen?.kcalPer100g ?? 130,
                    proteinPer100g: chosen?.proteinPer100g ?? 8,
                    fatPer100g: chosen?.fatPer100g ?? 4,
                    carbsPer100g: chosen?.carbsPer100g ?? 14,
                    fiberPer100g: chosen?.fiberPer100g ?? 1.5,
                    cookingMethod: inferCookingMethod(from: lowered),
                    alternatives: [],
                    confusableWith: []
                )
            )
        }

        return output
    }

    private static func scoreFoodMatch(name: String, tokens: [String]) -> Int {
        var score = 0
        for tok in tokens {
            let prefix = String(tok.prefix(max(3, tok.count - 1)))
            if name.contains(tok) {
                score += 4
            } else if name.contains(prefix) {
                score += 2
            }
        }
        return score
    }

    private static func inferCookingMethod(from text: String) -> CookingMethod {
        if text.contains("жарен") { return .fried }
        if text.contains("вар") || text.contains("отвар") { return .boiled }
        if text.contains("запеч") || text.contains("духов") { return .baked }
        if text.contains("грил") { return .grilled }
        if text.contains("пару") { return .steamed }
        if text.contains("туш") { return .stewed }
        if text.contains("сыр") || text.contains("свеж") { return .raw }
        return .ready
    }

    // MARK: - Multi-Stage On-Device + Optional Hybrid Photo Recognition

    static func analyzeFoodPhoto(
        image: UIImage,
        totalGrams: Double,
        foods: [FoodProductRecord],
        personalMemory: [PersonalFoodMemoryItem],
        mode: FoodVisionMode,
        cloudConsent: Bool,
        backendURL: String,
        apiToken: String?
    ) async -> FoodAnalysisResult {
        let clampedTotal = max(20.0, totalGrams)
        let taxonomy = loadTaxonomy()
        let foodSnapshots = foods.map {
            FoodNutritionSnapshot(
                key: $0.key,
                name: $0.name,
                kcalPer100g: $0.kcalPer100g,
                proteinPer100g: $0.proteinPer100g,
                fatPer100g: $0.fatPer100g,
                carbsPer100g: $0.carbsPer100g,
                fiberPer100g: $0.fiberPer100g
            )
        }

        // Run CV pipeline off main thread using Sendable snapshots
        let localResult = await Task.detached(priority: .userInitiated) {
            runLocalVisionPipeline(
                image: image,
                totalGrams: clampedTotal,
                foods: foodSnapshots,
                taxonomy: taxonomy,
                personalMemory: personalMemory,
                mode: mode
            )
        }.value

        // Optional server verification when consented and URL present
        if (mode == .hybrid || mode == .maxAccuracy),
           cloudConsent,
           !backendURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let cloudEnhanced = await tryCloudFoodVerification(
                image: image,
                localResult: localResult,
                foods: foodSnapshots,
                backendURL: backendURL,
                apiToken: apiToken
           ) {
            return cloudEnhanced
        }

        return localResult
    }

    private static func runLocalVisionPipeline(
        image: UIImage,
        totalGrams: Double,
        foods: [FoodNutritionSnapshot],
        taxonomy: [FoodTaxonomyClass],
        personalMemory: [PersonalFoodMemoryItem],
        mode: FoodVisionMode
    ) -> FoodAnalysisResult {
        let qualityNote = evaluateImageQuality(image)
        let colorSig = computeColorSignature(image)

        guard let cgImage = image.cgImage else {
            let fallback = fallbackComponents(foods: foods, totalGrams: totalGrams)
            return FoodAnalysisResult(
                dishTitle: fallback.first?.name ?? "Блюдо на тарелке",
                components: fallback,
                totalGrams: totalGrams,
                imageQualityNote: qualityNote,
                uncertaintyNote: "Ориентировочная оценка. При необходимости скорректируйте состав и массу.",
                clarifyingQuestions: ["Уточните способ приготовления и наличие соусов или масла."],
                modeUsed: .offline,
                matchedFromPersonalMemory: false,
                featurePrintData: nil,
                colorSignature: colorSig
            )
        }

        // Stage 1: On-device Neural Engine FeaturePrint for Personal Memory lookup
        var currentFeatureData: Data?
        let fpRequest = VNGenerateImageFeaturePrintRequest()
        let saliencyRequest = VNGenerateAttentionBasedSaliencyImageRequest()
        let classifyRequest = VNClassifyImageRequest()

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([fpRequest, saliencyRequest, classifyRequest])

        if let currentFP = fpRequest.results?.first {
            currentFeatureData = try? NSKeyedArchiver.archivedData(withRootObject: currentFP, requiringSecureCoding: true)

            if let matchedMemory = matchPersonalMemory(currentFP: currentFP, memory: personalMemory) {
                let comps = buildComponentsFromMemory(matchedMemory, foods: foods, totalGrams: totalGrams)
                return FoodAnalysisResult(
                    dishTitle: matchedMemory.dishName,
                    components: comps,
                    totalGrams: totalGrams,
                    imageQualityNote: qualityNote,
                    uncertaintyNote: "Учтена ваша персональная память подтверждённых блюд (подтверждено: \(matchedMemory.confirmedCount)×).",
                    clarifyingQuestions: ["Подтвердите, если порция без дополнительного масла или соусов."],
                    modeUsed: mode,
                    matchedFromPersonalMemory: true,
                    featurePrintData: currentFeatureData,
                    colorSignature: colorSig
                )
            }
        }

        // Stage 2: Extract plate / food saliency bounding box and regional quadrant classifications
        let primaryBox = saliencyRequest.results?.first?.salientObjects?.first?.boundingBox
            ?? CGRect(x: 0.12, y: 0.15, width: 0.76, height: 0.70)

        let globalLabels: [VisionLabelScore] = (classifyRequest.results ?? [])
            .filter { $0.confidence >= 0.04 }
            .prefix(10)
            .map { VisionLabelScore(id: $0.identifier.lowercased(), conf: Double($0.confidence)) }

        // Analyze 2 horizontal regions when the salient region is wide enough (multi-item plate)
        var detectedComponents: [RecognizedFoodComponent] = []
        let regionRects: [CGRect] = [
            CGRect(x: primaryBox.minX, y: primaryBox.minY, width: primaryBox.width * 0.52, height: primaryBox.height),
            CGRect(x: primaryBox.minX + primaryBox.width * 0.48, y: primaryBox.minY, width: primaryBox.width * 0.52, height: primaryBox.height)
        ]

        var usedIds = Set<String>()
        for (idx, rect) in regionRects.enumerated() {
            let cropLabels = classifyCrop(cgImage: cgImage, normalizedRect: rect)
            let combined = cropLabels + globalLabels
            if let matchedTax = matchTaxonomy(visionLabels: combined, colorSig: colorSig, taxonomy: taxonomy, excludingIds: usedIds) {
                usedIds.insert(matchedTax.id)
                let boxTopLeft = CGRect(
                    x: max(0.05, min(0.65, Double(rect.minX))),
                    y: max(0.08, min(0.65, 1.0 - Double(rect.maxY))),
                    width: max(0.24, min(0.45, Double(rect.width))),
                    height: max(0.26, min(0.60, Double(rect.height)))
                )
                let firstFood = matchedTax.components?.first.flatMap { comp in
                    foods.first(where: { $0.key == comp.foodId })
                } ?? bestFoodMatch(forName: matchedTax.nameRu, in: foods)

                let alts = (matchedTax.confusableWith ?? []).compactMap { cid in
                    taxonomy.first(where: { $0.id == cid })?.nameRu
                }

                detectedComponents.append(
                    RecognizedFoodComponent(
                        name: matchedTax.nameRu,
                        foodKey: firstFood?.key,
                        taxonomyId: matchedTax.id,
                        confidence: idx == 0 ? 0.72 : 0.61,
                        grams: totalGrams / 2.0,
                        areaFraction: idx == 0 ? 0.54 : 0.46,
                        densityGPerCm3: matchedTax.densityGPerCm3,
                        typicalHeightCm: matchedTax.typicalHeightCm,
                        shapeFactor: matchedTax.shapeFactor,
                        boundingBoxNormalized: boxTopLeft,
                        kcalPer100g: firstFood?.kcalPer100g ?? 145,
                        proteinPer100g: firstFood?.proteinPer100g ?? 10.5,
                        fatPer100g: firstFood?.fatPer100g ?? 5.5,
                        carbsPer100g: firstFood?.carbsPer100g ?? 14.0,
                        fiberPer100g: firstFood?.fiberPer100g ?? 1.8,
                        cookingMethod: CookingMethod(rawValue: matchedTax.cookingState ?? "ready") ?? .ready,
                        alternatives: alts,
                        confusableWith: alts
                    )
                )
            }
        }

        if detectedComponents.isEmpty {
            detectedComponents = fallbackComponents(foods: foods, totalGrams: totalGrams)
        } else {
            detectedComponents = distributeMass(components: detectedComponents, totalGrams: totalGrams)
        }

        var clarify: [String] = []
        if let first = detectedComponents.first, !first.confusableWith.isEmpty {
            clarify.append("Уточните тип продукта: \(first.name) или \(first.confusableWith.joined(separator: " / "))?")
        }
        clarify.append("Добавлено ли при готовке масло, соус или сметана?")

        let avgConf = detectedComponents.map(\.confidence).reduce(0, +) / Double(max(1, detectedComponents.count))
        let uncertainty = avgConf >= 0.70
            ? "Ориентировочная оценка (±12–18%). Проверьте состав и граммовку компонентов."
            : "Повышенная неопределённость (±20–30%). Выберите наиболее точные варианты ниже."

        return FoodAnalysisResult(
            dishTitle: detectedComponents.map(\.name).prefix(2).joined(separator: " + "),
            components: detectedComponents,
            totalGrams: totalGrams,
            imageQualityNote: qualityNote,
            uncertaintyNote: uncertainty,
            clarifyingQuestions: clarify,
            modeUsed: .offline,
            matchedFromPersonalMemory: false,
            featurePrintData: currentFeatureData,
            colorSignature: colorSig
        )
    }

    private static func classifyCrop(cgImage: CGImage, normalizedRect: CGRect) -> [VisionLabelScore] {
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        let cropRect = CGRect(
            x: max(0, normalizedRect.minX * w),
            y: max(0, (1.0 - normalizedRect.maxY) * h),
            width: max(32, normalizedRect.width * w),
            height: max(32, normalizedRect.height * h)
        ).intersection(CGRect(x: 0, y: 0, width: w, height: h))

        guard let cropped = cgImage.cropping(to: cropRect) else { return [] }
        let req = VNClassifyImageRequest()
        try? VNImageRequestHandler(cgImage: cropped, options: [:]).perform([req])
        return (req.results ?? [])
            .filter { $0.confidence >= 0.05 }
            .prefix(6)
            .map { VisionLabelScore(id: $0.identifier.lowercased(), conf: Double($0.confidence)) }
    }

    private static func matchTaxonomy(
        visionLabels: [VisionLabelScore],
        colorSig: [Float],
        taxonomy: [FoodTaxonomyClass],
        excludingIds: Set<String>
    ) -> FoodTaxonomyClass? {
        guard !taxonomy.isEmpty else { return nil }
        var bestClass: FoodTaxonomyClass?
        var bestScore = -1.0

        let tokens = visionLabels.flatMap { lbl in
            lbl.id.split { !$0.isLetter }.map { (word: String($0), weight: lbl.conf) }
        }

        for item in taxonomy where !excludingIds.contains(item.id) {
            var score = 0.0
            let promptBlob = item.prompts.joined(separator: " ").lowercased()
            for tok in tokens where tok.word.count >= 3 {
                if promptBlob.contains(tok.word) {
                    score += tok.weight * 3.0
                }
            }
            // Color priors when generic Vision label matched broadly
            let r = colorSig.count > 0 ? Double(colorSig[0]) : 0.5
            let g = colorSig.count > 1 ? Double(colorSig[1]) : 0.5
            let b = colorSig.count > 2 ? Double(colorSig[2]) : 0.5
            if g > r * 1.05 && g > b && (item.category == "salad" || item.category == "vegetables") {
                score += 0.25
            } else if r > g * 1.15 && r > b * 1.2 && (item.category == "meat" || item.category == "soup") {
                score += 0.22
            } else if r > 0.65 && g > 0.60 && b > 0.55 && item.category == "dairy" {
                score += 0.18
            }

            if score > bestScore {
                bestScore = score
                bestClass = item
            }
        }

        return bestScore > 0.05 ? bestClass : taxonomy.first(where: { !excludingIds.contains($0.id) })
    }

    private static func matchPersonalMemory(
        currentFP: VNFeaturePrintObservation,
        memory: [PersonalFoodMemoryItem]
    ) -> PersonalFoodMemoryItem? {
        var bestMatch: PersonalFoodMemoryItem?
        var bestDistance: Float = 0.42 // Threshold for high visual similarity
        for item in memory {
            guard let data = item.featurePrintData,
                  let archived = try? NSKeyedUnarchiver.unarchivedObject(ofClass: VNFeaturePrintObservation.self, from: data) else {
                continue
            }
            var distance: Float = 1.0
            if (try? currentFP.computeDistance(&distance, to: archived)) != nil, distance < bestDistance {
                bestDistance = distance
                bestMatch = item
            }
        }
        return bestMatch
    }

    private static func buildComponentsFromMemory(
        _ memory: PersonalFoodMemoryItem,
        foods: [FoodNutritionSnapshot],
        totalGrams: Double
    ) -> [RecognizedFoodComponent] {
        let sumProp = max(0.001, memory.components.map(\.proportion).reduce(0, +))
        return memory.components.enumerated().map { idx, comp in
            let food = comp.foodKey.flatMap { k in foods.first(where: { $0.key == k }) } ?? bestFoodMatch(forName: comp.name, in: foods)
            let grams = max(5.0, (totalGrams * (comp.proportion / sumProp)).rounded())
            return RecognizedFoodComponent(
                name: comp.name,
                foodKey: food?.key,
                taxonomyId: nil,
                confidence: 0.92,
                grams: grams,
                areaFraction: comp.proportion / sumProp,
                densityGPerCm3: 0.95,
                typicalHeightCm: 2.8,
                shapeFactor: 0.80,
                boundingBoxNormalized: CGRect(x: 0.14 + Double(idx) * 0.18, y: 0.24, width: 0.45, height: 0.45),
                kcalPer100g: food?.kcalPer100g ?? 140,
                proteinPer100g: food?.proteinPer100g ?? 12,
                fatPer100g: food?.fatPer100g ?? 5,
                carbsPer100g: food?.carbsPer100g ?? 12,
                fiberPer100g: food?.fiberPer100g ?? 1.5,
                cookingMethod: CookingMethod(rawValue: comp.cookingMethod) ?? .ready,
                alternatives: [],
                confusableWith: []
            )
        }
    }

    private static func bestFoodMatch(forName name: String, in foods: [FoodNutritionSnapshot]) -> FoodNutritionSnapshot? {
        let tokens = name.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count >= 3 }
        guard !tokens.isEmpty else { return nil }
        return foods.max { scoreFoodMatch(name: $0.name.lowercased(), tokens: tokens) < scoreFoodMatch(name: $1.name.lowercased(), tokens: tokens) }
    }

    private static func fallbackComponents(foods: [FoodNutritionSnapshot], totalGrams: Double) -> [RecognizedFoodComponent] {
        let chicken = foods.first(where: { $0.name.lowercased().contains("курин") })
        let buckwheat = foods.first(where: { $0.name.lowercased().contains("греч") })
        let base = [
            RecognizedFoodComponent(
                name: chicken?.name ?? "Куриное филе (основное блюдо)",
                foodKey: chicken?.key,
                taxonomyId: "chicken_breast",
                confidence: 0.48,
                grams: (totalGrams * 0.45).rounded(),
                areaFraction: 0.45,
                densityGPerCm3: 1.05,
                typicalHeightCm: 2.5,
                shapeFactor: 0.85,
                boundingBoxNormalized: CGRect(x: 0.14, y: 0.24, width: 0.36, height: 0.46),
                kcalPer100g: chicken?.kcalPer100g ?? 165,
                proteinPer100g: chicken?.proteinPer100g ?? 31,
                fatPer100g: chicken?.fatPer100g ?? 3.6,
                carbsPer100g: chicken?.carbsPer100g ?? 0,
                fiberPer100g: 0,
                cookingMethod: .grilled,
                alternatives: ["Индейка филе", "Говядина нежирная", "Рыба запечённая"],
                confusableWith: ["Индейка"]
            ),
            RecognizedFoodComponent(
                name: buckwheat?.name ?? "Гречка отварная (гарнир)",
                foodKey: buckwheat?.key,
                taxonomyId: "buckwheat_cooked",
                confidence: 0.46,
                grams: (totalGrams * 0.55).rounded(),
                areaFraction: 0.55,
                densityGPerCm3: 0.78,
                typicalHeightCm: 2.2,
                shapeFactor: 0.72,
                boundingBoxNormalized: CGRect(x: 0.52, y: 0.24, width: 0.36, height: 0.46),
                kcalPer100g: buckwheat?.kcalPer100g ?? 110,
                proteinPer100g: buckwheat?.proteinPer100g ?? 3.6,
                fatPer100g: buckwheat?.fatPer100g ?? 1.1,
                carbsPer100g: buckwheat?.carbsPer100g ?? 21.3,
                fiberPer100g: buckwheat?.fiberPer100g ?? 2.7,
                cookingMethod: .boiled,
                alternatives: ["Рис отварной", "Картофель отварной", "Макароны"],
                confusableWith: ["Рис бурый", "Перловка"]
            )
        ]
        return distributeMass(components: base, totalGrams: totalGrams)
    }

    private static func evaluateImageQuality(_ image: UIImage) -> String? {
        guard let ci = CIImage(image: image) else { return nil }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let avgFilter = CIFilter(name: "CIAreaAverage") else { return nil }
        avgFilter.setValue(ci, forKey: kCIInputImageKey)
        avgFilter.setValue(CIVector(cgRect: ci.extent), forKey: kCIInputExtentKey)
        guard let out = avgFilter.outputImage else { return nil }
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(out, toBitmap: &bitmap, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        let luminance = (0.299 * Double(bitmap[0]) + 0.587 * Double(bitmap[1]) + 0.114 * Double(bitmap[2])) / 255.0
        if luminance < 0.18 {
            return "Фото темновато — уточните ингредиенты при низкой контрастности."
        }
        return nil
    }

    private static func computeColorSignature(_ image: UIImage) -> [Float] {
        guard let ci = CIImage(image: image) else { return [0.5, 0.5, 0.5] }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let avgFilter = CIFilter(name: "CIAreaAverage") else { return [0.5, 0.5, 0.5] }
        avgFilter.setValue(ci, forKey: kCIInputImageKey)
        avgFilter.setValue(CIVector(cgRect: ci.extent), forKey: kCIInputExtentKey)
        guard let out = avgFilter.outputImage else { return [0.5, 0.5, 0.5] }
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(out, toBitmap: &bitmap, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        return [Float(bitmap[0]) / 255.0, Float(bitmap[1]) / 255.0, Float(bitmap[2]) / 255.0]
    }

    private static func tryCloudFoodVerification(
        image: UIImage,
        localResult: FoodAnalysisResult,
        foods: [FoodNutritionSnapshot],
        backendURL: String,
        apiToken: String?
    ) async -> FoodAnalysisResult? {
        let baseStr = backendURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: "\(baseStr)/api/food/analyze-photo"),
              let jpegData = image.jpegData(compressionQuality: 0.72) else {
            return nil
        }

        let payload: [String: Any] = [
            "imageBase64": "data:image/jpeg;base64," + jpegData.base64EncodedString(),
            "totalGrams": localResult.totalGrams,
            "localHypothesis": [
                "dishTitle": localResult.dishTitle,
                "components": localResult.components.map { ["name": $0.name, "grams": $0.grams] }
            ]
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 12
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiToken, !apiToken.isEmpty {
            req.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = body

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dishName = json["dishTitle"] as? String else {
            return nil
        }

        var updated = localResult
        updated.dishTitle = dishName
        updated.modeUsed = .hybrid
        updated.uncertaintyNote = "Уточнено гибридной нейросетью (±10%). Проверьте граммовку перед сохранением."
        if let rawItems = json["items"] as? [[String: Any]], !rawItems.isEmpty {
            updated.components = rawItems.enumerated().map { idx, item in
                let name = (item["name"] as? String) ?? "Продукт"
                let grams = (item["grams"] as? Double) ?? (localResult.totalGrams / Double(rawItems.count))
                let food = bestFoodMatch(forName: name, in: foods)
                return RecognizedFoodComponent(
                    name: name,
                    foodKey: food?.key,
                    taxonomyId: nil,
                    confidence: (item["confidence"] as? Double) ?? 0.85,
                    grams: grams,
                    areaFraction: 1.0 / Double(rawItems.count),
                    densityGPerCm3: 0.95,
                    typicalHeightCm: 2.5,
                    shapeFactor: 0.8,
                    boundingBoxNormalized: CGRect(x: 0.12 + Double(idx) * 0.18, y: 0.24, width: 0.42, height: 0.42),
                    kcalPer100g: food?.kcalPer100g ?? (item["kcalPer100g"] as? Double) ?? 140,
                    proteinPer100g: food?.proteinPer100g ?? (item["proteinPer100g"] as? Double) ?? 10,
                    fatPer100g: food?.fatPer100g ?? (item["fatPer100g"] as? Double) ?? 5,
                    carbsPer100g: food?.carbsPer100g ?? (item["carbsPer100g"] as? Double) ?? 14,
                    fiberPer100g: food?.fiberPer100g ?? 1.5,
                    cookingMethod: .ready,
                    alternatives: [],
                    confusableWith: []
                )
            }
        }
        return updated
    }
}
