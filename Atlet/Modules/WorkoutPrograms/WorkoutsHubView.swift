import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct WorkoutsHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Query private var programs: [WorkoutProgramRecord]
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var history: [WorkoutSessionRecord]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var showAutoGenerator = false
    @State private var showManualBuilder = false
    @State private var showProgramImporter = false
    @State private var importError: String?

    private var activeProgram: WorkoutProgramRecord? {
        programs.first(where: \.isActive)
    }

    private var customOrGeneratedPrograms: [WorkoutProgramRecord] {
        programs.filter { $0.sourceType != .builtIn }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    // Quick actions
                    VStack(spacing: 10) {
                        AtletPrimaryButton(title: "Быстрая свободная тренировка", systemImage: "bolt.fill") {
                            workoutManager.startQuickEmptyWorkout(settings: settingsList.first)
                        }

                        HStack(spacing: 10) {
                            AtletSecondaryButton(title: "Авто-подбор", systemImage: "wand.and.stars") {
                                showAutoGenerator = true
                            }
                            AtletSecondaryButton(title: "Своя программа", systemImage: "plus.rectangle.on.folder") {
                                showManualBuilder = true
                            }
                        }
                    }

                    // Active program card
                    if let active = activeProgram {
                        SectionHeaderView(title: "Активная программа")
                        AtletCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(active.name)
                                        .font(.headline)
                                    Spacer()
                                    NavigationLink("Открыть") {
                                        ProgramDetailView(program: active)
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.atletAccent)
                                }

                                Text("Неделя \(active.currentCycleWeek) из \(active.durationWeeks) • \(active.daysPerWeek) дн/нед")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)

                                Divider()

                                ForEach(active.days) { day in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(day.name)
                                                .font(.subheadline.weight(.medium))
                                            Text("\(day.exercises.count) упражнений")
                                                .font(.caption2)
                                                .foregroundStyle(Color.atletTextSecondary)
                                        }
                                        Spacer()
                                        Button("Старт") {
                                            workoutManager.startWorkout(
                                                program: active,
                                                day: day,
                                                exerciseCatalog: exercisesCatalog,
                                                history: history,
                                                settings: settingsList.first
                                            )
                                        }
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.atletAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }

                    // Navigation tiles
                    SectionHeaderView(title: "Библиотеки и дневник")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        NavigationLink {
                            ProgramCatalogView()
                        } label: {
                            hubTile(title: "Готовые программы", subtitle: "\(programs.filter { $0.sourceType == .builtIn }.count) планов", icon: "list.bullet.rectangle.portrait.fill", color: .atletAccent)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            ExerciseLibraryView()
                        } label: {
                            hubTile(title: "Упражнения", subtitle: "\(exercisesCatalog.count) в базе", icon: "figure.strengthtraining.traditional", color: .atletInfo)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            WorkoutHistoryView()
                        } label: {
                            hubTile(title: "Дневник и календарь", subtitle: "\(history.count) тренировок", icon: "calendar", color: .atletSuccess)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showProgramImporter = true
                        } label: {
                            hubTile(title: "Импорт программы", subtitle: "Файл JSON", icon: "square.and.arrow.down", color: .atletWarning)
                        }
                        .buttonStyle(.plain)
                    }

                    if !customOrGeneratedPrograms.isEmpty {
                        SectionHeaderView(title: "Мои программы")
                        ForEach(customOrGeneratedPrograms) { prog in
                            NavigationLink {
                                ProgramDetailView(program: prog)
                            } label: {
                                AtletCard {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(prog.name)
                                                .font(.headline)
                                                .foregroundStyle(Color.atletTextPrimary)
                                            Text("\(prog.daysPerWeek) дн/нед • \(prog.durationWeeks) нед. • \(prog.splitType.displayName)")
                                                .font(.caption)
                                                .foregroundStyle(Color.atletTextSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
            .navigationTitle("Тренировки")
            .sheet(isPresented: $showAutoGenerator) {
                AutoGeneratorView()
            }
            .sheet(isPresented: $showManualBuilder) {
                ProgramBuilderView()
            }
            .fileImporter(isPresented: $showProgramImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        if let data = try? Data(contentsOf: url) {
                            do {
                                _ = try BackupService.importProgramData(data, context: modelContext)
                                HapticManager.shared.success()
                            } catch {
                                importError = "Не удалось прочитать файл программы."
                            }
                        }
                    }
                case .failure:
                    importError = "Импорт отменён."
                }
            }
            .alert("Ошибка импорта", isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )) {
                Button("ОК") { importError = nil }
            } message: {
                Text(importError ?? "")
            }
        }
    }

    private func hubTile(title: String, subtitle: String, icon: String, color: Color) -> some View {
        AtletCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.atletTextPrimary)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
            }
        }
    }
}
