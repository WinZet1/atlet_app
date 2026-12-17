import SwiftData
import SwiftUI

struct ProgramCatalogView: View {
    @Query(sort: \WorkoutProgramRecord.name) private var programs: [WorkoutProgramRecord]
    @Query private var profiles: [UserProfile]

    @State private var searchText = ""
    @State private var selectedLevel: ExperienceLevel?
    @State private var selectedDays: Int?
    @State private var selectedDuration: Int?

    private var isMinor: Bool { profiles.first?.isMinor ?? false }

    private var filtered: [WorkoutProgramRecord] {
        programs.filter { prog in
            if isMinor && prog.adultOnly { return false }
            let lvlOk = selectedLevel == nil || prog.difficulty == selectedLevel
            let daysOk = selectedDays == nil || prog.daysPerWeek == selectedDays
            let durOk = selectedDuration == nil || prog.durationWeeks == selectedDuration
            let txtOk = searchText.isEmpty || prog.name.localizedCaseInsensitiveContains(searchText) || prog.programDescription.localizedCaseInsensitiveContains(searchText)
            return lvlOk && daysOk && durOk && txtOk
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            filtersBar

            List(filtered) { program in
                NavigationLink {
                    ProgramDetailView(program: program)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(program.name)
                                .font(.headline)
                                .foregroundStyle(Color.atletTextPrimary)
                            Spacer()
                            if program.isActive {
                                Text("Активна")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.atletSuccess.opacity(0.16))
                                    .foregroundStyle(Color.atletSuccess)
                                    .clipShape(Capsule())
                            }
                        }

                        Text(program.programDescription)
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)
                            .lineLimit(2)

                        HStack(spacing: 8) {
                            Label("\(program.daysPerWeek) дн/нед", systemImage: "calendar")
                            Text("•")
                            Text("\(program.durationWeeks) нед.")
                            Text("•")
                            Text(program.difficulty.displayName)
                        }
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.atletAccent)
                    }
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.plain)
        }
        .navigationTitle("Программы (\(filtered.count))")
        .searchable(text: $searchText, prompt: "Поиск программы")
    }

    private var filtersBar: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Любой уровень", isSelected: selectedLevel == nil) {
                        selectedLevel = nil
                    }
                    ForEach(ExperienceLevel.allCases) { lvl in
                        FilterChip(title: lvl.displayName, isSelected: selectedLevel == lvl) {
                            selectedLevel = (selectedLevel == lvl) ? nil : lvl
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Любые дни", isSelected: selectedDays == nil) {
                        selectedDays = nil
                    }
                    ForEach([2, 3, 4, 5, 6], id: \.self) { d in
                        FilterChip(title: "\(d) дн/нед", isSelected: selectedDays == d) {
                            selectedDays = (selectedDays == d) ? nil : d
                        }
                    }
                    Divider().frame(height: 18)
                    ForEach([4, 6, 8, 12], id: \.self) { w in
                        FilterChip(title: "\(w) нед.", isSelected: selectedDuration == w) {
                            selectedDuration = (selectedDuration == w) ? nil : w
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
