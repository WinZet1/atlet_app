import Foundation

extension FoodVisionEngine {
    static func parseNutritionLabelText(_ rawText: String) -> LabelOCRResult {
        let text = rawText.lowercased().replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .replacingOccurrences(of: "ё", with: "е")
        func number(_ patterns: [String], limit: Double) -> Double? {
            for pattern in patterns {
                guard let value = captured(pattern, in: text).first.flatMap(Double.init),
                      value.isFinite, (0...limit).contains(value) else { continue }
                return value
            }
            return nil
        }

        func macro(_ name: String) -> Double? {
            let amount = #"(\d{1,3}(?:\.\d+)?)(?![\d.])"#
            return number([
                #"(?:^|[^\p{L}])(?:"# + name + #")[\s:–—=-]{0,12}"# + amount,
                amount + #"\s*(?:г|g)\s+(?:"# + name + ")"
            ], limit: 1000)
        }

        let kcal = number([
            #"(?<![\d.])(\d{1,4}(?:\.\d+)?)\s*(?:ккал|kcal)"#,
            #"(?:калорийность|calories)[\s:–—=-]{0,10}(\d{1,4}(?:\.\d+)?)(?![\d.]|\s*(?:кдж|kj))"#
        ], limit: 10000)
        let kilojoules = number([#"(?<![\d.])(\d{1,5}(?:\.\d+)?)\s*(?:кдж|kj)"#], limit: 42000)
        let reference = number([
            #"(?:на|в|per)\s+(\d+(?:\.\d+)?)\s*(?:г|g)\b"#,
            #"(?:размер порции|масса порции|порция|serving size)[^\d\n]{0,12}(\d+(?:\.\d+)?)\s*(?:г|g)\b"#
        ], limit: 10000)
        let net = captured(#"(?:масса нетто|нетто|вес упаковки|net\s*(?:wt|weight))[\s:.–—=-]{0,10}(\d{1,5}(?:\.\d+)?)\s*(кг|kg|г|g|гр)\b"#, in: text)
        let netGrams: Double? = net.count == 2 ? Double(net[0]).map { $0 * (["кг", "kg"].contains(net[1]) ? 1000 : 1) } : nil
        let title = rawText.split(whereSeparator: \.isNewline).map(String.init).first { line in
            line.count >= 3 && !["пищевая", "энергетическая", "белки", "жиры", "углеводы", "состав", "nutrition", "calories", "serving"]
                .contains(where: { line.lowercased().contains($0) })
        }
        return LabelOCRResult(
            kcalPer100g: kcal ?? kilojoules.map { ($0 / 4.184).rounded() },
            proteinPer100g: macro(#"бел(?:к[аиов]*|ок)|proteins?\b"#),
            fatPer100g: macro(#"жир[аыов]*|total\s+fat\b|(?<!saturated )fat\b"#),
            carbsPer100g: macro(#"углевод[аыов]*|(?:total\s+)?carbohydrates?\b|carbs?\b"#),
            fiberPer100g: macro(#"пищевые\s+волокна|клетчатка|(?:dietary\s+)?fib(?:er|re)\b"#),
            netWeightGrams: netGrams, productTitleGuess: String((title ?? "Продукт с этикетки").prefix(80)),
            rawText: rawText, referenceGrams: reference
        )
    }

    private static func captured(_ pattern: String, in string: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)) else { return [] }
        return (1..<match.numberOfRanges).map { index in
            guard let range = Range(match.range(at: index), in: string) else { return "" }
            return String(string[range])
        }
    }

    static func parseMealTextDescription(
        _ text: String, foods: [FoodProductRecord], fallbackTotalGrams: Double = 300
    ) -> [RecognizedFoodComponent] {
        let catalog = FoodCatalog(foods: foods)
        let tokens = text.lowercased().replacingOccurrences(of: #"(?<=\d),(?=\d)"#, with: ".", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(?:и|с)\s+|[+;\n]"#, with: ",", options: .regularExpression)
            .split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let portion = max(1, fallbackTotalGrams / Double(max(tokens.count, 1)))
        return tokens.prefix(32).map { part in
            let pattern = #"(?<![\d.])(\d+(?:\.\d+)?)\s*(килограмм\p{L}*|кг|kg|гр(?:амм\p{L}*)?|г|g|шт\p{L}*|порци\p{L}*|мл|ml|л|l)(?!\p{L})"#
            let matches = captured(pattern, in: part)
            let name = part.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let food = catalog.lookup(name)
            let amount = matches.first.flatMap(Double.init)
            var grams = amount ?? portion
            if matches.count == 2 {
                switch matches[1] {
                case "кг", "kg", "л", "l": grams *= 1000
                default:
                    if matches[1].hasPrefix("килограмм") { grams *= 1000 }
                    if matches[1].hasPrefix("шт") || matches[1].hasPrefix("порци") {
                        grams *= food?.serving ?? 100
                    }
                }
            } else if part.contains("ложк") && part.contains("масл") {
                grams = part.contains("чайн") ? 5 : 10
            } else if let bare = captured(#"(?:^|\s)(\d+(?:\.\d+)?)(?=\s|$)"#, in: part).first.flatMap(Double.init) {
                grams = bare
            } else if let food {
                grams = food.serving
            }

            let valid = grams.isFinite && (0.1...10000).contains(grams)
            if let food, valid {
                return food.component(grams: (grams * 10).rounded() / 10)
            }
            // Keep unresolved text visible and block logging until the user picks a product.
            return RecognizedFoodComponent(
                name: name.isEmpty ? part : name, foodKey: nil, taxonomyId: nil, confidence: 0,
                grams: valid ? grams : 100, areaFraction: 1, densityGPerCm3: 1, typicalHeightCm: 1,
                shapeFactor: 1, boundingBoxNormalized: .zero, kcalPer100g: 0, proteinPer100g: 0,
                fatPer100g: 0, carbsPer100g: 0, fiberPer100g: 0, cookingMethod: .ready,
                alternatives: [], confusableWith: []
            )
        }
    }
}
