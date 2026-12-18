import SwiftUI

struct AnatomicalMuscleMapView: View {
    enum DisplayMode {
        case exerciseFocus(primary: MuscleGroup, secondary: [MuscleGroup])
        case weeklyVolume(setsByMuscle: [MuscleGroup: Double], selectedMuscle: Binding<MuscleGroup?>)
        case interactivePicker(selectedMuscle: Binding<MuscleGroup?>)
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let mode: DisplayMode
    var gender: GenderOption = .male

    @State private var showBackSide = false

    private let frontMuscles: [MuscleGroup] = [
        .frontDelts, .sideDelts, .chest, .biceps, .forearms, .abs, .core, .quads
    ]

    private let backMuscles: [MuscleGroup] = [
        .rearDelts, .upperBack, .lats, .triceps, .glutes, .hamstrings, .calves
    ]

    var body: some View {
        VStack(spacing: 12) {
            Picker("Ракурс", selection: $showBackSide.animation(AtletAnimation.snappy(reduceMotion: reduceMotion))) {
                Text("Спереди").tag(false)
                Text("Сзади").tag(true)
            }
            .pickerStyle(.segmented)
            .onChange(of: showBackSide) { _, _ in
                HapticManager.shared.selection()
            }

            HStack(alignment: .center, spacing: 14) {
                vectorAnatomyCanvas
                    .frame(width: 158, height: 278)

                VStack(alignment: .leading, spacing: 5) {
                    Text(showBackSide ? "Задняя цепь" : "Передняя цепь")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.atletTextSecondary)

                    ForEach(showBackSide ? backMuscles : frontMuscles) { muscle in
                        muscleLegendRow(for: muscle)
                    }

                    if case .exerciseFocus = mode {
                        Divider().padding(.vertical, 3)
                        HStack(spacing: 10) {
                            legendDot(title: "Основная", color: .atletMusclePrimary)
                            legendDot(title: "Доп.", color: .atletMuscleSecondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if case .weeklyVolume = mode {
                Text("Нажмите на мышцу или строку для фильтра. Основная группа = 1 подход, дополнительная = 0.5 за последние 7 дней.")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if case .interactivePicker = mode {
                Text("Нажмите на любую мышцу на схеме или в списке справа, чтобы отфильтровать упражнения.")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            autoOrientToPrimaryMuscleIfNeeded()
        }
    }

    private func legendDot(title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.atletTextSecondary)
        }
    }

    @ViewBuilder
    private func muscleLegendRow(for muscle: MuscleGroup) -> some View {
        let color = fillColor(for: muscle)
        let isActive = isHighlighted(muscle)

        Button {
            toggleSelectedMuscle(muscle)
        } label: {
            HStack(spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                Text(muscle.shortName)
                    .font(.caption.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Color.atletTextPrimary : Color.atletTextSecondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if case .weeklyVolume(let setsMap, _) = mode {
                    let count = setsMap[muscle] ?? 0
                    Text(count > 0 ? String(format: "%.0f", count) : "0")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(count > 0 ? Color.atletTextPrimary : Color.atletTextSecondary)
                }
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 6)
            .background(isSelectedMuscle(muscle) ? Color.atletAccent.opacity(0.12) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var vectorAnatomyCanvas: some View {
        let atlas = AnatomyAtlasLoader.shared.atlas(gender: gender, isBack: showBackSide)
        let isDark = colorScheme == .dark

        return GeometryReader { geo in
            Canvas { context, size in
                guard let atlas else { return }
                let transform = fitTransform(viewBox: atlas.viewBox, in: size)

                withUnsafePointer(to: transform) { transformPtr in
                    // 1. Subtle anatomical body outline & neutral silhouette
                    if let outline = atlas.outlinePath.copy(using: transformPtr) {
                        let baseFill = isDark
                            ? Color(red: 0.17, green: 0.19, blue: 0.24)
                            : Color(red: 0.89, green: 0.91, blue: 0.94)
                        let borderColor = isDark
                            ? Color.white.opacity(0.14)
                            : Color.black.opacity(0.14)
                        context.fill(Path(outline), with: .color(baseFill))
                        context.stroke(Path(outline), with: .color(borderColor), lineWidth: 1.0)
                    }

                    // 2. Neutral layers (skin, tendon, stabilizer, hair)
                    for layer in atlas.neutralLayers {
                        guard let cg = layer.path.copy(using: transformPtr) else { continue }
                        let fill: Color
                        switch layer.role {
                        case "hair":
                            fill = isDark ? Color(white: 0.28) : Color(white: 0.72)
                        case "tendon":
                            fill = isDark ? Color.white.opacity(0.13) : Color.black.opacity(0.08)
                        case "stabilizer":
                            fill = isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.05)
                        default:
                            fill = isDark ? Color(red: 0.22, green: 0.24, blue: 0.30) : Color(red: 0.94, green: 0.95, blue: 0.97)
                        }
                        context.fill(Path(cg), with: .color(fill))
                    }

                    // 3. All muscle groups in anatomical layer order
                    let muscleBorder = isDark ? Color.black.opacity(0.35) : Color.white.opacity(0.65)
                    let sortedKeys = atlas.muscles.keys.sorted { $0.rawValue < $1.rawValue }
                    for muscle in sortedKeys {
                        guard let shapes = atlas.muscles[muscle] else { continue }
                        let color = fillColor(for: muscle)
                        for shape in shapes {
                            guard let transformed = shape.path.copy(using: transformPtr) else { continue }
                            context.drawLayer { layerCtx in
                                if let clipRaw = shape.clipPolygon,
                                   let clipTransformed = clipRaw.copy(using: transformPtr) {
                                    layerCtx.clip(to: Path(clipTransformed))
                                }
                                let p = Path(transformed)
                                layerCtx.fill(p, with: .color(color))
                                layerCtx.stroke(p, with: .color(muscleBorder), lineWidth: 0.75)
                            }
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                guard let atlas else { return }
                let hitMuscle = hitTestMuscle(at: location, in: geo.size, atlas: atlas)
                if let hitMuscle {
                    toggleSelectedMuscle(hitMuscle)
                }
            }
        }
    }

    private func fitTransform(viewBox: CGRect, in size: CGSize) -> CGAffineTransform {
        guard viewBox.width > 0, viewBox.height > 0, size.width > 0, size.height > 0 else {
            return .identity
        }
        let scaleX = size.width / viewBox.width
        let scaleY = size.height / viewBox.height
        let scale = min(scaleX, scaleY)
        let renderedW = viewBox.width * scale
        let renderedH = viewBox.height * scale
        let dx = (size.width - renderedW) / 2.0 - viewBox.minX * scale
        let dy = (size.height - renderedH) / 2.0 - viewBox.minY * scale
        return CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
    }

    private func hitTestMuscle(at point: CGPoint, in size: CGSize, atlas: AnatomySideAtlas) -> MuscleGroup? {
        let t = fitTransform(viewBox: atlas.viewBox, in: size)
        let inverted = t.inverted()
        let svgPt = point.applying(inverted)

        for (muscle, shapes) in atlas.muscles {
            for shape in shapes {
                if let clip = shape.clipPolygon, !clip.contains(svgPt) {
                    continue
                }
                if shape.path.contains(svgPt) {
                    return muscle
                }
            }
        }
        return nil
    }

    private func autoOrientToPrimaryMuscleIfNeeded() {
        if case .exerciseFocus(let primary, _) = mode {
            if backMuscles.contains(primary) && !frontMuscles.contains(primary) {
                showBackSide = true
            }
        }
    }

    private func toggleSelectedMuscle(_ muscle: MuscleGroup) {
        switch mode {
        case .weeklyVolume(_, let selectedBinding):
            HapticManager.shared.selection()
            selectedBinding.wrappedValue = (selectedBinding.wrappedValue == muscle) ? nil : muscle
        case .interactivePicker(let selectedBinding):
            HapticManager.shared.selection()
            selectedBinding.wrappedValue = (selectedBinding.wrappedValue == muscle) ? nil : muscle
        case .exerciseFocus:
            break
        }
    }

    private func isSelectedMuscle(_ muscle: MuscleGroup) -> Bool {
        switch mode {
        case .weeklyVolume(_, let selected):
            return selected.wrappedValue == muscle
        case .interactivePicker(let selected):
            return selected.wrappedValue == muscle
        case .exerciseFocus:
            return false
        }
    }

    private func isHighlighted(_ muscle: MuscleGroup) -> Bool {
        switch mode {
        case .exerciseFocus(let primary, let secondary):
            return muscle == primary || secondary.contains(muscle)
        case .weeklyVolume(let setsMap, let selected):
            return (setsMap[muscle] ?? 0) > 0 || selected.wrappedValue == muscle
        case .interactivePicker(let selected):
            return selected.wrappedValue == muscle
        }
    }

    private func fillColor(for muscle: MuscleGroup) -> Color {
        let inactiveFill = colorScheme == .dark
            ? Color(red: 0.25, green: 0.28, blue: 0.35)
            : Color(red: 0.78, green: 0.81, blue: 0.86)

        switch mode {
        case .exerciseFocus(let primary, let secondary):
            if muscle == primary {
                return .atletMusclePrimary
            } else if secondary.contains(muscle) {
                return .atletMuscleSecondary.opacity(0.82)
            } else {
                return inactiveFill
            }
        case .weeklyVolume(let setsMap, let selected):
            let sets = setsMap[muscle] ?? 0
            if selected.wrappedValue == muscle {
                return .atletInfo
            }
            if sets <= 0 {
                return inactiveFill
            }
            let intensity = min(1.0, max(0.32, sets / 14.0))
            return Color.atletMusclePrimary.opacity(intensity)
        case .interactivePicker(let selected):
            if selected.wrappedValue == muscle {
                return .atletMusclePrimary
            }
            return inactiveFill
        }
    }
}
