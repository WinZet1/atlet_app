import SwiftUI

struct AnatomicalMuscleMapView: View {
    enum DisplayMode {
        case exerciseFocus(primary: MuscleGroup, secondary: [MuscleGroup])
        case weeklyVolume(setsByMuscle: [MuscleGroup: Double], selectedMuscle: Binding<MuscleGroup?>)
    }

    let mode: DisplayMode
    @State private var showBackSide = false

    private let frontMuscles: [MuscleGroup] = [
        .frontDelts, .sideDelts, .chest, .biceps, .forearms, .abs, .core, .quads
    ]

    private let backMuscles: [MuscleGroup] = [
        .rearDelts, .upperBack, .lats, .triceps, .glutes, .hamstrings, .calves
    ]

    var body: some View {
        VStack(spacing: 12) {
            Picker("Ракурс", selection: $showBackSide) {
                Text("Спереди").tag(false)
                Text("Сзади").tag(true)
            }
            .pickerStyle(.segmented)

            HStack(spacing: 16) {
                bodyFigure
                    .frame(width: 155, height: 245)

                VStack(alignment: .leading, spacing: 6) {
                    Text(showBackSide ? "Мышцы задней цепи" : "Мышцы передней цепи")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.atletTextSecondary)

                    ForEach(showBackSide ? backMuscles : frontMuscles) { muscle in
                        muscleLegendRow(for: muscle)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if case .weeklyVolume = mode {
                Text("Карта показывает распределение выполненных подходов за последние 7 дней (основная группа = 1 подход, дополнительная = 0.5). Это объём стимула, а не точное измерение роста или восстановления.")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func muscleLegendRow(for muscle: MuscleGroup) -> some View {
        let color = fillColor(for: muscle)
        let isActive = isHighlighted(muscle)

        Button {
            if case .weeklyVolume(_, let selectedBinding) = mode {
                HapticManager.shared.selection()
                selectedBinding.wrappedValue = (selectedBinding.wrappedValue == muscle) ? nil : muscle
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                Text(muscle.shortName)
                    .font(.caption.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Color.atletTextPrimary : Color.atletTextSecondary)
                Spacer()
                if case .weeklyVolume(let setsMap, _) = mode {
                    let count = setsMap[muscle] ?? 0
                    Text(count > 0 ? String(format: "%.0f", count) : "0")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(count > 0 ? Color.atletTextPrimary : Color.atletTextSecondary)
                }
            }
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }

    private var bodyFigure: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // Base silhouette
                Circle()
                    .fill(Color.atletSecondarySurface)
                    .frame(width: w * 0.22, height: w * 0.22)
                    .position(x: w * 0.5, y: h * 0.08)

                // Neck & torso outline
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.atletSecondarySurface)
                    .frame(width: w * 0.42, height: h * 0.36)
                    .position(x: w * 0.5, y: h * 0.34)

                // Pelvis
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.atletSecondarySurface)
                    .frame(width: w * 0.36, height: h * 0.11)
                    .position(x: w * 0.5, y: h * 0.53)

                if !showBackSide {
                    frontMuscleOverlays(w: w, h: h)
                } else {
                    backMuscleOverlays(w: w, h: h)
                }
            }
        }
    }

    @ViewBuilder
    private func frontMuscleOverlays(w: CGFloat, h: CGFloat) -> some View {
        // Shoulders (Front & Side Delts)
        Group {
            Capsule()
                .fill(fillColor(for: .frontDelts))
                .frame(width: w * 0.13, height: h * 0.08)
                .position(x: w * 0.24, y: h * 0.21)
            Capsule()
                .fill(fillColor(for: .frontDelts))
                .frame(width: w * 0.13, height: h * 0.08)
                .position(x: w * 0.76, y: h * 0.21)

            Capsule()
                .fill(fillColor(for: .sideDelts))
                .frame(width: w * 0.08, height: h * 0.07)
                .position(x: w * 0.18, y: h * 0.22)
            Capsule()
                .fill(fillColor(for: .sideDelts))
                .frame(width: w * 0.08, height: h * 0.07)
                .position(x: w * 0.82, y: h * 0.22)
        }

        // Chest
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 6)
                .fill(fillColor(for: .chest))
                .frame(width: w * 0.17, height: h * 0.10)
            RoundedRectangle(cornerRadius: 6)
                .fill(fillColor(for: .chest))
                .frame(width: w * 0.17, height: h * 0.10)
        }
        .position(x: w * 0.5, y: h * 0.24)

        // Abs & Core
        RoundedRectangle(cornerRadius: 6)
            .fill(fillColor(for: .abs))
            .frame(width: w * 0.17, height: h * 0.16)
            .position(x: w * 0.5, y: h * 0.39)

        Group {
            RoundedRectangle(cornerRadius: 4)
                .fill(fillColor(for: .core))
                .frame(width: w * 0.07, height: h * 0.15)
                .position(x: w * 0.36, y: h * 0.40)
            RoundedRectangle(cornerRadius: 4)
                .fill(fillColor(for: .core))
                .frame(width: w * 0.07, height: h * 0.15)
                .position(x: w * 0.64, y: h * 0.40)
        }

        // Biceps & Forearms
        Group {
            Capsule()
                .fill(fillColor(for: .biceps))
                .frame(width: w * 0.09, height: h * 0.11)
                .position(x: w * 0.20, y: h * 0.31)
            Capsule()
                .fill(fillColor(for: .biceps))
                .frame(width: w * 0.09, height: h * 0.11)
                .position(x: w * 0.80, y: h * 0.31)

            Capsule()
                .fill(fillColor(for: .forearms))
                .frame(width: w * 0.075, height: h * 0.11)
                .position(x: w * 0.17, y: h * 0.44)
            Capsule()
                .fill(fillColor(for: .forearms))
                .frame(width: w * 0.075, height: h * 0.11)
                .position(x: w * 0.83, y: h * 0.44)
        }

        // Quads & Calves front silhouette
        Group {
            Capsule()
                .fill(fillColor(for: .quads))
                .frame(width: w * 0.15, height: h * 0.22)
                .position(x: w * 0.40, y: h * 0.67)
            Capsule()
                .fill(fillColor(for: .quads))
                .frame(width: w * 0.15, height: h * 0.22)
                .position(x: w * 0.60, y: h * 0.67)

            Capsule()
                .fill(Color.atletSecondarySurface)
                .frame(width: w * 0.10, height: h * 0.16)
                .position(x: w * 0.40, y: h * 0.88)
            Capsule()
                .fill(Color.atletSecondarySurface)
                .frame(width: w * 0.10, height: h * 0.16)
                .position(x: w * 0.60, y: h * 0.88)
        }
    }

    @ViewBuilder
    private func backMuscleOverlays(w: CGFloat, h: CGFloat) -> some View {
        // Upper Back / Traps
        RoundedRectangle(cornerRadius: 8)
            .fill(fillColor(for: .upperBack))
            .frame(width: w * 0.26, height: h * 0.13)
            .position(x: w * 0.5, y: h * 0.23)

        // Rear Delts
        Group {
            Capsule()
                .fill(fillColor(for: .rearDelts))
                .frame(width: w * 0.11, height: h * 0.07)
                .position(x: w * 0.23, y: h * 0.21)
            Capsule()
                .fill(fillColor(for: .rearDelts))
                .frame(width: w * 0.11, height: h * 0.07)
                .position(x: w * 0.77, y: h * 0.21)
        }

        // Lats
        Group {
            RoundedRectangle(cornerRadius: 6)
                .fill(fillColor(for: .lats))
                .frame(width: w * 0.14, height: h * 0.15)
                .position(x: w * 0.37, y: h * 0.33)
            RoundedRectangle(cornerRadius: 6)
                .fill(fillColor(for: .lats))
                .frame(width: w * 0.14, height: h * 0.15)
                .position(x: w * 0.63, y: h * 0.33)
        }

        // Triceps
        Group {
            Capsule()
                .fill(fillColor(for: .triceps))
                .frame(width: w * 0.09, height: h * 0.12)
                .position(x: w * 0.20, y: h * 0.32)
            Capsule()
                .fill(fillColor(for: .triceps))
                .frame(width: w * 0.09, height: h * 0.12)
                .position(x: w * 0.80, y: h * 0.32)
        }

        // Glutes
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 10)
                .fill(fillColor(for: .glutes))
                .frame(width: w * 0.17, height: h * 0.11)
            RoundedRectangle(cornerRadius: 10)
                .fill(fillColor(for: .glutes))
                .frame(width: w * 0.17, height: h * 0.11)
        }
        .position(x: w * 0.5, y: h * 0.54)

        // Hamstrings
        Group {
            Capsule()
                .fill(fillColor(for: .hamstrings))
                .frame(width: w * 0.14, height: h * 0.18)
                .position(x: w * 0.40, y: h * 0.70)
            Capsule()
                .fill(fillColor(for: .hamstrings))
                .frame(width: w * 0.14, height: h * 0.18)
                .position(x: w * 0.60, y: h * 0.70)
        }

        // Calves
        Group {
            Capsule()
                .fill(fillColor(for: .calves))
                .frame(width: w * 0.10, height: h * 0.15)
                .position(x: w * 0.40, y: h * 0.88)
            Capsule()
                .fill(fillColor(for: .calves))
                .frame(width: w * 0.10, height: h * 0.15)
                .position(x: w * 0.60, y: h * 0.88)
        }
    }

    private func isHighlighted(_ muscle: MuscleGroup) -> Bool {
        switch mode {
        case .exerciseFocus(let primary, let secondary):
            return muscle == primary || secondary.contains(muscle)
        case .weeklyVolume(let setsMap, _):
            return (setsMap[muscle] ?? 0) > 0
        }
    }

    private func fillColor(for muscle: MuscleGroup) -> Color {
        switch mode {
        case .exerciseFocus(let primary, let secondary):
            if muscle == primary {
                return .atletAccent
            } else if secondary.contains(muscle) {
                return .atletWarning.opacity(0.75)
            } else {
                return Color.atletSecondarySurface.opacity(0.95)
            }
        case .weeklyVolume(let setsMap, let selected):
            let sets = setsMap[muscle] ?? 0
            let isSelected = selected.wrappedValue == muscle
            if sets <= 0 {
                return isSelected ? Color.atletInfo.opacity(0.45) : Color.atletSecondarySurface
            }
            let intensity = min(1.0, max(0.28, sets / 14.0))
            return isSelected ? Color.atletInfo : Color.atletAccent.opacity(intensity)
        }
    }
}
