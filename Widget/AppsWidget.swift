import SwiftUI
import WidgetKit

/// A widget with just the four app buttons (plus a few basics on the medium size).
struct AppsWidget: Widget {
    let kind = "RokuAppsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: RemoteWidgetConfiguration.self, provider: RemoteProvider()) { entry in
            AppsWidgetView(entry: entry)
        }
        .configurationDisplayName("Roku Apps")
        .description("Four buttons that open your favorite apps on the TV.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct AppsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: RemoteEntry

    var body: some View {
        Group {
            if let title = entry.title, entry.apps.count == 4 {
                if family == .systemSmall {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            AppButton(slot: entry.apps[0], entry: entry)
                            AppButton(slot: entry.apps[1], entry: entry)
                        }
                        HStack(spacing: 8) {
                            AppButton(slot: entry.apps[2], entry: entry)
                            AppButton(slot: entry.apps[3], entry: entry)
                        }
                    }
                } else {
                    VStack(spacing: 10) {
                        HStack {
                            Text(title)
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(Theme.icon)
                                .lineLimit(1)
                            Spacer()
                            KeyButton(key: .power, entry: entry, light: true)
                                .frame(width: 28, height: 28)
                        }
                        AppRow(entry: entry, showNames: true)
                        HStack(spacing: 8) {
                            KeyButton(key: .home, entry: entry)
                            KeyButton(key: .back, entry: entry)
                            KeyButton(key: .playPause, entry: entry)
                            KeyButton(key: .volumeDown, entry: entry)
                            KeyButton(key: .volumeUp, entry: entry)
                        }
                        .frame(height: 28)
                    }
                }
            } else {
                NotConfiguredView()
            }
        }
        .containerBackground(for: .widget) { Theme.widgetBackground }
    }
}
