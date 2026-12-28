import SwiftUI

struct AppShortcutsNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let apps: [URL]
    let onClose: @MainActor () -> Void

    var id: String { NotchContentRegistry.Notifications.appShortcuts.id }
    var priority: Int { NotchContentRegistry.Notifications.appShortcuts.priority }
    var isRestorable: Bool { false }
    var allowsPressScaleEffect: Bool { false }

    private var contentWidth: CGFloat {
        let count = CGFloat(max(apps.count, 1))
        return count * AppShortcutsView.buttonSize + (count - 1) * AppShortcutsView.spacing
    }

    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: 16, bottom: 30)
    }

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: max(baseWidth, contentWidth) + 70, height: baseHeight + 60)
    }

    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: max(baseWidth, contentWidth) + 48, height: baseHeight + 34)
    }

    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    @MainActor
    func compactView() -> AnyView {
        AnyView(AppShortcutsView(apps: apps, onClose: onClose))
    }
}
