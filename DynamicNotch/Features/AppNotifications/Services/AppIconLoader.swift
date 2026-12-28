import Foundation
internal import AppKit

/// Loads app icons in the background: macOS can take a long time to answer, and the notch must not wait.
@MainActor
enum AppIconLoader {
    private static var icons: [URL: NSImage] = [:]

    static func icon(for url: URL) async -> NSImage? {
        if let icon = icons[url] { return icon }

        let path = url.path
        let icon: NSImage = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: NSWorkspace.shared.icon(forFile: path))
            }
        }
        icons[url] = icon
        return icon
    }
}
