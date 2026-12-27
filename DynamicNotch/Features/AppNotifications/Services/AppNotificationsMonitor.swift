import Foundation
internal import AppKit
import ApplicationServices
import OSLog

/// Watches Notification Center through Accessibility and reports each new banner.
/// Text is kept in memory only while it is shown: nothing is logged, stored or sent.
@MainActor
final class AppNotificationsMonitor {
    static let shared = AppNotificationsMonitor()

    var onNotification: ((AppNotificationModel) -> Void)?

    private static let notificationCenterID = "com.apple.notificationcenterui"
    /// More new items than this at once means the Notification Center panel was opened.
    private static let maximumSimultaneousBanners = 3

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "DynamicNotch",
        category: "AppNotificationsMonitor"
    )
    private var observer: AXObserver?
    private var observedPID: pid_t = 0
    private var attachTimer: Timer?
    private var pendingScan: DispatchWorkItem?
    private var seenIDs: [String] = []
    private var iconCache: [String: (url: URL?, icon: NSImage?)] = [:]

    private init() {}

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the macOS prompt that leads to Privacy & Security > Accessibility.
    static func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func startMonitoring() {
        guard attachTimer == nil else { return }
        attachIfNeeded()
        // Accessibility may be granted later, and Notification Center can restart.
        attachTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            DispatchQueue.main.async {
                AppNotificationsMonitor.shared.attachIfNeeded()
            }
        }
    }

    func stopMonitoring() {
        attachTimer?.invalidate()
        attachTimer = nil
        detach()
    }

    // MARK: - Observing Notification Center

    private func attachIfNeeded() {
        guard AXIsProcessTrusted(),
              let app = NSRunningApplication
                .runningApplications(withBundleIdentifier: Self.notificationCenterID)
                .first(where: { !$0.isTerminated }) else {
            detach()
            return
        }

        let pid = app.processIdentifier
        if observer != nil, observedPID == pid { return }
        detach()

        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, _ in
            DispatchQueue.main.async {
                AppNotificationsMonitor.shared.scheduleScan(after: 0.08)
            }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else {
            logger.error("Could not observe Notification Center")
            return
        }

        let element = AXUIElementCreateApplication(pid)
        var isObserving = false
        for name in [kAXWindowCreatedNotification, kAXCreatedNotification, kAXLayoutChangedNotification] {
            if AXObserverAddNotification(created, element, name as CFString, nil) == .success {
                isObserving = true
            }
        }
        // Leaves the observer unset so that the timer tries again.
        guard isObserving else { return }

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
        observedPID = pid

        // Whatever is already on screen is not new.
        for banner in currentBanners() {
            if let model = readBanner(banner) { remember(model.id) }
        }
        logger.info("Watching Notification Center")
    }

    private func detach() {
        pendingScan?.cancel()
        pendingScan = nil
        guard let observer else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        self.observer = nil
        observedPID = 0
    }

    private func scheduleScan(after delay: TimeInterval) {
        guard observer != nil, pendingScan == nil else { return }
        let work = DispatchWorkItem {
            AppNotificationsMonitor.shared.runPendingScan()
        }
        pendingScan = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func runPendingScan() {
        pendingScan = nil
        guard observer != nil else { return }

        var fresh: [AppNotificationModel] = []
        for banner in currentBanners() {
            guard let model = readBanner(banner), !seenIDs.contains(model.id) else { continue }
            remember(model.id)
            fresh.append(model)
        }

        guard fresh.count <= Self.maximumSimultaneousBanners, !Self.isScreenLocked else { return }
        fresh.forEach { onNotification?($0) }
    }

    private func remember(_ id: String) {
        guard !seenIDs.contains(id) else { return }
        seenIDs.append(id)
        if seenIDs.count > 300 { seenIDs.removeFirst(seenIDs.count - 300) }
    }

    private static var isScreenLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    // MARK: - Reading banners

    private func currentBanners() -> [AXUIElement] {
        let app = AXUIElementCreateApplication(observedPID)
        AXUIElementSetMessagingTimeout(app, 0.25)

        var pending = elements(app, kAXWindowsAttribute)
        var banners: [AXUIElement] = []
        var visited = 0

        while let element = pending.popLast(), visited < 300 {
            visited += 1
            let subrole = string(element, kAXSubroleAttribute)
            if subrole == "AXNotificationCenterBanner" || subrole == "AXNotificationCenterAlert" {
                banners.append(element)
            } else {
                pending.append(contentsOf: elements(element, kAXChildrenAttribute))
            }
        }
        return banners
    }

    private func readBanner(_ banner: AXUIElement) -> AppNotificationModel? {
        var labelled: [String: String] = [:]
        var texts: [String] = []
        var pending = elements(banner, kAXChildrenAttribute)
        var visited = 0

        while !pending.isEmpty, visited < 60 {
            let element = pending.removeFirst()
            visited += 1
            let value = clean(string(element, kAXValueAttribute))
            if string(element, kAXRoleAttribute) == kAXStaticTextRole, !value.isEmpty {
                texts.append(value)
                let label = string(element, kAXIdentifierAttribute)
                if !label.isEmpty { labelled[label] = value }
            }
            pending.append(contentsOf: elements(element, kAXChildrenAttribute))
        }

        let title = labelled["title"] ?? texts.first ?? ""
        let subtitle = labelled["subtitle"] ?? ""
        let body = labelled["body"] ?? texts.dropFirst().first(where: { $0 != subtitle }) ?? ""
        // The text can arrive just after the banner; a later scan picks it up.
        guard !title.isEmpty || !body.isEmpty else { return nil }

        // The banner describes itself as "App, title, subtitle, body".
        let description = clean(string(banner, kAXDescriptionAttribute))
        let details = [title, subtitle, body].filter { !$0.isEmpty }.joined(separator: ", ")
        let appName: String
        if let range = description.range(of: ", " + details, options: .backwards) {
            appName = String(description[..<range.lowerBound])
        } else {
            appName = description.components(separatedBy: ", ").first ?? ""
        }

        let message = [subtitle, body].filter { !$0.isEmpty }.joined(separator: "\n")
        let app = appDetails(named: appName)

        return AppNotificationModel(
            id: [string(banner, kAXIdentifierAttribute), appName, title, message].joined(separator: "|"),
            appName: appName,
            title: title.isEmpty ? appName : title,
            message: message,
            icon: app.icon,
            appURL: app.url,
            banner: banner
        )
    }

    // MARK: - Finding the app

    private func appDetails(named name: String) -> (url: URL?, icon: NSImage?) {
        guard !name.isEmpty else { return (nil, nil) }
        if let cached = iconCache[name] { return cached }

        let running = NSWorkspace.shared.runningApplications
            .first { clean($0.localizedName ?? "") == name }?
            .bundleURL
        let url = running ?? installedApp(named: name)
        guard let url else { return (nil, nil) }

        let details: (url: URL?, icon: NSImage?) = (url, NSWorkspace.shared.icon(forFile: url.path))
        iconCache[name] = details
        return details
    }

    private func installedApp(named name: String) -> URL? {
        guard !name.contains("/") else { return nil }
        let folders = [
            "/Applications",
            "/System/Applications",
            "/System/Applications/Utilities",
            NSHomeDirectory() + "/Applications"
        ]
        return folders
            .map { URL(fileURLWithPath: $0).appendingPathComponent(name + ".app") }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    // MARK: - Accessibility helpers

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func string(_ element: AXUIElement, _ name: String) -> String {
        attribute(element, name) as? String ?? ""
    }

    private func elements(_ element: AXUIElement, _ name: String) -> [AXUIElement] {
        attribute(element, name) as? [AXUIElement] ?? []
    }

    /// Removes the invisible direction marks that apps such as WhatsApp put around names.
    private func clean(_ text: String) -> String {
        let marks: Set<UInt32> = [
            0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069
        ]
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars where !marks.contains(scalar.value) {
            result.append(scalar)
        }
        return String(result).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
