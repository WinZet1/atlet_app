import SwiftData
import SwiftUI

struct ExerciseLibraryView: View {
    @Query(sort: \ExerciseRecord.name) private var exercises: [ExerciseRecord]
    @State private var searchText = ""
    @State private var selectedMuscle: MuscleGroup?
    @State private var selectedEquipment: Equipment?
    @State private var onlyFavorites = false
    @State private var showCreateSheet = false

    private var filtered: [ExerciseRecord] {
        exercises.filter { ex in
            let mOk = selectedMuscle == nil || ex.primaryMuscle == selectedMuscle
            let eOk = selectedEquipment == nil || ex.equipment == selectedEquipment
            let fOk = !onlyFavorites || ex.isFavorite
            let sOk = searchText.isEmpty || ex.name.localizedCaseInsensitiveContains(searchText)
            return mOk && eOk && fOk && sOk
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            filtersBar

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
                        onlyFavorites = false
                    }
                    .padding()
                }
                .background(Color.atletBackground)
            } else {
                List(filtered) { ex in
                    NavigationLink {
                        ExerciseDetailView(exercise: ex)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: ex.equipment.systemImage)
                                .font(.title3)
                                .foregroundStyle(Color.atletAccent)
                                .frame(width: 34, height: 34)
                                .background(Color.atletAccent.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(ex.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(Color.atletTextPrimary)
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
                                Text("\(ex.primaryMuscle.displayName) • \(ex.equipment.displayName) • \(ex.difficulty.displayName)")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            Spacer()
                            if ex.isFavorite {
                                Image(systemName: "star.fill")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletWarning)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Упражнения (\(filtered.count))")
        .searchable(text: $searchText, prompt: "Поиск по названию")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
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

    private var filtersBar: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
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
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 8)
        .background(Color.atletSurface)
    }
}
