import SwiftUI
internal import AppKit

struct AppNotificationView: View {
    let notification: AppNotificationModel
    let showsMessage: Bool

    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @State private var icon: NSImage?

    private var heading: String {
        guard !showsMessage, !notification.appName.isEmpty else { return notification.title }
        return notification.appName
    }

    var body: some View {
        HStack(spacing: 12) {
            appIcon

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: heading)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if showsMessage {
                    if !notification.message.isEmpty {
                        Text(verbatim: notification.message)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(2)
                    }
                } else {
                    Text("New notification")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.top, isNotchlessScreen ? 0 : 20)
        .padding(.leading, isNotchlessScreen ? 20 : 40)
        .padding(.trailing, isNotchlessScreen ? 24 : 36)
        .task(id: notification.id) {
            icon = nil
            if let url = notification.appURL {
                icon = await AppIconLoader.icon(for: url)
            }
        }
    }

    @ViewBuilder
    private var appIcon: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
        } else {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
        }
    }
}
