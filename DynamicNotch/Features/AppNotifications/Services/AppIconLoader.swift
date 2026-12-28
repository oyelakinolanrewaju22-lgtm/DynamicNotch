import Foundation
internal import AppKit

/// Prepares app icons in the background. macOS only produces an icon's pixels when they are first
/// drawn, which can block for a long time, so they are turned into a plain image before the notch
/// gets them.
@MainActor
enum AppIconLoader {
    private static var icons: [URL: NSImage] = [:]

    static func icon(for url: URL) async -> NSImage? {
        if let icon = icons[url] { return icon }

        let path = url.path
        let pixels: CGImage? = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var frame = CGRect(x: 0, y: 0, width: 80, height: 80)
                let image = NSWorkspace.shared.icon(forFile: path)
                    .cgImage(forProposedRect: &frame, context: nil, hints: nil)
                continuation.resume(returning: image.flatMap { flattened($0) })
            }
        }
        guard let pixels else { return nil }

        let icon = NSImage(cgImage: pixels, size: NSSize(width: 40, height: 40))
        icons[url] = icon
        return icon
    }

    nonisolated private static func flattened(_ image: CGImage) -> CGImage? {
        guard let context = CGContext(
            data: nil,
            width: 80,
            height: 80,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 80, height: 80))
        return context.makeImage()
    }
}
