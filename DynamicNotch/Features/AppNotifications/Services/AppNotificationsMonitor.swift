import Foundation
internal import AppKit
import ApplicationServices
import OSLog
import Combine

/// Watches Notification Center through Accessibility and reports each new banner.
/// Text is kept in memory only while it is shown: nothing is logged, stored or sent.
@MainActor
final class AppNotificationsMonitor: ObservableObject {
    static let shared = AppNotificationsMonitor()

    enum Status {
        case off, needsAccess, waiting, watching
    }

    @Published private(set) var status: Status = .off

    /// Returns whether the notch could show the notification.
    var onNotification: ((AppNotificationModel) -> Bool)?

    private static let notificationCenterID = "com.apple.notificationcenterui"
    /// More new items than this at once means the Notification Center panel was opened.
    private static let maximumSimultaneousBanners = 3

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "DynamicNotch",
        category: "AppNotificationsMonitor"
    )
    /// macOS can run more than one Notification Center process, and only one shows the banners.
    private var observers: [pid_t: AXObserver] = [:]
    private var pollTimer: Timer?
    private var pendingScan: DispatchWorkItem?
    private var seenIDs: [String] = []
    /// When each notification was last shown in the notch.
    private var shownAt: [String: Date] = [:]
    private var hiddenWindows: [(window: AXUIElement, origin: CGPoint)] = []
    private var incompleteScans = 0

    private static let offScreen = CGPoint(x: 30_000, y: 0)
    /// Banners leave by themselves well within this time. Anything older is the Notification Center panel.
    private static let bannerLifetime: TimeInterval = 12

    /// Moves a banner out of sight once the notch shows it. It still ends up in Notification Center.
    var hidesSystemBanners = false {
        didSet { if !hidesSystemBanners { revealWindows() } }
    }
    private var appURLs: [String: URL] = [:]

    private init() {}

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the macOS prompt that leads to Privacy & Security > Accessibility.
    static func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func startMonitoring() {
        guard pollTimer == nil else { return }
        attachIfNeeded()
        logger.notice("App notifications on, accessibility: \(AXIsProcessTrusted(), privacy: .public)")
        // Access can be granted later, Notification Center can restart, and macOS doesn't always
        // announce a banner or its text in time, so this also looks once a second.
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            DispatchQueue.main.async {
                AppNotificationsMonitor.shared.poll()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer

        if !AXIsProcessTrusted() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                if !AXIsProcessTrusted() { AppNotificationsMonitor.requestAccess() }
            }
        }
    }

    private func poll() {
        guard pollTimer != nil else { return }
        attachIfNeeded()
        scheduleScan(after: 0)
    }

    /// Shows a sample in the notch, without needing any access.
    func showSample() {
        _ = onNotification?(
            AppNotificationModel(
                id: UUID().uuidString,
                appName: "DynamicNotch",
                title: "DynamicNotch",
                message: "This is how your notifications will look.",
                appURL: Bundle.main.bundleURL,
                banner: nil
            )
        )
    }

    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
        detach()
        setStatus(.off)
    }

    // MARK: - Observing Notification Center

    private func attachIfNeeded() {
        guard AXIsProcessTrusted() else {
            detach()
            setStatus(.needsAccess)
            return
        }
        let pids = Set(
            NSRunningApplication
                .runningApplications(withBundleIdentifier: Self.notificationCenterID)
                .filter { !$0.isTerminated }
                .map(\.processIdentifier)
        )
        for pid in observers.keys where !pids.contains(pid) { removeObserver(for: pid) }
        for pid in pids where observers[pid] == nil { observe(pid) }
        setStatus(observers.isEmpty ? .waiting : .watching)
    }

    private func observe(_ pid: pid_t) {
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, _ in
            DispatchQueue.main.async {
                AppNotificationsMonitor.shared.scheduleScan(after: 0)
            }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else {
            logger.error("Could not observe Notification Center")
            return
        }

        let element = AXUIElementCreateApplication(pid)
        for name in [kAXWindowCreatedNotification, kAXCreatedNotification, kAXLayoutChangedNotification] {
            AXObserverAddNotification(created, element, name as CFString, nil)
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observers[pid] = created

        // Puts back a window that was left out of sight, for example after a crash.
        for window in elements(element, kAXWindowsAttribute) {
            if let origin = position(of: window), origin.x >= Self.offScreen.x / 2 {
                move(window, to: .zero)
            }
        }

        // Whatever is already on screen is not new.
        for banner in banners(ofProcess: pid) {
            if let model = readBanner(banner) { remember(model.id) }
        }
        logger.notice("Watching Notification Center")
    }

    private func removeObserver(for pid: pid_t) {
        guard let observer = observers.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }

    private func setStatus(_ newStatus: Status) {
        if status != newStatus { status = newStatus }
    }

    private func detach() {
        pendingScan?.cancel()
        pendingScan = nil
        revealWindows()
        for pid in Array(observers.keys) { removeObserver(for: pid) }
    }

    private func scheduleScan(after delay: TimeInterval) {
        guard !observers.isEmpty, pendingScan == nil else { return }
        let work = DispatchWorkItem {
            AppNotificationsMonitor.shared.runPendingScan()
        }
        pendingScan = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func runPendingScan() {
        pendingScan = nil
        guard !observers.isEmpty else { return }

        var fresh: [AppNotificationModel] = []
        var isIncomplete = false
        var contents: [(window: AXUIElement, ids: [String], hasAlert: Bool)] = []

        for pid in observers.keys {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.25)
            for window in elements(app, kAXWindowsAttribute) {
                var ids: [String] = []
                var hasAlert = false
                for banner in banners(in: [window]) {
                    if string(banner, kAXSubroleAttribute) == "AXNotificationCenterAlert" { hasAlert = true }
                    guard let model = readBanner(banner) else {
                        isIncomplete = true
                        continue
                    }
                    ids.append(model.id)
                    if !seenIDs.contains(model.id) {
                        remember(model.id)
                        fresh.append(model)
                    }
                }
                contents.append((window, ids, hasAlert))
            }
        }

        if fresh.count <= Self.maximumSimultaneousBanners, !Self.isScreenLocked {
            for notification in fresh {
                logger.notice("Showing an app notification")
                if onNotification?(notification) == true { shownAt[notification.id] = Date() }
            }
        }
        shownAt = shownAt.filter { Date().timeIntervalSince($0.value) < Self.bannerLifetime }

        for content in contents { updateVisibility(of: content.window, ids: content.ids, hasAlert: content.hasAlert) }

        // A banner's text can arrive just after the banner, and a hidden window has to come back
        // as soon as its banner is gone.
        incompleteScans = isIncomplete ? incompleteScans + 1 : 0
        if isIncomplete, incompleteScans < 6 {
            scheduleScan(after: 0.05)
        } else if !hiddenWindows.isEmpty {
            scheduleScan(after: 0.2)
        }
    }

    // MARK: - Hiding the system banner

    /// Hides the window only while every banner in it is showing in the notch. Alerts wait for an
    /// answer, so they stay visible.
    private func updateVisibility(of window: AXUIElement, ids: [String], hasAlert: Bool) {
        let isShownInNotch = !ids.isEmpty && ids.allSatisfy { shownAt[$0] != nil }
        let hiddenIndex = hiddenWindows.firstIndex { CFEqual($0.window, window) }

        if hidesSystemBanners, isShownInNotch, !hasAlert {
            if hiddenIndex == nil {
                guard let origin = position(of: window) else { return }
                hiddenWindows.append((window, origin))
                logger.notice("Hiding the system banner")
            }
            if let origin = position(of: window), origin.x < Self.offScreen.x / 2 {
                move(window, to: Self.offScreen)
            }
        } else if let hiddenIndex {
            move(window, to: hiddenWindows[hiddenIndex].origin)
            hiddenWindows.remove(at: hiddenIndex)
            logger.notice("Restoring the system banner window")
        }
        hiddenWindows.removeAll { attribute($0.window, kAXRoleAttribute) == nil }
    }

    private func revealWindows() {
        for hidden in hiddenWindows { move(hidden.window, to: hidden.origin) }
        hiddenWindows.removeAll()
        shownAt.removeAll()
    }

    private func position(of element: AXUIElement) -> CGPoint? {
        guard let value = attribute(element, kAXPositionAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    private func move(_ element: AXUIElement, to point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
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

    private func banners(ofProcess pid: pid_t) -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)

        return banners(in: elements(app, kAXWindowsAttribute))
    }

    private func banners(in roots: [AXUIElement]) -> [AXUIElement] {
        var pending = roots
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

        return AppNotificationModel(
            id: [string(banner, kAXIdentifierAttribute), appName, title, message].joined(separator: "|"),
            appName: appName,
            title: title.isEmpty ? appName : title,
            message: message,
            appURL: appURL(named: appName),
            banner: banner
        )
    }

    // MARK: - Finding the app

    private func appURL(named name: String) -> URL? {
        guard !name.isEmpty else { return nil }
        if let cached = appURLs[name] { return cached }

        let running = NSWorkspace.shared.runningApplications
            .first { clean($0.localizedName ?? "") == name }?
            .bundleURL
        guard let url = running ?? installedApp(named: name) else { return nil }

        appURLs[name] = url
        return url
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
