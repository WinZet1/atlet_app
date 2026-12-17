import Foundation

#if FULL_CAPABILITIES && canImport(ActivityKit)
import ActivityKit
import WidgetKit
#endif

@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private init() {}

    #if FULL_CAPABILITIES && canImport(ActivityKit)
    private var currentActivity: Activity<AtletWorkoutAttributes>?
    #endif

    func startWorkoutActivity(
        workoutTitle: String,
        exerciseName: String,
        setIndex: Int,
        totalSets: Int,
        workoutStartDate: Date,
        totalExercises: Int
    ) {
        #if FULL_CAPABILITIES && canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = AtletWorkoutAttributes(workoutTitle: workoutTitle)
        let state = AtletWorkoutAttributes.ContentState(
            currentExerciseName: exerciseName,
            currentSetIndex: setIndex,
            totalSetsInExercise: totalSets,
            restEndDate: nil,
            isResting: false,
            workoutStartDate: workoutStartDate,
            completedExercisesCount: 0,
            totalExercisesCount: totalExercises
        )
        let content = ActivityContent(state: state, staleDate: nil)
        currentActivity = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        #else
        let _ = (workoutTitle, exerciseName, setIndex, totalSets, workoutStartDate, totalExercises)
        #endif
    }

    func updateWorkoutActivity(
        exerciseName: String,
        setIndex: Int,
        totalSets: Int,
        restEndDate: Date?,
        workoutStartDate: Date,
        completedExercises: Int,
        totalExercises: Int
    ) {
        #if FULL_CAPABILITIES && canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        let state = AtletWorkoutAttributes.ContentState(
            currentExerciseName: exerciseName,
            currentSetIndex: setIndex,
            totalSetsInExercise: totalSets,
            restEndDate: restEndDate,
            isResting: restEndDate != nil && (restEndDate ?? Date()) > Date(),
            workoutStartDate: workoutStartDate,
            completedExercisesCount: completedExercises,
            totalExercisesCount: totalExercises
        )
        Task {
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
        #else
        let _ = (exerciseName, setIndex, totalSets, restEndDate, workoutStartDate, completedExercises, totalExercises)
        #endif
    }

    func endWorkoutActivity() {
        #if FULL_CAPABILITIES && canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        currentActivity = nil
        #endif
    }

    func reloadAllWidgets() {
        #if FULL_CAPABILITIES && canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
