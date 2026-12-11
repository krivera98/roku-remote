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
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            AppButton(slot: entry.apps[0], entry: entry)
                            AppButton(slot: entry.apps[1], entry: entry)
                        }
                        HStack(spacing: 6) {
                            AppButton(slot: entry.apps[2], entry: entry)
                            AppButton(slot: entry.apps[3], entry: entry)
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        Label(title, systemImage: "tv")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        AppRow(entry: entry)
                            .frame(maxHeight: .infinity)
                        KeyGrid(entry: entry, rows: [[.power, .home, .back, .playPause, .mute]])
                            .frame(height: 30)
                    }
                }
            } else {
                NotConfiguredView()
            }
        }
        .containerBackground(for: .widget) { WidgetBackground() }
    }
}
