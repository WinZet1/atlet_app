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

            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(filtered) { program in
                        NavigationLink {
                            ProgramDetailView(program: program)
                        } label: {
                            AtletCard(padding: 0) {
                                VStack(alignment: .leading, spacing: 0) {
                                    ZStack(alignment: .topTrailing) {
                                        RetinaBundleImage(
                                            relativePath: SeedMediaCatalog.shared.programCover(for: program),
                                            fallbackSymbol: "figure.strengthtraining.traditional",
                                            maxPixelSize: 720,
                                            contentMode: .fill
                                        )
                                        .frame(height: 136)
                                        .frame(maxWidth: .infinity)
                                        .clipped()

                                        if program.isActive {
                                            Text("Активна")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(Color.atletSuccess)
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                                .padding(10)
                                        }
                                    }

                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(program.name)
                                            .font(.headline)
                                            .foregroundStyle(Color.atletTextPrimary)
                                            .multilineTextAlignment(.leading)

                                        Text(program.programDescription)
                                            .font(.caption)
                                            .foregroundStyle(Color.atletTextSecondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        HStack(spacing: 8) {
                                            Label("\(program.daysPerWeek) дн/нед", systemImage: "calendar")
                                            Text("•")
                                            Text("\(program.durationWeeks) нед.")
                                            Text("•")
                                            Text(program.difficulty.displayName)
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Color.atletAccent)
                                    }
                                    .padding(14)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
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
