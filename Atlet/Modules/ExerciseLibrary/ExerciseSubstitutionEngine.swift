import Foundation

struct ExerciseSubstitutionSuggestion: Identifiable {
    let id: String
    let exercise: ExerciseRecord
    let compatibilityScore: Int
    let reason: String
    let shouldResetWeight: Bool
    let weightWarning: String
}

enum ExerciseSubstitutionEngine {
    static func suggestAlternatives(
        for original: ExerciseRecord,
        catalog: [ExerciseRecord],
        availableEquipment: Set<Equipment>,
        limitations: Set<InjuryLimitation>,
        strictEquipmentFilter: Bool = true,
        limit: Int = 8
    ) -> [ExerciseSubstitutionSuggestion] {
        var results: [ExerciseSubstitutionSuggestion] = []

        for candidate in catalog where candidate.key != original.key {
            // Hard exclude exercises conflicting with user's joint limitations
            let candidateStress = Set(candidate.jointStressTags)
            if !candidateStress.isDisjoint(with: limitations) {
                continue
            }

            let hasEquipment = availableEquipment.isEmpty || availableEquipment.contains(candidate.equipment)
            if strictEquipmentFilter && !hasEquipment {
                continue
            }

            // Must share primary muscle OR be listed explicitly as curated alternative OR share secondary overlap with same pattern
            let isExplicitAlt = original.alternativeIds.contains(candidate.key)
            let samePrimary = candidate.primaryMuscle == original.primaryMuscle
            let samePattern = candidate.movementPattern == original.movementPattern
            let secondaryOverlap = Set(candidate.secondaryMuscles).intersection(Set(original.secondaryMuscles))

            guard samePrimary || isExplicitAlt || (samePattern && !secondaryOverlap.isEmpty) else {
                continue
            }

            var score = 0
            if samePrimary { score += 45 }
            if samePattern { score += 25 }
            if isExplicitAlt { score += 15 }
            if candidate.isCompound == original.isCompound { score += 10 }
            score += min(10, secondaryOverlap.count * 5)
            if hasEquipment { score += 10 }
            if candidate.difficulty.rank <= original.difficulty.rank { score += 5 }

            let shouldResetWeight = candidate.equipment != original.equipment || candidate.movementPattern != original.movementPattern || candidate.key != original.key

            var reasonParts: [String] = []
            if samePrimary { reasonParts.append("та же целевая группа (\(candidate.primaryMuscle.shortName))") }
            if samePattern { reasonParts.append("аналогичная биомеханика (\(candidate.movementPattern.displayName.lowercased()))") }
            if candidate.equipment != original.equipment { reasonParts.append("доступно на оборудовании «\(candidate.equipment.displayName.lowercased())»") }
            if reasonParts.isEmpty { reasonParts.append("подходящая альтернатива") }

            let weightWarning: String
            if candidate.equipment == original.equipment && samePattern {
                weightWarning = "Механика близка, но не переносите вес автоматически без разминочной проверки."
            } else {
                weightWarning = "Другое оборудование или рычаг движения — рабочий вес не переносится автоматически. Подберите комфортный вес с первого подхода."
            }

            results.append(
                ExerciseSubstitutionSuggestion(
                    id: candidate.key,
                    exercise: candidate,
                    compatibilityScore: score,
                    reason: reasonParts.joined(separator: ", ").capitalized,
                    shouldResetWeight: shouldResetWeight,
                    weightWarning: weightWarning
                )
            )
        }

        results.sort { lhs, rhs in
            if lhs.compatibilityScore != rhs.compatibilityScore {
                return lhs.compatibilityScore > rhs.compatibilityScore
            }
            return lhs.exercise.name < rhs.exercise.name
        }

        return Array(results.prefix(limit))
    }
}
