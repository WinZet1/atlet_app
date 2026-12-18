import Charts
import SwiftData
import SwiftUI

struct AnalyticsHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .ascending) private var sessions: [WorkoutSessionRecord]
    @Query(sort: \PersonalRecordEntity.achievedAt, order: .reverse) private var personalRecords: [PersonalRecordEntity]
    @Query(sort: \BodyMeasurementRecord.date, order: .ascending) private var measurements: [BodyMeasurementRecord]
    @Query private var programs: [WorkoutProgramRecord]
    @Query private var profiles: [UserProfile]

    @State private var selectedMuscle: MuscleGroup?
    @State private var showWeightInputSheet = false
    @State private var newWeightKg: Double = 75.0
    @State private var newWaistCm: String = ""

    private var activeProgram: WorkoutProgramRecord? { programs.first(where: \.isActive) }
    private var weeklySetsMap: [MuscleGroup: Double] { StrengthMetricsCalculator.weeklySetsByMuscleGroup(sessions: sessions) }

    private var workoutsThisWeek: Int {
        let startOfWeek = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return sessions.filter { $0.finishedAt >= startOfWeek }.count
    }

    private var workoutsThisMonth: Int {
        let startOfMonth = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        return sessions.filter { $0.finishedAt >= startOfMonth }.count
    }

    private var adherencePercent: Double {
        let planned = activeProgram?.daysPerWeek ?? profiles.first?.trainingDaysPerWeek ?? 3
        return StrengthMetricsCalculator.programAdherencePercent(sessions: sessions, plannedDaysPerWeek: planned)
    }

    private var totalTonnage: Double {
        sessions.reduce(0.0) { $0 + $1.totalVolumeKg }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    // Top summary KPIs
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricTile(title: "За 7 дней", value: "\(workoutsThisWeek) трен.", subtitle: "За 30 дн: \(workoutsThisMonth)", systemImage: "flame.fill")
                        MetricTile(title: "Соблюдение плана", value: "\(Int(adherencePercent.rounded()))%", subtitle: "за 4 недели", systemImage: "checkmark.seal.fill", accent: .atletSuccess)
                        MetricTile(title: "Общий тоннаж", value: "\(Int(totalTonnage.rounded())) кг", subtitle: "Всего сессий: \(sessions.count)", systemImage: "scalemass.fill", accent: .atletInfo)
                        MetricTile(title: "Личные рекорды", value: "\(personalRecords.count)", subtitle: personalRecords.first?.exerciseName ?? "Пока нет", systemImage: "trophy.fill", accent: .atletWarning)
                    }

                    // Muscle distribution map
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Карта объёма по мышцам")
                                    .font(.headline)
                                Spacer()
                                if let selectedMuscle {
                                    Text("\(selectedMuscle.shortName): \(String(format: "%.1f", weeklySetsMap[selectedMuscle] ?? 0)) подх.")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.atletAccent)
                                }
                            }
                            AnatomicalMuscleMapView(
                                mode: .weeklyVolume(setsByMuscle: weeklySetsMap, selectedMuscle: $selectedMuscle),
                                gender: profiles.first?.gender ?? .male
                            )
                        }
                    }

                    // Tonnage Chart
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Тренировочный тоннаж")
                                    .font(.headline)
                                Spacer()
                                NavigationLink("По упражнениям") {
                                    ExerciseAnalyticsView()
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                            }

                            if sessions.count >= 2 {
                                Chart(sessions.suffix(12)) { s in
                                    BarMark(
                                        x: .value("Дата", s.finishedAt, unit: .day),
                                        y: .value("Тоннаж", s.totalVolumeKg)
                                    )
                                    .foregroundStyle(Color.atletAccent)
                                }
                                .frame(height: 170)
                            } else {
                                Text("Завершите минимум 2 тренировки для отображения графика тоннажа.")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }

                    // Body weight tracking
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Динамика веса тела")
                                    .font(.headline)
                                Spacer()
                                Button("Записать") {
                                    newWeightKg = measurements.last?.weightKg ?? profiles.first?.weightKg ?? 75.0
                                    showWeightInputSheet = true
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                            }

                            if measurements.count >= 2 {
                                Chart(measurements.suffix(20)) { m in
                                    LineMark(x: .value("Дата", m.date), y: .value("Вес", m.weightKg))
                                        .foregroundStyle(Color.atletSuccess)
                                    PointMark(x: .value("Дата", m.date), y: .value("Вес", m.weightKg))
                                        .foregroundStyle(Color.atletSuccess)
                                }
                                .frame(height: 160)
                            } else if let last = measurements.last {
                                Text("Последний замер: \(ProgressionAnalyzer.formatWeight(last.weightKg)) кг (\(last.date.formatted(date: .abbreviated, time: .omitted)))")
                                    .font(.subheadline)
                            } else {
                                Text("Нажмите «Записать», чтобы отслеживать динамику веса и замеров.")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }

                    // Recent PRs
                    if !personalRecords.isEmpty {
                        SectionHeaderView(title: "Недавние рекорды")
                        ForEach(personalRecords.prefix(8)) { pr in
                            AtletCard(padding: 12) {
                                HStack {
                                    Image(systemName: "trophy.fill")
                                        .foregroundStyle(Color.atletWarning)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pr.exerciseName)
                                            .font(.subheadline.weight(.semibold))
                                        Text("\(pr.recordType.displayName) • \(pr.achievedAt.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2)
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                    Spacer()
                                    Text("\(ProgressionAnalyzer.formatWeight(pr.weightKg)) кг × \(pr.reps)")
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                }
                            }
                        }
                    }
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
            .navigationTitle("Прогресс")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        WorkoutHistoryView()
                    } label: {
                        Image(systemName: "calendar")
                    }
                    .accessibilityLabel("Дневник и календарь тренировок")
                }
            }
            .sheet(isPresented: $showWeightInputSheet) {
                NavigationStack {
                    Form {
                        Section("Новый замер") {
                            HStack {
                                Text("Вес (кг)")
                                Spacer()
                                TextField("75", value: $newWeightKg, format: .number)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 90)
                            }
                            HStack {
                                Text("Талия (см, опц.)")
                                Spacer()
                                TextField("—", text: $newWaistCm)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 90)
                            }
                        }
                    }
                    .navigationTitle("Замер тела")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Отмена") { showWeightInputSheet = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Сохранить") {
                                let record = BodyMeasurementRecord()
                                record.date = Date()
                                record.weightKg = max(25, newWeightKg)
                                record.waistCm = Double(newWaistCm.replacingOccurrences(of: ",", with: "."))
                                modelContext.insert(record)
                                if let prof = profiles.first {
                                    prof.weightKg = record.weightKg
                                    prof.updatedAt = Date()
                                }
                                try? modelContext.save()
                                HapticManager.shared.success()
                                showWeightInputSheet = false
                            }
                            .fontWeight(.bold)
                        }
                    }
                }
            }
        }
    }
}
