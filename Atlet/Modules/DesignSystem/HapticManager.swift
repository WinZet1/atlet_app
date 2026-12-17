import UIKit

@MainActor
final class HapticManager {
    static let shared = HapticManager()

    private let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let notificationGenerator = UINotificationFeedbackGenerator()
    private let selectionGenerator = UISelectionFeedbackGenerator()

    private init() {}

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        switch style {
        case .medium, .heavy, .rigid:
            mediumGenerator.prepare()
            mediumGenerator.impactOccurred()
        default:
            lightGenerator.prepare()
            lightGenerator.impactOccurred()
        }
    }

    func selection() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    func success() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    func warning() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
    }

    func error() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.error)
    }
}
