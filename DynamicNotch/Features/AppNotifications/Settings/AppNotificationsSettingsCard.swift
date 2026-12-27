import SwiftUI
internal import AppKit

struct AppNotificationsSettingsCard: View {
    @ObservedObject var settings: ExternalDevicesSettingsStore

    var body: some View {
        SettingsCard(title: "App notifications") {
            SettingsToggleRow(
                title: "Show app notifications",
                description: "Show banners from WhatsApp, Messages, Mail and other apps. Needs Accessibility access.",
                systemImage: "bell.badge.fill",
                color: .red,
                isOn: $settings.isAppNotificationsEnabled,
                accessibilityIdentifier: "settings.notifications.apps.toggle"
            )

            Divider().opacity(0.6)

            SettingsToggleRow(
                title: "Show message text",
                description: "Turn off to show only the app's name.",
                systemImage: "text.bubble.fill",
                color: .blue,
                isOn: $settings.isAppNotificationTextShown,
                accessibilityIdentifier: "settings.notifications.apps.showText"
            )

            Divider().opacity(0.6)

            SettingsButtonRow(
                title: "Accessibility access",
                description: "Lets DynamicNotch read banners as they appear.",
                systemImage: "accessibility",
                color: .gray,
                buttonTitle: "Open",
                accessibilityIdentifier: "settings.notifications.apps.accessibility",
                action: openAccessibilitySettings
            )
        }
    }

    private func openAccessibilitySettings() {
        AppNotificationsMonitor.requestAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
