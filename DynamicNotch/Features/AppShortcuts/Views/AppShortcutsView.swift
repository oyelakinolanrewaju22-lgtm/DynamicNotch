import SwiftUI
internal import AppKit

struct AppShortcutsView: View {
    static let buttonSize: CGFloat = 46
    static let spacing: CGFloat = 12

    let apps: [URL]
    let onClose: @MainActor () -> Void

    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @State private var isHovering = false
    @State private var hasHovered = false

    var body: some View {
        HStack(spacing: Self.spacing) {
            if apps.isEmpty {
                addButton
            } else {
                ForEach(apps, id: \.self) { app in
                    AppShortcutButton(app: app) {
                        onClose()
                        AppShortcutsStore.shared.open(app)
                    }
                }
            }
        }
        .padding(.top, isNotchlessScreen ? 0 : 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
            if hovering { hasHovered = true }
        }
        .task(id: isHovering) {
            guard !isHovering else { return }
            try? await Task.sleep(for: .seconds(hasHovered ? 0.7 : 5))
            guard !Task.isCancelled else { return }
            onClose()
        }
    }

    private var addButton: some View {
        Button {
            onClose()
            SettingsWindowController.shared.showWindow(selecting: .hotkeys)
            // The first time, the window isn't ready to switch pages until it has appeared.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                SettingsWindowController.shared.showWindow(selecting: .hotkeys)
            }
        } label: {
            Image(systemName: "plus")
        }
        .buttonStyle(
            PressedButtonStyle(
                width: Self.buttonSize,
                height: Self.buttonSize,
                cornerRadius: 12,
                fontSize: 22,
                foreground: .white
            )
        )
        .help("Add app shortcuts")
        .accessibilityLabel("Add app shortcuts")
    }
}

private struct AppShortcutButton: View {
    let app: URL
    let action: () -> Void

    @State private var icon: NSImage?

    var body: some View {
        Button(action: action) {
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 38, height: 38)
            } else {
                Image(systemName: "app.fill")
            }
        }
        .buttonStyle(
            PressedButtonStyle(
                width: AppShortcutsView.buttonSize,
                height: AppShortcutsView.buttonSize,
                cornerRadius: 12,
                fontSize: 30,
                foreground: .white
            )
        )
        .help(AppShortcutsStore.name(of: app))
        .accessibilityLabel(AppShortcutsStore.name(of: app))
        .task { icon = await AppIconLoader.icon(for: app) }
    }
}
