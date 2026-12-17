import SwiftUI
import WidgetKit

@main
struct AtletWidgetsBundle: WidgetBundle {
    var body: some Widget {
        NextWorkoutWidget()
        WeeklyScheduleWidget()
        WeeklyCountWidget()
        LatestPRWidget()
        TrainingCycleWidget()
        PlannedMealsWidget()
        WorkoutLiveActivity()
    }
}
