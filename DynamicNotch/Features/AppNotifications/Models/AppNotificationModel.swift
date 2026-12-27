import Foundation
internal import AppKit
import ApplicationServices

/// A notification from another app, read from the banner macOS shows.
struct AppNotificationModel {
    let id: String
    let appName: String
    let title: String
    let message: String
    let icon: NSImage?
    let appURL: URL?
    let banner: AXUIElement?

    /// Opens the notification like a click on the system banner, or its app once the banner is gone.
    @MainActor
    func open() {
        if let banner, AXUIElementPerformAction(banner, kAXPressAction as CFString) == .success {
            return
        }
        if let appURL {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }
}
