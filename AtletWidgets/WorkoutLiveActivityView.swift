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

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AtletWorkoutAttributes.self) { context in
            // Lock screen banner
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(context.attributes.workoutTitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.orange)
                    Spacer()
                    Text(context.state.workoutStartDate, style: .timer)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Text(context.state.currentExerciseName)
                    .font(.headline)
                    .lineLimit(1)

                HStack {
                    Text("Подход \(context.state.currentSetIndex) из \(context.state.totalSetsInExercise)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if context.state.isResting, let endDate = context.state.restEndDate, endDate > Date() {
                        HStack(spacing: 8) {
                            Text("Отдых:")
                                .font(.caption2)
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
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.currentExerciseName)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.isResting, let endDate = context.state.restEndDate, endDate > Date() {
                        HStack {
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
                        Text("Упражнений выполнено: \(context.state.completedExercisesCount)/\(context.state.totalExercisesCount)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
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
