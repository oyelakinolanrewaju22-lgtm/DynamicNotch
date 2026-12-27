import SwiftUI

struct AppNotificationNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let notification: AppNotificationModel
    let showsMessage: Bool

    var id: String { NotchContentRegistry.Notifications.appNotification.id }
    var priority: Int { NotchContentRegistry.Notifications.appNotification.priority }
    var windowLink: (@MainActor () -> Void)? {
        { notification.open() }
    }

    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: 20, bottom: 38)
    }

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 160, height: baseHeight + 60)
    }

    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 260, height: baseHeight + 60)
    }

    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    @MainActor
    func compactView() -> AnyView {
        AnyView(AppNotificationView(notification: notification, showsMessage: showsMessage))
    }
}
