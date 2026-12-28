import Foundation
import Combine
import UniformTypeIdentifiers
internal import AppKit

/// The apps that a click on the idle notch offers.
@MainActor
final class AppShortcutsStore: ObservableObject {
    static let shared = AppShortcutsStore()
    static let maximumCount = 3

    private static let storageKey = "settings.notch.appShortcuts"

    @Published private(set) var apps: [URL]
    private var openPanel: NSOpenPanel?

    private init() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.storageKey) ?? []
        apps = paths.prefix(Self.maximumCount).map { URL(fileURLWithPath: $0) }
    }

    var canAddMore: Bool { apps.count < Self.maximumCount }

    /// Leaves out apps that were deleted since they were added.
    var installedApps: [URL] {
        apps.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func name(of app: URL) -> String {
        let name = FileManager.default.displayName(atPath: app.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    func remove(_ app: URL) {
        apps.removeAll { $0 == app }
        save()
    }

    func open(_ app: URL) {
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Lets the user pick apps in a standard open panel, attached to the Settings window.
    func chooseApps() {
        guard canAddMore else { return }
        if let openPanel {
            openPanel.makeKeyAndOrderFront(nil)
            return
        }

        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Choose up to \(Self.maximumCount - apps.count) for the notch"
        panel.prompt = "Add"

        openPanel = panel
        // Panels hide while their app is in the background, and the notch app often is.
        panel.hidesOnDeactivate = false
        NSApp.activate(ignoringOtherApps: true)

        let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard let self else { return }
            openPanel = nil
            if response == .OK { add(panel.urls) }
        }
        if let window = SettingsWindowController.shared.window, window.isVisible {
            panel.beginSheetModal(for: window, completionHandler: finish)
        } else {
            panel.begin(completionHandler: finish)
            panel.orderFrontRegardless()
        }
    }

    private func add(_ urls: [URL]) {
        for url in urls where canAddMore {
            let app = URL(fileURLWithPath: url.path)
            if !apps.contains(app) { apps.append(app) }
        }
        save()
    }

    private func save() {
        UserDefaults.standard.set(apps.map(\.path), forKey: Self.storageKey)
    }
}
