import Foundation

struct AIAdvisorContext {
    let profile: UserProfile?
    let activeProgram: WorkoutProgramRecord?
    let recentSessions: [WorkoutSessionRecord]
    let exerciseCatalog: [ExerciseRecord]
    let recipes: [RecipeRecord]
    let allowPersonalDataAnalysis: Bool
}

enum LocalFitnessAdvisor {
    static func respond(to query: String, context: AIAdvisorContext) -> String {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // 1. Safety guardrails: pain, injury, medical symptoms, dangerous substances
        let medicalKeywords = ["боль", "болит", "травм", "прострел", "воспал", "грыж", "диагноз", "лекарств", "стероид", "фарма", "анабол", "хруст с болью"]
        if medicalKeywords.contains(where: { q.contains($0) }) {
            return """
            ⚠️ Важно для безопасности: я не ставлю медицинские диагнозы, не назначаю препараты и не рекомендую тренироваться через боль.

            Если вы ощущаете острую, тянущую или суставную боль, прекратите выполнение провоцирующего упражнения и обратитесь к врачу (спортивному врачу, травматологу или физиотерапевту). После консультации вы сможете отметить ограничения в Профиле, чтобы «Атлет» автоматически исключал нагружающие упражнения и подбирал безопасные замены.
            """
        }

        // 2. Teen safety check if user asks about rapid weight loss / extreme deficits
        let isMinor = context.profile?.isMinor ?? false
        if isMinor && (q.contains("похуд") || q.contains("сушк") || q.contains("дефицит")) {
            return """
            Для пользователей младше 18 лет жёсткий дефицит калорий и программы быстрого похудения не рекомендуются. В период роста важно полноценное регулярное питание, достаточный белок, сложные углеводы, овощи и хороший сон. По вопросам веса и питания подростков лучше проконсультироваться с педиатром или специалистом по питанию подростков.
            """
        }

        // 3. Exercise substitution question
        if q.contains("замен") || q.contains("альтернатив") {
            if let matched = findExerciseInQuery(q, catalog: context.exerciseCatalog) {
                let equipment = Set(context.profile?.availableEquipment ?? Equipment.allCases)
                let limits = Set(context.profile?.limitations ?? [])
                let alts = ExerciseSubstitutionEngine.suggestAlternatives(
                    for: matched,
                    catalog: context.exerciseCatalog,
                    availableEquipment: equipment,
                    limitations: limits,
                    strictEquipmentFilter: true,
                    limit: 4
                )
                if !alts.isEmpty {
                    let list = alts.map { "• \($0.exercise.name) (\($0.exercise.equipment.displayName)) — \($0.reason.lowercased())" }.joined(separator: "\n")
                    return """
                    Подходящие замены для упражнения «\(matched.name)»:
                    \(list)

                    Напоминание: при смене инвентаря или рычага движения не переносите рабочий вес автоматически — начните с контрольного разминочного веса.
                    """
                }
            }
            return "Откройте нужное упражнение в активной тренировке и нажмите «Замена» — приложение подберёт аналоги по основной мышце, биомеханике, доступному оборудованию и вашим ограничениям. Напишите название конкретного упражнения, и я подскажу альтернативы прямо здесь."
        }

        // 4. Analyze training history / last month
        if q.contains("проанализ") || q.contains("месяц") || q.contains("истори") || q.contains("статистик") {
            guard context.allowPersonalDataAnalysis else {
                return "Для анализа вашей тренировочной истории включите переключатель «Разрешить анализ моих тренировок» в верхней части этого экрана или в Настройках. По умолчанию данные остаются полностью приватными."
            }
            let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            let monthSessions = context.recentSessions.filter { $0.finishedAt >= thirtyDaysAgo }
            if monthSessions.isEmpty {
                return "За последние 30 дней в дневнике пока нет завершённых тренировок. После проведения первых занятий я смогу проанализировать частоту, тоннаж и распределение подходов по группам мышц."
            }
            let totalTonnage = monthSessions.reduce(0.0) { $0 + $1.totalVolumeKg }
            let avgMinutes = monthSessions.reduce(0) { $0 + $1.durationSeconds } / max(1, monthSessions.count) / 60
            let weeklySets = StrengthMetricsCalculator.weeklySetsByMuscleGroup(sessions: monthSessions)
            let topMuscles = weeklySets.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key.shortName) (\(Int($0.value.rounded())) подх.)" }.joined(separator: ", ")

            return """
            Анализ ваших тренировок за последние 30 дней:
            • Проведено тренировок: \(monthSessions.count)
            • Суммарный тоннаж: \(Int(totalTonnage.rounded())) кг
            • Средняя длительность: \(avgMinutes) мин
            • Наиболее загруженные группы за последние 7 дней: \(topMuscles.isEmpty ? "недостаточно данных" : topMuscles)

            Рекомендация: следите за стабильностью сна (7–9 ч) и применяйте двойную прогрессию без форсирования весов.
            """
        }

        // 5. Plateau / "перестал расти жим лёжа"
        if q.contains("перестал") || q.contains("плато") || q.contains("не раст") || q.contains("застрял") {
            var extra = ""
            if context.allowPersonalDataAnalysis, let benchStats = latestStatsForKeyword("жим", in: context.recentSessions) {
                extra = "\n\nПо вашим записям: последнее выполненное движение «\(benchStats.name)» — лучший сет \(ProgressionAnalyzer.formatWeight(benchStats.weight)) кг × \(benchStats.reps)."
            }
            return """
            Причины плато в силовых показателях обычно связаны с одним из четырёх факторов:
            1. Недостаток восстановления: проверьте сон (7–9 часов), стресс и регулярность питания/белка.
            2. Слишком частая работа в полный отказ (0 RIR): оставьте 1–2 повторения в запасе на 2–3 недели или проведите 1 разгрузочную неделю (минус 35–40% подходов).
            3. Малый недельный объём: для крупной группы обычно требуется 10–16 рабочих подходов в неделю, распределённых на 2 тренировки.
            4. Техника и пауза: убедитесь, что траектория и скорость опускания стабильны.\(extra)
            """
        }

        // 6. Program volume / back volume check
        if q.contains("достаточно") || q.contains("спин") || q.contains("объём") || q.contains("объем") {
            if context.allowPersonalDataAnalysis, let prog = context.activeProgram {
                var backSets = 0
                for day in prog.days {
                    for ex in day.exercises where ex.primaryMuscle == .lats || ex.primaryMuscle == .upperBack || ex.primaryMuscle == .rearDelts {
                        backSets += ex.workingSets
                    }
                }
                return """
                В вашей активной программе «\(prog.name)» запланировано \(backSets) прямых рабочих подходов на спину и задние дельты в неделю.
                Ориентир для большинства тренирующихся: 10–16 качественных подходов в неделю с сочетанием вертикальных (подтягивания/тяга верхнего блока) и горизонтальных тяг (тяга в наклоне/нижний блок). \(backSets < 10 ? "При хорошем восстановлении можно добавить 2–3 подхода горизонтальной тяги." : "Текущий объём находится в оптимальной рабочей зоне.")
                """
            }
            return "Для сбалансированного развития спины рекомендуется 10–16 рабочих подходов в неделю, разделённых между вертикальными и горизонтальными тягами на 2 тренировки."
        }

        // 7. Split / 3 days distribution
        if q.contains("распредел") || q.contains("три дня") || q.contains("3 дня") || q.contains("программ") {
            return """
            Для 3 тренировок в неделю лучше всего работают два проверенных варианта:
            1. Full Body (3 раза через день) — каждая группа мышц получает стимул 3 раза в неделю с умеренным объёмом (2–3 подхода за занятие). Отлично подходит новичкам и среднему уровню.
            2. Push / Pull / Legs или ротация Верх/Низ (А-Б-А / Б-А-Б) — удобна, если хочется больше упражнений на конкретную группу за один визит.

            Вы можете мгновенно составить такой план в разделе «Тренировки → Авто-подбор».
            """
        }

        // 8. Protein & macros / post-workout meal
        if q.contains("белок") || q.contains("белка") || q.contains("протеин") || q.contains("бжу") || q.contains("кбжу") {
            if context.allowPersonalDataAnalysis, let prof = context.profile, !prof.isMinor {
                let minP = Int((prof.weightKg * 1.6).rounded())
                let maxP = Int((prof.weightKg * 2.2).rounded())
                return """
                При силовых тренировках научный ориентир по белку — 1.6–2.2 г на 1 кг массы тела.

                Для вашего текущего веса (\(Int(prof.weightKg.rounded())) кг) это примерно \(minP)–\(maxP) г белка в сутки, распределённых на 3–5 приёмов пищи.
                """
            }
            return "При силовых тренировках оптимальный ориентир по белку — 1.6–2.2 г на 1 кг массы тела в сутки, распределённых на 3–5 сбалансированных приёмов пищи."
        }

        // 9. Nutrition / post-workout meal
        if q.contains("обед") || q.contains("после трениров") || q.contains("питан") || q.contains("рецепт") {
            let safeRecipes = context.recipes.filter { rec in
                let allergies = Set(context.profile?.allergies ?? [])
                return allergies.isDisjoint(with: Set(rec.allergens)) && rec.categories.contains(.highProtein)
            }
            if let sample = safeRecipes.first {
                return """
                После силовой тренировки важен полноценный приём пищи с качественным белком (25–40 г) и сложными углеводами для восполнения энергии.

                Подходящий вариант из вашей библиотеки рецептов: «\(sample.name)» (время: \(sample.prepTimeMinutes) мин, белки: \(Int(sample.proteinPerServing.rounded())) г, углеводы: \(Int(sample.carbsPerServing.rounded())) г).

                Вы можете открыть его в разделе «Питание → Рецепты» и добавить в дневник одним нажатием.
                """
            }
            return "После тренировки оптимально сочетать источник белка (курица, индейка, рыба, творог, тофу) со сложными углеводами (гречка, рис, картофель, паста) и овощами."
        }

        // 9. Technique
        if q.contains("техник") {
            if let matched = findExerciseInQuery(q, catalog: context.exerciseCatalog) {
                let steps = matched.techniqueSteps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
                return """
                Техника упражнения «\(matched.name)»:
                \(steps)

                Безопасность: \(matched.safetyNotes)
                """
            }
            return "Напишите название упражнения (например, «техника жима лёжа» или «техника румынской тяги»), и я покажу пошаговый разбор и частые ошибки."
        }

        return """
        Я ваш спортивный помощник «Атлет» (работаю полностью офлайн). Могу помочь с такими вопросами:
        • Разбор техники конкретного упражнения и частых ошибок.
        • Почему остановился прогресс и как настроить двойную прогрессию.
        • Замена упражнения под доступный инвентарь.
        • Проверка объёма программы и распределение дней (2–6 раз в неделю).
        • Сбалансированное питание до и после тренировки.
        """
    }

    private static func findExerciseInQuery(_ query: String, catalog: [ExerciseRecord]) -> ExerciseRecord? {
        if let exact = catalog.first(where: { query.contains($0.name.lowercased()) }) {
            return exact
        }
        let tokens = query.split(separator: " ").map(String.init).filter { $0.count >= 4 }
        var best: (ExerciseRecord, Int)?
        for ex in catalog {
            let lowerName = ex.name.lowercased()
            let hits = tokens.filter { lowerName.contains($0) }.count
            if hits >= 2 {
                if best == nil || hits > best!.1 {
                    best = (ex, hits)
                }
            }
        }
        return best?.0
    }

    private static func latestStatsForKeyword(_ keyword: String, in sessions: [WorkoutSessionRecord]) -> (name: String, weight: Double, reps: Int)? {
        for session in sessions.sorted(by: { $0.finishedAt > $1.finishedAt }) {
            for ex in session.exercises where !ex.isSkipped && ex.exerciseName.lowercased().contains(keyword) {
                if let best = ex.sets.filter({ $0.isCompleted && $0.setType != .warmup }).max(by: { $0.weightKg < $1.weightKg }) {
                    return (ex.exerciseName, best.weightKg, best.reps)
                }
            }
        }
        return nil
    }
}
