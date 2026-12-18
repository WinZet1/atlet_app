import SwiftUI

struct ExerciseVisualDemoView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let exerciseKey: String
    let equipmentFallbackIcon: String
    var height: CGFloat = 220

    @State private var showingEndPhase = false
    @State private var isAutoLooping = true

    private var mediaPaths: (start: String?, end: String?) {
        SeedMediaCatalog.shared.exerciseMedia(forKey: exerciseKey)
    }

    var body: some View {
        let paths = mediaPaths
        let activePath = showingEndPhase ? (paths.end ?? paths.start) : (paths.start ?? paths.end)

        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.atletSecondarySurface)

            if let activePath {
                RetinaBundleImage(
                    relativePath: activePath,
                    fallbackSymbol: equipmentFallbackIcon,
                    maxPixelSize: 960,
                    contentMode: .fit
                )
                .padding(8)
                .id(activePath)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: equipmentFallbackIcon)
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(Color.atletAccent)
                    Text("Демонстрация техники")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)
                }
            }

            if paths.start != nil && paths.end != nil {
                VStack {
                    HStack {
                        Text(showingEndPhase ? "Конечное положение" : "Исходное положение")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.atletTextPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .atletLiquidGlass(in: Capsule(), style: .regular)
                        Spacer()
                    }
                    .padding(10)

                    Spacer()

                    HStack(spacing: 8) {
                        phasePill("Старт", active: !showingEndPhase) {
                            isAutoLooping = false
                            withAnimation(AtletAnimation.gentle(reduceMotion: reduceMotion)) {
                                showingEndPhase = false
                            }
                            HapticManager.shared.selection()
                        }
                        phasePill("Финиш", active: showingEndPhase) {
                            isAutoLooping = false
                            withAnimation(AtletAnimation.gentle(reduceMotion: reduceMotion)) {
                                showingEndPhase = true
                            }
                            HapticManager.shared.selection()
                        }
                        Spacer()
                        Button {
                            isAutoLooping.toggle()
                            HapticManager.shared.selection()
                        } label: {
                            Image(systemName: isAutoLooping ? "pause.circle.fill" : "play.circle.fill")
                                .font(.title3)
                                .foregroundStyle(Color.atletAccent)
                                .padding(6)
                                .atletLiquidGlass(in: Circle(), style: .regular, interactive: true)
                        }
                        .accessibilityLabel(isAutoLooping ? "Остановить анимацию техники" : "Запустить анимацию техники")
                    }
                    .padding(10)
                }
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.atletBorder, lineWidth: 0.7)
        )
        .task(id: "\(exerciseKey)_\(isAutoLooping)_\(reduceMotion)") {
            guard isAutoLooping, !reduceMotion, paths.start != nil, paths.end != nil else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled, isAutoLooping else { break }
                withAnimation(.easeInOut(duration: 0.35)) {
                    showingEndPhase.toggle()
                }
            }
        }
    }

    private func phasePill(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(active ? .white : Color.atletTextPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(active ? Color.atletAccent : Color.clear)
                .clipShape(Capsule())
        }
        .atletLiquidGlass(in: Capsule(), style: active ? .tinted(.atletAccent) : .regular, interactive: true)
        .buttonStyle(.plain)
    }
}
