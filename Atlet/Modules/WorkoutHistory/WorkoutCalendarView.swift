import SwiftUI

struct WorkoutCalendarView: View {
    let sessions: [WorkoutSessionRecord]
    let preferredDays: [DayOfWeek]
    @Binding var selectedDate: Date?

    @State private var displayedMonth: Date = Date()

    private let calendar = Calendar.current
    private let weekdays = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    private enum DayStatus {
        case completed
        case planned
        case missed
        case rest

        var color: Color {
            switch self {
            case .completed: return .atletSuccess
            case .planned: return .atletInfo
            case .missed: return .atletDanger
            case .rest: return .atletSecondarySurface
            }
        }
    }

    var body: some View {
        AtletCard {
            VStack(spacing: 12) {
                HStack {
                    Button {
                        shiftMonth(-1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .padding(6)
                    }
                    Spacer()
                    Text(monthTitle)
                        .font(.headline)
                    Spacer()
                    Button {
                        shiftMonth(1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .padding(6)
                    }
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                    ForEach(weekdays, id: \.self) { wd in
                        Text(wd)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.atletTextSecondary)
                    }

                    ForEach(Array(monthCells().enumerated()), id: \.offset) { _, date in
                        if let date {
                            dayCell(for: date)
                        } else {
                            Color.clear.frame(height: 34)
                        }
                    }
                }

                HStack(spacing: 12) {
                    legendDot("Выполнена", color: .atletSuccess)
                    legendDot("По плану", color: .atletInfo)
                    legendDot("Пропущена", color: .atletDanger)
                    legendDot("Отдых", color: .atletSecondarySurface)
                }
                .font(.caption2)
            }
        }
    }

    @ViewBuilder
    private func dayCell(for date: Date) -> some View {
        let status = statusFor(date: date)
        let isSelected = selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        let dayNum = calendar.component(.day, from: date)

        Button {
            if isSelected {
                selectedDate = nil
            } else {
                selectedDate = date
            }
            HapticManager.shared.selection()
        } label: {
            Text("\(dayNum)")
                .font(.caption.weight(status == .rest ? .regular : .bold).monospacedDigit())
                .frame(width: 34, height: 34)
                .background(status.color.opacity(status == .rest ? 0.65 : 0.22))
                .foregroundStyle(status == .rest ? Color.atletTextSecondary : status.color)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(isSelected ? Color.atletAccent : Color.clear, lineWidth: 2)
                )
        }
        .buttonStyle(.plain)
    }

    private func legendDot(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color.opacity(color == .atletSecondarySurface ? 0.9 : 0.35))
                .overlay(Circle().stroke(color, lineWidth: 1))
                .frame(width: 9, height: 9)
            Text(title)
                .foregroundStyle(Color.atletTextSecondary)
        }
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: displayedMonth).capitalized
    }

    private func shiftMonth(_ offset: Int) {
        if let next = calendar.date(byAdding: .month, value: offset, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func monthCells() -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: displayedMonth),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) else {
            return []
        }

        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        // Monday-first offset (1=Sun -> 6, 2=Mon -> 0, ...)
        let leadingEmpties = (firstWeekday + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leadingEmpties)

        for day in range {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                cells.append(d)
            }
        }
        return cells
    }

    private func statusFor(date: Date) -> DayStatus {
        let hasSession = sessions.contains { calendar.isDate($0.finishedAt, inSameDayAs: date) }
        if hasSession { return .completed }

        let weekday = calendar.component(.weekday, from: date)
        let isPlannedDay = preferredDays.contains { $0.calendarWeekday == weekday }
        if !isPlannedDay { return .rest }

        let startOfToday = calendar.startOfDay(for: Date())
        let startOfTarget = calendar.startOfDay(for: date)
        if startOfTarget >= startOfToday {
            return .planned
        }
        // Only mark missed within the past 60 days so old past dates remain clean
        if let twoMonthsAgo = calendar.date(byAdding: .day, value: -60, to: startOfToday), startOfTarget >= twoMonthsAgo {
            return .missed
        }
        return .rest
    }
}
