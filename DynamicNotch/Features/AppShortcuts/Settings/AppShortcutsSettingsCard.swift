import SwiftUI
internal import AppKit

struct AppShortcutsSettingsCard: View {
    @ObservedObject private var store = AppShortcutsStore.shared

    var body: some View {
        SettingsCard(title: "App shortcuts") {
            ForEach(store.apps, id: \.self) { app in
                AppShortcutSettingsRow(app: app) { store.remove(app) }
                Divider().opacity(0.6)
            }

            SettingsButtonRow(
                title: "Add an app",
                description: "Click the notch when nothing is showing to see up to three apps.",
                systemImage: "plus",
                color: .blue,
                buttonTitle: "Choose",
                isButtonDisabled: !store.canAddMore,
                accessibilityIdentifier: "settings.shortcuts.apps.add",
                action: { store.chooseApps() }
            )
        }
    }
}

private struct AppShortcutSettingsRow: View {
    let app: URL
    let onRemove: () -> Void

    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    Image(systemName: "app.fill")
                }
            }
            .frame(width: 30, height: 30)

            Text(verbatim: AppShortcutsStore.name(of: app))
            Spacer()
            Button("Remove", action: onRemove)
                .buttonStyle(.bordered)
        }
        .task { icon = await AppIconLoader.icon(for: app) }
    }
}
