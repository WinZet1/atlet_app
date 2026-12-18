import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct SkipRestTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Пропустить отдых"

    func perform() async throws -> some IntentResult {
        for activity in Activity<AtletWorkoutAttributes>.activities {
            var state = activity.content.state
            state.isResting = false
            state.restEndDate = nil
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        return .result()
    }
}

struct ExtendRestTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Добавить 15 секунд отдыха"

    func perform() async throws -> some IntentResult {
        for activity in Activity<AtletWorkoutAttributes>.activities {
            var state = activity.content.state
            let base = state.restEndDate ?? Date()
            state.restEndDate = base.addingTimeInterval(15)
            state.isResting = true
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        return .result()
    }
}

struct NextSetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Следующий подход"

    func perform() async throws -> some IntentResult {
        for activity in Activity<AtletWorkoutAttributes>.activities {
            var state = activity.content.state
            state.isResting = false
            state.restEndDate = nil
            state.currentSetIndex = min(state.totalSetsInExercise, state.currentSetIndex + 1)
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        return .result()
    }
}

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AtletWorkoutAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(context.attributes.workoutTitle, systemImage: "dumbbell.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                    Spacer()
                    Text(context.state.workoutStartDate, style: .timer)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Text(context.state.currentExerciseName)
                    .font(.headline)
                    .lineLimit(1)

                if let nextName = context.state.nextExerciseName, !nextName.isEmpty {
                    Text("След.: \(nextName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack {
                    Text("Подход \(context.state.currentSetIndex) из \(context.state.totalSetsInExercise)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if context.state.isResting, let endDate = context.state.restEndDate, endDate > Date() {
                        HStack(spacing: 6) {
                            Text("Отдых")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(timerInterval: Date()...endDate, countsDown: true)
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(.orange)
                            Button(intent: ExtendRestTimerIntent()) {
                                Text("+15с")
                                    .font(.caption2.weight(.bold))
                            }
                            .buttonStyle(.bordered)
                            Button(intent: SkipRestTimerIntent()) {
                                Image(systemName: "forward.fill")
                                    .font(.caption2)
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        Button(intent: NextSetIntent()) {
                            Label("След. подход", systemImage: "checkmark.circle.fill")
                                .font(.caption2.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(14)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Подход \(context.state.currentSetIndex)/\(context.state.totalSetsInExercise)")
                        .font(.caption2.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.workoutStartDate, style: .timer)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.state.currentExerciseName)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                        if let nextName = context.state.nextExerciseName, !nextName.isEmpty {
                            Text("Далее: \(nextName)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.isResting, let endDate = context.state.restEndDate, endDate > Date() {
                        HStack(spacing: 8) {
                            Text("Отдых:")
                                .font(.caption2)
                            Text(timerInterval: Date()...endDate, countsDown: true)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.orange)
                            Spacer()
                            Button(intent: ExtendRestTimerIntent()) {
                                Text("+15с")
                            }
                            Button(intent: SkipRestTimerIntent()) {
                                Text("Готово")
                            }
                        }
                    } else {
                        HStack {
                            Text("Упражнений: \(context.state.completedExercisesCount)/\(context.state.totalExercisesCount)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(intent: NextSetIntent()) {
                                Text("След. подход")
                                    .font(.caption2.weight(.bold))
                            }
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                if context.state.isResting, let endDate = context.state.restEndDate, endDate > Date() {
                    Text(timerInterval: Date()...endDate, countsDown: true)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.orange)
                } else {
                    Text("\(context.state.currentSetIndex)/\(context.state.totalSetsInExercise)")
                        .font(.caption2.monospacedDigit())
                }
            } minimal: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(.orange)
            }
        }
    }
}
