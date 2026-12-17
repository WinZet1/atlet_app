import SwiftData
import SwiftUI

struct WorkoutHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessions: [WorkoutSessionRecord]
    @Query private var profiles: [UserProfile]

    @State private var selectedCalendarDate: Date?

    private var preferredDays: [DayOfWeek] {
        profiles.first?.preferredDays ?? [.mon, .wed, .fri]
    }

    private var displayedSessions: [WorkoutSessionRecord] {
        guard let selectedCalendarDate else { return sessions }
        return sessions.filter { Calendar.current.isDate($0.finishedAt, inSameDayAs: selectedCalendarDate) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                WorkoutCalendarView(
                    sessions: sessions,
                    preferredDays: preferredDays,
                    selectedDate: $selectedCalendarDate
                )

                HStack {
                    SectionHeaderView(
                        title: selectedCalendarDate == nil
                            ? "История тренировок (\(displayedSessions.count))"
                            : "За \(selectedCalendarDate!.formatted(date: .abbreviated, time: .omitted))"
                    )
                    if selectedCalendarDate != nil {
                        Button("Все") { selectedCalendarDate = nil }
                            .font(.subheadline.weight(.semibold))
                    }
                }

                if displayedSessions.isEmpty {
                    EmptyStateCard(
                        title: "Записей не найдено",
                        message: "Завершите тренировку, чтобы она появилась в дневнике и календаре.",
                        systemImage: "calendar.badge.clock"
                    )
                } else {
                    ForEach(displayedSessions) { session in
                        NavigationLink {
                            WorkoutSessionDetailView(session: session)
                        } label: {
                            AtletCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(session.dayName)
                                            .font(.headline)
                                            .foregroundStyle(Color.atletTextPrimary)
                                        Spacer()
                                        Text(session.finishedAt.formatted(date: .abbreviated, time: .omitted))
                                            .font(.caption)
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }

                                    Text(session.programNameSnapshot)
                                        .font(.caption)
                                        .foregroundStyle(Color.atletAccent)

                                    HStack(spacing: 12) {
                                        Label("\(session.durationSeconds / 60) мин", systemImage: "clock")
                                        Label("\(Int(session.totalVolumeKg.rounded())) кг", systemImage: "scalemass")
                                        if session.personalRecordsCount > 0 {
                                            Label("\(session.personalRecordsCount) рек.", systemImage: "trophy.fill")
                                                .foregroundStyle(Color.atletWarning)
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                modelContext.delete(session)
                                try? modelContext.save()
                            } label: {
                                Label("Удалить запись", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle("Дневник тренировок")
    }
}
