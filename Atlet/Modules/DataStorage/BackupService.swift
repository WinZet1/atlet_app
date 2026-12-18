import Compression
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct AtletJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupService {
    @MainActor
    static func exportBackupData(context: ModelContext) throws -> Data {
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())
        let exercises = try context.fetch(FetchDescriptor<ExerciseRecord>())
        let programs = try context.fetch(FetchDescriptor<WorkoutProgramRecord>())
        let sessions = try context.fetch(FetchDescriptor<WorkoutSessionRecord>())
        let prs = try context.fetch(FetchDescriptor<PersonalRecordEntity>())
        let foods = try context.fetch(FetchDescriptor<FoodProductRecord>())
        let nutritionEntries = try context.fetch(FetchDescriptor<NutritionEntryRecord>())
        let measurements = try context.fetch(FetchDescriptor<BodyMeasurementRecord>())

        let backupProfile: BackupUserProfile? = profiles.first.map { p in
            BackupUserProfile(
                name: p.name,
                age: p.age,
                gender: p.gender,
                heightCm: p.heightCm,
                weightKg: p.weightKg,
                experienceLevel: p.experienceLevel,
                fitnessLevel: p.fitnessLevel,
                trainingDaysPerWeek: p.trainingDaysPerWeek,
                preferredDays: p.preferredDays,
                sessionDurationMinutes: p.sessionDurationMinutes,
                availableEquipment: p.availableEquipment,
                currentWorkingWeights: p.currentWorkingWeights,
                limitations: p.limitations,
                primaryGoal: p.primaryGoal,
                activityLevel: p.activityLevel,
                dietaryPreferences: p.dietaryPreferences,
                allergies: p.allergies,
                mealCountPerDay: p.mealCountPerDay,
                budgetTier: p.budgetTier
            )
        }

        let customExercises: [SeedExerciseDTO] = exercises.filter(\.isCustom).map { ex in
            SeedExerciseDTO(
                id: ex.key,
                name: ex.name,
                primaryMuscle: ex.primaryMuscle,
                secondaryMuscles: ex.secondaryMuscles,
                equipment: ex.equipment,
                movementPattern: ex.movementPattern,
                difficulty: ex.difficulty,
                isCompound: ex.isCompound,
                minWeightIncrementKg: ex.minWeightIncrementKg,
                jointStressTags: ex.jointStressTags,
                techniqueSteps: ex.techniqueSteps,
                commonMistakes: ex.commonMistakes,
                safetyNotes: ex.safetyNotes,
                alternativeIds: ex.alternativeIds
            )
        }

        let userPrograms: [ExportableProgram] = programs.filter { $0.sourceType != .builtIn }.map { p in
            ExportableProgram(
                name: p.name,
                description: p.programDescription,
                rationale: p.rationale,
                difficulty: p.difficulty,
                goal: p.goal,
                splitType: p.splitType,
                periodizationType: p.periodizationType,
                durationWeeks: p.durationWeeks,
                daysPerWeek: p.daysPerWeek,
                requiredEquipment: p.requiredEquipment,
                progressionPrinciple: p.progressionPrinciple,
                days: p.days
            )
        }

        let backupSessions = sessions.map { s in
            BackupWorkoutSession(
                id: s.id,
                programNameSnapshot: s.programNameSnapshot,
                dayName: s.dayName,
                startedAt: s.startedAt,
                finishedAt: s.finishedAt,
                durationSeconds: s.durationSeconds,
                totalVolumeKg: s.totalVolumeKg,
                subjectiveDifficultyRPE: s.subjectiveDifficultyRPE,
                notes: s.notes,
                exercises: s.exercises
            )
        }

        let backupPRs = prs.map { pr in
            BackupPersonalRecord(
                exerciseKey: pr.exerciseKey,
                exerciseName: pr.exerciseName,
                recordType: pr.recordType,
                value: pr.value,
                weightKg: pr.weightKg,
                reps: pr.reps,
                achievedAt: pr.achievedAt
            )
        }

        let customFoods = foods.filter(\.isCustom).map { f in
            SeedFoodDTO(
                id: f.key,
                name: f.name,
                category: f.category,
                kcalPer100g: f.kcalPer100g,
                proteinPer100g: f.proteinPer100g,
                fatPer100g: f.fatPer100g,
                carbsPer100g: f.carbsPer100g,
                fiberPer100g: f.fiberPer100g,
                defaultServingGrams: f.defaultServingGrams,
                defaultServingName: f.defaultServingName,
                allergens: f.allergens,
                isVegetarian: f.isVegetarian,
                isVegan: f.isVegan,
                isBudgetFriendly: f.isBudgetFriendly
            )
        }

        let backupEntries = nutritionEntries.map { n in
            BackupNutritionEntry(
                dateDayKey: n.dateDayKey,
                loggedAt: n.loggedAt,
                mealSlot: n.mealSlot,
                itemName: n.itemName,
                foodKey: n.foodKey,
                recipeKey: n.recipeKey,
                grams: n.grams,
                servings: n.servings,
                kcal: n.kcal,
                protein: n.protein,
                fat: n.fat,
                carbs: n.carbs,
                fiber: n.fiber
            )
        }

        let backupMeasurements = measurements.map { m in
            BackupBodyMeasurement(
                date: m.date,
                weightKg: m.weightKg,
                waistCm: m.waistCm,
                chestCm: m.chestCm,
                armCm: m.armCm,
                thighCm: m.thighCm,
                notes: m.notes
            )
        }

        let bundle = AtletBackupBundle(
            profile: backupProfile,
            customExercises: customExercises,
            programs: userPrograms,
            sessions: backupSessions,
            personalRecords: backupPRs,
            customFoods: customFoods,
            nutritionEntries: backupEntries,
            bodyMeasurements: backupMeasurements,
            preferences: AppPreferencesStore.shared.makeBackupSnapshot()
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(bundle)
    }

    @MainActor
    static func importBackupData(_ data: Data, context: ModelContext) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let bundle = try decoder.decode(AtletBackupBundle.self, from: data)

        if let bp = bundle.profile {
            let existing = try context.fetch(FetchDescriptor<UserProfile>())
            let profile = existing.first ?? UserProfile()
            if existing.isEmpty { context.insert(profile) }
            profile.name = bp.name
            profile.age = bp.age
            profile.gender = bp.gender
            profile.heightCm = bp.heightCm
            profile.weightKg = bp.weightKg
            profile.experienceLevel = bp.experienceLevel
            profile.fitnessLevel = bp.fitnessLevel
            profile.trainingDaysPerWeek = bp.trainingDaysPerWeek
            profile.preferredDays = bp.preferredDays
            profile.sessionDurationMinutes = bp.sessionDurationMinutes
            profile.availableEquipment = bp.availableEquipment
            profile.currentWorkingWeights = bp.currentWorkingWeights
            profile.limitations = bp.limitations
            profile.primaryGoal = bp.primaryGoal
            profile.activityLevel = bp.activityLevel
            profile.dietaryPreferences = bp.dietaryPreferences
            profile.allergies = bp.allergies
            profile.mealCountPerDay = bp.mealCountPerDay
            profile.budgetTier = bp.budgetTier
            profile.hasCompletedOnboarding = true
            profile.updatedAt = Date()
        }

        let existingExKeys = Set((try context.fetch(FetchDescriptor<ExerciseRecord>())).map(\.key))
        for item in bundle.customExercises where !existingExKeys.contains(item.id) {
            let record = ExerciseRecord()
            record.key = item.id
            record.name = item.name
            record.primaryMuscle = item.primaryMuscle
            record.secondaryMuscles = item.secondaryMuscles
            record.equipment = item.equipment
            record.movementPattern = item.movementPattern
            record.difficulty = item.difficulty
            record.isCompound = item.isCompound
            record.minWeightIncrementKg = item.minWeightIncrementKg
            record.jointStressTags = item.jointStressTags
            record.techniqueSteps = item.techniqueSteps
            record.commonMistakes = item.commonMistakes
            record.safetyNotes = item.safetyNotes
            record.alternativeIds = item.alternativeIds
            record.isCustom = true
            context.insert(record)
        }

        for p in bundle.programs {
            let record = WorkoutProgramRecord()
            record.key = "imported_\(UUID().uuidString)"
            record.name = p.name
            record.programDescription = p.description
            record.rationale = p.rationale
            record.difficulty = p.difficulty
            record.goal = p.goal
            record.splitType = p.splitType
            record.periodizationType = p.periodizationType
            record.durationWeeks = p.durationWeeks
            record.daysPerWeek = p.daysPerWeek
            record.requiredEquipment = p.requiredEquipment
            record.progressionPrinciple = p.progressionPrinciple
            record.sourceType = .custom
            record.days = p.days
            context.insert(record)
        }

        let existingSessionIds = Set((try context.fetch(FetchDescriptor<WorkoutSessionRecord>())).map(\.id))
        for s in bundle.sessions where !existingSessionIds.contains(s.id) {
            let record = WorkoutSessionRecord()
            record.id = s.id
            record.programNameSnapshot = s.programNameSnapshot
            record.dayName = s.dayName
            record.startedAt = s.startedAt
            record.finishedAt = s.finishedAt
            record.durationSeconds = s.durationSeconds
            record.totalVolumeKg = s.totalVolumeKg
            record.subjectiveDifficultyRPE = s.subjectiveDifficultyRPE
            record.notes = s.notes
            record.exercises = s.exercises
            context.insert(record)
        }

        let existingFoodKeys = Set((try context.fetch(FetchDescriptor<FoodProductRecord>())).map(\.key))
        for f in bundle.customFoods where !existingFoodKeys.contains(f.id) {
            let record = FoodProductRecord()
            record.key = f.id
            record.name = f.name
            record.category = f.category
            record.kcalPer100g = f.kcalPer100g
            record.proteinPer100g = f.proteinPer100g
            record.fatPer100g = f.fatPer100g
            record.carbsPer100g = f.carbsPer100g
            record.fiberPer100g = f.fiberPer100g
            record.defaultServingGrams = f.defaultServingGrams
            record.defaultServingName = f.defaultServingName
            record.allergens = f.allergens
            record.isCustom = true
            record.sourceRaw = "user"
            context.insert(record)
        }

        for n in bundle.nutritionEntries {
            let record = NutritionEntryRecord()
            record.dateDayKey = n.dateDayKey
            record.loggedAt = n.loggedAt
            record.mealSlot = n.mealSlot
            record.itemName = n.itemName
            record.foodKey = n.foodKey
            record.recipeKey = n.recipeKey
            record.grams = n.grams
            record.servings = n.servings
            record.kcal = n.kcal
            record.protein = n.protein
            record.fat = n.fat
            record.carbs = n.carbs
            record.fiber = n.fiber
            context.insert(record)
        }

        for m in bundle.bodyMeasurements {
            let record = BodyMeasurementRecord()
            record.date = m.date
            record.weightKg = m.weightKg
            record.waistCm = m.waistCm
            record.chestCm = m.chestCm
            record.armCm = m.armCm
            record.thighCm = m.thighCm
            record.notes = m.notes
            context.insert(record)
        }

        if let prefs = bundle.preferences {
            AppPreferencesStore.shared.restore(from: prefs)
        }

        try context.save()
    }

    @MainActor
    static func exportTransferCode(context: ModelContext) throws -> String {
        let raw = try exportBackupData(context: context)
        if let compressed = compressZlib(raw), compressed.count < raw.count {
            return "ATLET1G:" + compressed.base64EncodedString()
        }
        return "ATLET1J:" + raw.base64EncodedString()
    }

    @MainActor
    static func importTransferCode(_ code: String, context: ModelContext) throws {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let data: Data
        if trimmed.hasPrefix("ATLET1G:") {
            let b64 = String(trimmed.dropFirst("ATLET1G:".count))
            guard let rawComp = Data(base64Encoded: b64),
                  let decompressed = decompressZlib(rawComp) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            data = decompressed
        } else if trimmed.hasPrefix("ATLET1J:") {
            let b64 = String(trimmed.dropFirst("ATLET1J:".count))
            guard let raw = Data(base64Encoded: b64) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            data = raw
        } else if let direct = trimmed.data(using: .utf8) {
            data = direct
        } else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try importBackupData(data, context: context)
    }

    private static func compressZlib(_ data: Data) -> Data? {
        guard !data.isEmpty else { return nil }
        let destCapacity = max(64, data.count + 64)
        var destBuffer = [UInt8](repeating: 0, count: destCapacity)
        let compressedSize = data.withUnsafeBytes { srcPtr -> Int in
            guard let base = srcPtr.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
            return compression_encode_buffer(&destBuffer, destCapacity, base, data.count, nil, COMPRESSION_ZLIB)
        }
        guard compressedSize > 0 else { return nil }
        return Data(destBuffer.prefix(compressedSize))
    }

    private static func decompressZlib(_ data: Data) -> Data? {
        guard !data.isEmpty else { return nil }
        var capacity = max(4096, data.count * 12)
        for _ in 0..<4 {
            var destBuffer = [UInt8](repeating: 0, count: capacity)
            let decodedSize = data.withUnsafeBytes { srcPtr -> Int in
                guard let base = srcPtr.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                return compression_decode_buffer(&destBuffer, capacity, base, data.count, nil, COMPRESSION_ZLIB)
            }
            if decodedSize > 0 && decodedSize < capacity {
                return Data(destBuffer.prefix(decodedSize))
            }
            capacity *= 2
        }
        return nil
    }

    static func exportProgramData(_ program: WorkoutProgramRecord) throws -> Data {
        let dto = ExportableProgram(
            name: program.name,
            description: program.programDescription,
            rationale: program.rationale,
            difficulty: program.difficulty,
            goal: program.goal,
            splitType: program.splitType,
            periodizationType: program.periodizationType,
            durationWeeks: program.durationWeeks,
            daysPerWeek: program.daysPerWeek,
            requiredEquipment: program.requiredEquipment,
            progressionPrinciple: program.progressionPrinciple,
            days: program.days
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(dto)
    }

    @MainActor
    static func importProgramData(_ data: Data, context: ModelContext) throws -> WorkoutProgramRecord {
        let dto = try JSONDecoder().decode(ExportableProgram.self, from: data)
        let record = WorkoutProgramRecord()
        record.key = "imported_prog_\(UUID().uuidString)"
        record.name = dto.name
        record.programDescription = dto.description
        record.rationale = dto.rationale
        record.difficulty = dto.difficulty
        record.goal = dto.goal
        record.splitType = dto.splitType
        record.periodizationType = dto.periodizationType
        record.durationWeeks = dto.durationWeeks
        record.daysPerWeek = dto.daysPerWeek
        record.requiredEquipment = dto.requiredEquipment
        record.progressionPrinciple = dto.progressionPrinciple
        record.sourceType = .custom
        record.days = dto.days
        context.insert(record)
        try context.save()
        return record
    }

    @MainActor
    static func deleteAllUserData(context: ModelContext) throws {
        try context.delete(model: UserProfile.self)
        try context.delete(model: WorkoutSessionRecord.self)
        try context.delete(model: ActiveWorkoutDraft.self)
        try context.delete(model: PersonalRecordEntity.self)
        try context.delete(model: NutritionEntryRecord.self)
        try context.delete(model: WaterIntakeRecord.self)
        try context.delete(model: SavedMealPlanRecord.self)
        try context.delete(model: ShoppingListItemRecord.self)
        try context.delete(model: BodyMeasurementRecord.self)

        let programs = try context.fetch(FetchDescriptor<WorkoutProgramRecord>())
        for p in programs {
            if p.sourceType == .builtIn {
                p.isActive = false
                p.currentCycleWeek = 1
            } else {
                context.delete(p)
            }
        }

        let exercises = try context.fetch(FetchDescriptor<ExerciseRecord>())
        for ex in exercises {
            if ex.isCustom {
                context.delete(ex)
            } else {
                ex.isFavorite = false
            }
        }

        let foods = try context.fetch(FetchDescriptor<FoodProductRecord>())
        for food in foods {
            if food.isCustom || food.sourceRaw == "openFoodFacts" {
                context.delete(food)
            } else {
                food.isFavorite = false
            }
        }

        let recipes = try context.fetch(FetchDescriptor<RecipeRecord>())
        for recipe in recipes {
            if recipe.isCustom {
                context.delete(recipe)
            } else {
                recipe.isFavorite = false
            }
        }

        try context.save()
    }
}
