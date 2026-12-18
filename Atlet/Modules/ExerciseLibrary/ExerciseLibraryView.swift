import SwiftData
import SwiftUI

struct ExerciseLibraryView: View {
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \ExerciseRecord.name) private var exercises: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessions: [WorkoutSessionRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var searchText = ""
    @State private var selectedMuscle: MuscleGroup?
    @State private var selectedEquipment: Equipment?
    @State private var selectedDifficulty: ExperienceLevel?
    @State private var onlyFavorites = false
    @State private var showAnatomyPicker = false
    @State private var showCreateSheet = false
    @State private var addedToastName: String?

    private var filtered: [ExerciseRecord] {
        exercises.filter { ex in
            let mOk = selectedMuscle == nil || ex.primaryMuscle == selectedMuscle
            let eOk = selectedEquipment == nil || ex.equipment == selectedEquipment
            let dOk = selectedDifficulty == nil || ex.difficulty == selectedDifficulty
            let fOk = !onlyFavorites || ex.isFavorite
            let sOk = searchText.isEmpty || ex.name.localizedCaseInsensitiveContains(searchText)
            return mOk && eOk && dOk && fOk && sOk
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            filtersBar

            if showAnatomyPicker {
                AtletCard(padding: 12) {
                    AnatomicalMuscleMapView(
                        mode: .interactivePicker(selectedMuscle: $selectedMuscle),
                        gender: profiles.first?.gender ?? .male
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }

            if let addedToastName {
                InlineBannerView(
                    kind: .success,
                    title: "Добавлено в тренировку",
                    message: addedToastName
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }

            if filtered.isEmpty {
                ScrollView {
                    EmptyStateCard(
                        title: "Упражнения не найдены",
                        message: "Попробуйте сбросить фильтры или создайте собственное упражнение.",
                        systemImage: "magnifyingglass",
                        actionTitle: "Сбросить фильтры"
                    ) {
                        searchText = ""
                        selectedMuscle = nil
                        selectedEquipment = nil
                        selectedDifficulty = nil
                        onlyFavorites = false
                    }
                    .padding()
                }
                .background(Color.atletBackground)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filtered) { ex in
                            exerciseRowCard(ex)
                        }
                    }
                    .padding(AtletMetrics.screenPadding)
                }
                .background(Color.atletBackground)
            }
        }
        .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: showAnatomyPicker)
        .navigationTitle("Упражнения (\(filtered.count))")
        .searchable(text: $searchText, prompt: "Поиск по названию")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                        showAnatomyPicker.toggle()
                    }
                    HapticManager.shared.selection()
                } label: {
                    Image(systemName: showAnatomyPicker ? "figure.stand.line.dotted.figure.stand" : "figure.stand")
                        .foregroundStyle(showAnatomyPicker ? Color.atletAccent : Color.atletTextPrimary)
                }
                .accessibilityLabel("Интерактивная анатомическая карта")

                Button {
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
                .accessibilityLabel("Создать упражнение")
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateCustomExerciseView()
        }
    }

    private func exerciseRowCard(_ ex: ExerciseRecord) -> some View {
        let media = SeedMediaCatalog.shared.exerciseMedia(forKey: ex.key)
        return AtletCard(padding: 10) {
            HStack(spacing: 12) {
                NavigationLink {
                    ExerciseDetailView(exercise: ex)
                } label: {
                    HStack(spacing: 12) {
                        RetinaBundleImage(
                            relativePath: media.start,
                            fallbackSymbol: ex.equipment.systemImage,
                            maxPixelSize: 260,
                            contentMode: .fill
                        )
                        .frame(width: 72, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Text(ex.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.atletTextPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                if ex.isCustom {
                                    Text("Своё")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.atletInfo.opacity(0.15))
                                        .foregroundStyle(Color.atletInfo)
                                        .clipShape(Capsule())
                                }
                            }
                            Text("\(ex.primaryMuscle.shortName) • \(ex.equipment.displayName) • \(ex.difficulty.displayName)")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                    }
                }
                .buttonStyle(.plain)

                if ex.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(Color.atletWarning)
                }

                Button {
                    addToWorkout(ex)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.atletAccent)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Добавить в тренировку")
            }
        }
    }

    private func addToWorkout(_ ex: ExerciseRecord) {
        if !workoutManager.hasActiveSession {
            workoutManager.startQuickEmptyWorkout(settings: settingsList.first)
        }
        workoutManager.addExercise(ex, history: sessions)
        HapticManager.shared.success()
        addedToastName = ex.name
    }

    private var filtersBar: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Карта тела", isSelected: showAnatomyPicker, systemImage: "figure.stand") {
                        withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                            showAnatomyPicker.toggle()
                        }
                    }
                    FilterChip(title: "Избранное", isSelected: onlyFavorites, systemImage: "star.fill") {
                        onlyFavorites.toggle()
                    }
                    FilterChip(title: "Все мышцы", isSelected: selectedMuscle == nil) {
                        selectedMuscle = nil
                    }
                    ForEach(MuscleGroup.allCases) { muscle in
                        FilterChip(title: muscle.shortName, isSelected: selectedMuscle == muscle) {
                            selectedMuscle = (selectedMuscle == muscle) ? nil : muscle
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Любой инвентарь", isSelected: selectedEquipment == nil) {
                        selectedEquipment = nil
                    }
                    ForEach(Equipment.allCases) { eq in
                        FilterChip(title: eq.displayName, isSelected: selectedEquipment == eq) {
                            selectedEquipment = (selectedEquipment == eq) ? nil : eq
                        }
                    }
                    Divider().frame(height: 18)
                    ForEach(ExperienceLevel.allCases) { lvl in
                        FilterChip(title: lvl.displayName, isSelected: selectedDifficulty == lvl) {
                            selectedDifficulty = (selectedDifficulty == lvl) ? nil : lvl
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 8)
        .background(Color.atletSurface)
    }
}
