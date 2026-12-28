import SwiftUI
internal import AppKit

struct AppNotificationsSettingsCard: View {
    @ObservedObject var settings: ExternalDevicesSettingsStore
    @ObservedObject private var monitor = AppNotificationsMonitor.shared

    init(settings: ExternalDevicesSettingsStore) {
        self.settings = settings
    }

    private var statusText: LocalizedStringKey {
        switch monitor.status {
        case .off:
            "App notifications are off."
        case .needsAccess:
            "Not allowed yet. If DynamicNotch is already on in the list, remove it with the minus button and add it again."
        case .waiting:
            "Waiting for Notification Center."
        case .watching:
            "Working. DynamicNotch is watching for notifications."
        }
    }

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

            SettingsToggleRow(
                title: "Hide the Mac's pop-up",
                description: "Show messages only here. They stay in Notification Center, and alerts that wait for an answer still appear.",
                systemImage: "eye.slash.fill",
                color: .indigo,
                isOn: $settings.isSystemBannerHidden,
                accessibilityIdentifier: "settings.notifications.apps.hideBanner"
            )

            Divider().opacity(0.6)

            SettingsButtonRow(
                title: "Accessibility access",
                description: statusText,
                systemImage: "accessibility",
                color: .gray,
                buttonTitle: "Open",
                accessibilityIdentifier: "settings.notifications.apps.accessibility",
                action: openAccessibilitySettings
            )

            Divider().opacity(0.6)

            SettingsButtonRow(
                title: "Show a sample",
                description: "Shows a sample notification so you can check how it looks.",
                systemImage: "sparkles",
                color: .purple,
                buttonTitle: "Show",
                accessibilityIdentifier: "settings.notifications.apps.sample",
                action: { AppNotificationsMonitor.shared.showSample() }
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
