import Foundation
import ImageIO
import UIKit
@preconcurrency import Vision

enum FoodVisionEngine {
    private static let taxonomy: [FoodTaxonomyClass] = decodeTaxonomy(in: .main)

    static func loadTaxonomy(bundle: Bundle = .main) -> [FoodTaxonomyClass] {
        bundle == .main ? taxonomy : decodeTaxonomy(in: bundle)
    }

    private static func decodeTaxonomy(in bundle: Bundle) -> [FoodTaxonomyClass] {
        let url = bundle.url(forResource: "food_taxonomy", withExtension: "json", subdirectory: "SeedData")
            ?? bundle.url(forResource: "food_taxonomy", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url),
              let doc = try? JSONDecoder().decode(FoodTaxonomyDocument.self, from: data) else { return [] }
        return doc.classes
    }

    /// Preserve the user's proportions, including manual corrections, down to a tenth of a gram.
    static func rescale(_ rows: [RecognizedFoodComponent], to total: Double) -> [RecognizedFoodComponent] {
        allocate(rows, total: total, weights: rows.map(\.grams))
    }

    static func distributeMass(components: [RecognizedFoodComponent], totalGrams: Double) -> [RecognizedFoodComponent] {
        let weights = components.map {
            max(0, $0.areaFraction) * max(0, $0.densityGPerCm3) * max(0, $0.typicalHeightCm) * max(0, $0.shapeFactor)
        }
        return allocate(components, total: totalGrams, weights: weights)
    }

    private static func allocate(_ rows: [RecognizedFoodComponent], total: Double, weights: [Double]) -> [RecognizedFoodComponent] {
        guard !rows.isEmpty, total.isFinite, (0.1...10000).contains(total) else { return [] }
        let units = Int((total * 10).rounded())
        guard units >= rows.count else { return [] }
        let positive = weights.map { $0.isFinite && $0 > 0 ? $0 : 0 }
        let sum = positive.reduce(0, +)
        guard sum > 0, sum.isFinite else { return [] }
        // Largest remainder apportionment. Avoid inflating tiny servings with per-row minimums.
        let exact = positive.map { $0 / sum * Double(units) }
        var assigned = exact.map { max(1, Int($0)) }
        var remaining = units - assigned.reduce(0, +)
        let order = rows.indices.sorted {
            let a = exact[$0] - Double(assigned[$0])
            let b = exact[$1] - Double(assigned[$1])
            return a == b ? $0 < $1 : a > b
        }
        for index in order where remaining > 0 {
            assigned[index] += 1
            remaining -= 1
        }
        while remaining < 0 {
            guard let index = assigned.indices.max(by: { assigned[$0] < assigned[$1] }), assigned[index] > 1 else { return [] }
            assigned[index] -= 1
            remaining += 1
        }
        var result = rows
        for index in rows.indices { result[index].grams = Double(assigned[index]) / 10 }
        return result
    }

    /// Decode at display/analysis resolution, apply EXIF orientations, and discard embedded metadata.
    static func readPhoto(_ data: Data) async -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData,
                [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1800,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    static func normalizedPhoto(_ image: UIImage) async -> UIImage? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        if image.imageOrientation == .up, let cg = image.cgImage, max(cg.width, cg.height) <= 1800 {
            return UIImage(cgImage: cg)
        }
        let scale = min(image.scale, 1800 / max(size.width, size.height))
        let target = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    static func qualityIssue(_ image: CGImage) -> String? {
        guard min(image.width, image.height) >= 96 else { return "Снимок слишком маленький. Выберите фото крупнее." }
        var pixels = [UInt8](repeating: 0, count: 32 * 32)
        pixels.withUnsafeMutableBytes { storage in
            let context = CGContext(data: storage.baseAddress, width: 32, height: 32, bitsPerComponent: 8,
                                    bytesPerRow: 32, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.interpolationQuality = .medium
            context?.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        }
        let mean = pixels.reduce(0.0) { $0 + Double($1) } / Double(pixels.count)
        if mean < 12 { return "Слишком темно. Поставьте блюдо ближе к источнику света." }
        if mean > 247 { return "Снимок засвечен. Попробуйте без вспышки." }
        if Int(pixels.max() ?? 0) - Int(pixels.min() ?? 0) < 12 { return "На снимке почти нет деталей. Наведите фокус на еду." }
        return nil
    }

    static func emptyResult(grams: Double, note: String) -> FoodAnalysisResult {
        FoodAnalysisResult(
            dishTitle: "Блюдо не определено", components: [], totalGrams: grams,
            imageQualityNote: nil, uncertaintyNote: note, clarifyingQuestions: [],
            modeUsed: .offline, matchedFromPersonalMemory: false, featurePrintData: nil, colorSignature: []
        )
    }

    static func analyzeFoodPhoto(
        image: UIImage,
        totalGrams: Double,
        catalog: FoodCatalog,
        personalMemory: [PersonalFoodMemoryItem],
        mode: FoodVisionMode,
        cloudConsent: Bool,
        backendURL: String,
        apiToken: String?
    ) async throws -> FoodAnalysisResult {
        var result = emptyResult(grams: totalGrams, note: "Снимите блюдо крупнее или выберите продукты вручную.")
        guard totalGrams.isFinite, (1...10000).contains(totalGrams),
              let upright = await normalizedPhoto(image), let cg = upright.cgImage else {
            result.imageQualityNote = "Проверьте фотографию и массу порции."
            return result
        }
        if let issue = qualityIssue(cg) {
            result.imageQualityNote = issue
            return result
        }
        do {
            let prediction = try await FoodImageClassifier.shared.predict(cg, detailed: mode == .maxAccuracy)
            try Task.checkCancellation()
            result.featurePrintData = FoodImageClassifier.signature(prediction.embedding)
            if prediction.isPackage {
                result.dishTitle = "Похоже на упаковку"
                result.uncertaintyNote = "Сфотографируйте таблицу пищевой ценности в режиме «Этикетка»."
                result.isPackage = true
                return result
            }
            if let saved = FoodImageClassifier.recalled(prediction.embedding, from: personalMemory) {
                let restored = catalog.restored(saved, grams: totalGrams)
                if !restored.isEmpty {
                    result.components = restored
                    result.dishTitle = saved.dishName
                    result.matchedFromPersonalMemory = true
                    result.uncertaintyNote = "Похоже на ваше сохранённое блюдо. Проверьте состав и порцию."
                    return result
                }
            }
            if let first = prediction.ids.first, let row = catalog.dish(
                first, grams: totalGrams, alternatives: Array(prediction.ids.dropFirst()),
                score: Double(prediction.similarity)
            ) {
                result.dishTitle = row.name
                result.suggestedIDs = prediction.ids
                result.components = [row]
                result.uncertaintyNote = prediction.uncertain
                    ? "Есть похожие варианты. Выберите подходящее блюдо и проверьте вес."
                    : "Уточните вес и состав. Масло и соусы на фото могут быть незаметны."
            }
            if mode == .offline || (mode == .hybrid && !prediction.uncertain && !result.components.isEmpty) {
                return result
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            result.uncertaintyNote = "Не удалось запустить модель. Попробуйте ещё раз или выберите продукты вручную."
        }

        try Task.checkCancellation()
        guard mode != .offline, cloudConsent, let url = FoodCloudClient.endpoint(backendURL) else { return result }
        do {
            return try await FoodCloudClient.verify(image: upright, local: result, catalog: catalog,
                                                    endpoint: url, apiToken: apiToken)
        } catch {
            try Task.checkCancellation()
            result.uncertaintyNote += " Сервер не смог уточнить ответ."
            return result
        }
    }

    static func analyzeNutritionLabel(image: UIImage) async throws -> LabelOCRResult {
        guard let upright = await normalizedPhoto(image), let cg = upright.cgImage else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let supported = try request.supportedRecognitionLanguages()
        let languages = ["ru-RU", "en-US"].filter { supported.contains($0) }
        if !languages.isEmpty { request.recognitionLanguages = languages }
        request.usesLanguageCorrection = true
        try Task.checkCancellation()
        try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { observation -> (CGRect, String)? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return (observation.boundingBox, text)
        }
        // Vision often emits the name and value in separate columns. Rejoin by baseline.
        var groups: [[(CGRect, String)]] = []
        for item in lines.sorted(by: { $0.0.midY > $1.0.midY }) {
            if let last = groups.last?.first, abs(last.0.midY - item.0.midY) < max(last.0.height, item.0.height) * 0.5 {
                groups[groups.count - 1].append(item)
            } else {
                groups.append([item])
            }
        }
        let text = groups.map { row in
            row.sorted(by: { $0.0.minX < $1.0.minX }).map { $0.1 }.joined(separator: " ")
        }.joined(separator: "\n")
        return parseNutritionLabelText(text)
    }
}
