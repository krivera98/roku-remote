import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct AppSlot: Identifiable {
    let id: Int
    let channel: RokuChannel
    let icon: Data?
}

struct RemoteEntry: TimelineEntry {
    let date: Date
    /// Saved TV chosen in Edit Widget; nil means the app's active TV.
    let deviceID: String?
    let host: String?
    /// Name shown on the widget; nil when no TV is set up yet.
    let title: String?
    /// The four app buttons.
    let apps: [AppSlot]
}

struct RemoteProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> RemoteEntry {
        RemoteEntry(
            date: .now, deviceID: nil, host: nil, title: "Living Room TV",
            apps: ChannelStore.popular.enumerated().map { AppSlot(id: $0.offset, channel: $0.element, icon: nil) }
        )
    }

    func snapshot(for configuration: RemoteWidgetConfiguration, in context: Context) async -> RemoteEntry {
        if context.isPreview && DeviceStore.devices().isEmpty {
            return placeholder(in: context)
        }
        return entry(for: configuration)
    }

    func timeline(for configuration: RemoteWidgetConfiguration, in context: Context) async -> Timeline<RemoteEntry> {
        // A remote never changes on its own, so there is nothing to refresh.
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    /// Builds the widget from saved data only. It never waits on the network: iOS redraws
    /// the widget after every tap and ignores taps until the redraw finishes.
    private func entry(for configuration: RemoteWidgetConfiguration) -> RemoteEntry {
        let host = configuration.host?.trimmingCharacters(in: .whitespacesAndNewlines)
        let override = (host?.isEmpty ?? true) ? nil : host
        let title = configuration.tv?.name ?? override ?? DeviceStore.activeDevice?.name

        // Each app button: the one chosen in Edit Widget, else the one set in the app.
        let favorites = ChannelStore.favorites
        let picks = [configuration.app1, configuration.app2, configuration.app3, configuration.app4]
        let apps = (0..<4).map { index in
            let channel = picks[index]?.channel ?? favorites[index]
            return AppSlot(id: index, channel: channel, icon: ChannelStore.cachedIcon(id: channel.id))
        }

        return RemoteEntry(date: .now, deviceID: configuration.tv?.id, host: override, title: title, apps: apps)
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
                        VStack(spacing: 6) {
                            KeyGrid(entry: entry, rows: [
                                [.power, .playPause, .mute],
                                [.rewind, .volumeDown, .volumeUp, .fastForward],
                            ])
                            AppRow(entry: entry)
                                .frame(maxHeight: .infinity)
                        }
                    }
                default:
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Label(title, systemImage: "tv")
                                .font(.headline)
                                .lineLimit(1)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            KeyButton(key: .back, entry: entry).frame(width: 44)
                            KeyButton(key: .home, entry: entry).frame(width: 44)
                            KeyButton(key: .power, entry: entry, tint: .red.opacity(0.55)).frame(width: 44)
                        }
                        .frame(height: 34)
                        DPad(entry: entry, corners: (.instantReplay, .options, nil, nil))
                        KeyGrid(entry: entry, rows: [
                            [.rewind, .playPause, .fastForward],
                            [.volumeDown, .mute, .volumeUp],
                        ])
                        .frame(height: 82)
                        AppRow(entry: entry)
                            .frame(height: 50)
                    }
                }
            } else {
                NotConfiguredView()
            }
        }
        .containerBackground(for: .widget) { WidgetBackground() }
    }
}

struct WidgetBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.30, green: 0.14, blue: 0.56), Color(red: 0.12, green: 0.05, blue: 0.30)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Opens an app on the TV. Shows the app's icon once it has been cached.
struct AppButton: View {
    let slot: AppSlot
    let entry: RemoteEntry

    var body: some View {
        Button(intent: WidgetLaunchAppIntent(channel: slot.channel, deviceID: entry.deviceID, host: entry.host)) {
            ZStack {
                Color.white.opacity(0.14)
                if let data = slot.icon, let image = UIImage(data: data) {
                    Color.clear.overlay {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    }
                } else {
                    Text(slot.channel.name)
                        .font(.caption2.weight(.bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .padding(4)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(slot.channel.name)")
    }
}

/// The four app buttons side by side.
struct AppRow: View {
    let entry: RemoteEntry

    var body: some View {
        HStack(spacing: 6) {
            ForEach(entry.apps) { slot in
                AppButton(slot: slot, entry: entry)
            }
        }
    }
}

/// One remote button. Tapping it runs PressRokuKeyIntent in the background.
struct KeyButton: View {
    let key: RokuKey
    let entry: RemoteEntry
    var tint: Color = .white.opacity(0.14)

    var body: some View {
        Button(intent: WidgetPressKeyIntent(key: key, deviceID: entry.deviceID, host: entry.host)) {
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
