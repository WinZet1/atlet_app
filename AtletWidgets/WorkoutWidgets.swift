import SwiftUI
import WidgetKit

struct AtletTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct AtletSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> AtletTimelineEntry {
        AtletTimelineEntry(date: Date(), snapshot: WidgetSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (AtletTimelineEntry) -> Void) {
        completion(AtletTimelineEntry(date: Date(), snapshot: WidgetSnapshotStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AtletTimelineEntry>) -> Void) {
        let entry = AtletTimelineEntry(date: Date(), snapshot: WidgetSnapshotStore.load())
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct NextWorkoutWidget: Widget {
    let kind = "AtletNextWorkoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Label("Следующая тренировка", systemImage: "dumbbell.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
                Text(entry.snapshot.nextWorkoutTitle)
                    .font(.headline)
                    .lineLimit(2)
                Text(entry.snapshot.activeProgramName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Следующая тренировка")
        .description("Показывает ближайшее запланированное занятие.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WeeklyScheduleWidget: Widget {
    let kind = "AtletWeeklyScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 8) {
                Text("Расписание на неделю")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
                Text(entry.snapshot.activeProgramName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("Выполнено \(entry.snapshot.workoutsThisWeek) из \(entry.snapshot.plannedWorkoutsPerWeek) занятий")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Расписание недели")
        .description("План тренировок на текущую неделю.")
        .supportedFamilies([.systemMedium])
    }
}

struct WeeklyCountWidget: Widget {
    let kind = "AtletWeeklyCountWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Text("За неделю")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Text("\(entry.snapshot.workoutsThisWeek) / \(entry.snapshot.plannedWorkoutsPerWeek)")
                    .font(.title.weight(.bold).monospacedDigit())
                    .foregroundStyle(.orange)
                Text("тренировок")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Тренировок за неделю")
        .description("Количество выполненных тренировок за неделю.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct LatestPRWidget: Widget {
    let kind = "AtletLatestPRWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Label("Личный рекорд", systemImage: "trophy.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.yellow)
                Text(entry.snapshot.latestPRValue)
                    .font(.title3.weight(.bold))
                Text(entry.snapshot.latestPRTitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Последний рекорд")
        .description("Отображает ваш недавний силовой рекорд.")
        .supportedFamilies([.systemSmall])
    }
}

struct TrainingCycleWidget: Widget {
    let kind = "AtletTrainingCycleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Text("Тренировочный цикл")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
                Text("Неделя \(entry.snapshot.currentCycleWeek) из \(entry.snapshot.totalCycleWeeks)")
                    .font(.headline)
                Text(entry.snapshot.cyclePhaseName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Текущий цикл")
        .description("Этап и неделя вашей программы тренировок.")
        .supportedFamilies([.systemSmall])
    }
}

struct PlannedMealsWidget: Widget {
    let kind = "AtletPlannedMealsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AtletSnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Label("План питания", systemImage: "fork.knife")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.green)
                ForEach(entry.snapshot.plannedMealsSummary.prefix(3), id: \.self) { meal in
                    Text(meal)
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Приёмы пищи")
        .description("Запланированные блюда на день.")
        .supportedFamilies([.systemMedium, .systemSmall])
    }
}
