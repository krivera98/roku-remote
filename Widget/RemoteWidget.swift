import AppIntents
import SwiftUI
import WidgetKit

struct RemoteEntry: TimelineEntry {
    let date: Date
    let tv: RokuDeviceEntity?
    let host: String?
    /// Name shown on the widget; nil when no TV is set up yet.
    let title: String?
}

struct RemoteProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> RemoteEntry {
        RemoteEntry(date: .now, tv: nil, host: nil, title: "Living Room TV")
    }

    func snapshot(for configuration: RemoteWidgetConfiguration, in context: Context) async -> RemoteEntry {
        context.isPreview && DeviceStore.devices().isEmpty
            ? placeholder(in: context)
            : entry(for: configuration)
    }

    func timeline(for configuration: RemoteWidgetConfiguration, in context: Context) async -> Timeline<RemoteEntry> {
        // A remote never changes on its own, so there is nothing to refresh.
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    private func entry(for configuration: RemoteWidgetConfiguration) -> RemoteEntry {
        let host = configuration.host?.trimmingCharacters(in: .whitespacesAndNewlines)
        let override = (host?.isEmpty ?? true) ? nil : host
        let title = configuration.tv?.name ?? override ?? DeviceStore.activeDevice?.name
        return RemoteEntry(date: .now, tv: configuration.tv, host: override, title: title)
    }
}

struct RemoteWidget: Widget {
    let kind = "RokuRemoteWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: RemoteWidgetConfiguration.self, provider: RemoteProvider()) { entry in
            RemoteWidgetView(entry: entry)
        }
        .configurationDisplayName("Roku Remote")
        .description("Control your Roku TV right from the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Views

struct RemoteWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: RemoteEntry

    var body: some View {
        Group {
            if let title = entry.title {
                switch family {
                case .systemSmall:
                    DPad(entry: entry, corners: (.back, .home, .mute, .playPause))
                case .systemMedium:
                    HStack(spacing: 8) {
                        DPad(entry: entry, corners: (.back, .home, .instantReplay, .options))
                            .aspectRatio(1, contentMode: .fit)
                        KeyGrid(entry: entry, rows: [
                            [.power, .mute, .playPause],
                            [.rewind, .instantReplay, .fastForward],
                            [.volumeDown, .options, .volumeUp],
                        ])
                    }
                default:
                    VStack(spacing: 8) {
                        HStack {
                            Label(title, systemImage: "tv")
                                .font(.headline)
                                .lineLimit(1)
                                .foregroundStyle(.white)
                            Spacer()
                            KeyButton(key: .power, entry: entry, tint: .red.opacity(0.55))
                                .frame(width: 44, height: 34)
                        }
                        KeyGrid(entry: entry, rows: [[.back, .home]])
                            .frame(height: 38)
                        DPad(entry: entry, corners: (.instantReplay, .options, nil, nil))
                        KeyGrid(entry: entry, rows: [
                            [.rewind, .playPause, .fastForward],
                            [.volumeDown, .mute, .volumeUp],
                        ])
                        .frame(height: 82)
                    }
                }
            } else {
                NotConfiguredView()
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [Color(red: 0.30, green: 0.14, blue: 0.56), Color(red: 0.12, green: 0.05, blue: 0.30)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

/// One remote button. Tapping it runs PressRokuKeyIntent in the background.
struct KeyButton: View {
    let key: RokuKey
    let entry: RemoteEntry
    var tint: Color = .white.opacity(0.14)

    var body: some View {
        Button(intent: PressRokuKeyIntent(key: key, tv: entry.tv, host: entry.host)) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint)
                if key == .select {
                    Text("OK").font(.system(.subheadline, design: .rounded).weight(.heavy))
                } else {
                    Image(systemName: key.symbol).font(.system(size: 15, weight: .semibold))
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key.title)
    }
}

/// Rows of equally sized buttons.
struct KeyGrid: View {
    let entry: RemoteEntry
    let rows: [[RokuKey]]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 6) {
                    ForEach(rows[r], id: \.self) { key in
                        KeyButton(key: key, entry: entry)
                    }
                }
            }
        }
    }
}

/// Arrow pad with OK in the middle and optional buttons in the four corners.
struct DPad: View {
    let entry: RemoteEntry
    /// Top-left, top-right, bottom-left, bottom-right.
    let corners: (RokuKey?, RokuKey?, RokuKey?, RokuKey?)

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) { cell(corners.0); cell(.up); cell(corners.1) }
            HStack(spacing: 6) { cell(.left); KeyButton(key: .select, entry: entry, tint: .white.opacity(0.30)); cell(.right) }
            HStack(spacing: 6) { cell(corners.2); cell(.down); cell(corners.3) }
        }
    }

    @ViewBuilder
    private func cell(_ key: RokuKey?) -> some View {
        if let key {
            KeyButton(key: key, entry: entry)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct NotConfiguredView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tv")
                .font(.title2)
            Text("Open Roku Remote to add your TV")
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
    }
}
