import Foundation

#if canImport(ActivityKit)
import ActivityKit

struct AtletWorkoutAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var currentExerciseName: String
        var currentSetIndex: Int
        var totalSetsInExercise: Int
        var restEndDate: Date?
        var isResting: Bool
        var workoutStartDate: Date
        var completedExercisesCount: Int
        var totalExercisesCount: Int
        var nextExerciseName: String? = nil
    }

    var workoutTitle: String
}
#endif
