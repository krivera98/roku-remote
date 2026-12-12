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

/// Settings the widget remembers in its own storage, so new widgets start configured even
/// when the App Group shared with the app doesn't work (some sideloading setups).
enum WidgetMemory {
    private static let hostKey = "lastHost"
    private static let appsKey = "lastApps"
    private static var defaults: UserDefaults { .standard }

    static var host: String? {
        get { defaults.string(forKey: hostKey) }
        set { defaults.set(newValue, forKey: hostKey) }
    }

    /// Four slots; nil where nothing was chosen.
    static var apps: [RokuChannel?] {
        get {
            guard let data = defaults.data(forKey: appsKey),
                  let list = try? JSONDecoder().decode([RokuChannel?].self, from: data),
                  list.count == 4
            else { return [nil, nil, nil, nil] }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: appsKey)
            }
        }
    }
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
        let typed = configuration.host?.trimmingCharacters(in: .whitespacesAndNewlines)
        let typedHost = (typed?.isEmpty ?? true) ? nil : typed
        let shared = DeviceStore.isShared && DeviceStore.activeDevice != nil

        // TV: the one chosen in Edit Widget, else the app's TV, else the last IP any widget used.
        if let typedHost { WidgetMemory.host = typedHost }
        if let tv = configuration.tv { WidgetMemory.host = tv.host }
        let host = typedHost ?? (configuration.tv == nil && !shared ? WidgetMemory.host : nil)
        let title = configuration.tv?.name ?? host ?? DeviceStore.activeDevice?.name

        // App buttons: chosen in Edit Widget, else set in the app, else the last ones a widget used.
        let picks = [configuration.app1, configuration.app2, configuration.app3, configuration.app4].map { $0?.channel }
        var remembered = WidgetMemory.apps
        for index in 0..<4 where picks[index] != nil { remembered[index] = picks[index] }
        if picks.contains(where: { $0 != nil }) { WidgetMemory.apps = remembered }
        let favorites = ChannelStore.favorites
        let apps = (0..<4).map { index in
            let fallback = ChannelStore.hasSavedFavorites ? favorites[index] : (remembered[index] ?? favorites[index])
            let channel = picks[index] ?? fallback
            return AppSlot(id: index, channel: channel, icon: ChannelStore.cachedIcon(id: channel.id))
        }

        return RemoteEntry(date: .now, deviceID: configuration.tv?.id, host: host, title: title, apps: apps)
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
                case .systemSmall: small
                case .systemMedium: medium
                default: large(title: title)
                }
            } else {
                NotConfiguredView()
            }
        }
        .containerBackground(for: .widget) { Theme.widgetBackground }
    }

    /// Arrow pad with four small buttons in the corners.
    private var small: some View {
        ZStack {
            DPad(entry: entry).padding(8)
            VStack {
                HStack {
                    KeyButton(key: .back, entry: entry).frame(width: 30, height: 30)
                    Spacer()
                    KeyButton(key: .home, entry: entry).frame(width: 30, height: 30)
                }
                Spacer()
                HStack {
                    KeyButton(key: .mute, entry: entry).frame(width: 30, height: 30)
                    Spacer()
                    KeyButton(key: .playPause, entry: entry).frame(width: 30, height: 30)
                }
            }
        }
    }

    private var medium: some View {
        HStack(spacing: 12) {
            DPad(entry: entry)
                .aspectRatio(1, contentMode: .fit)
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    KeyButton(key: .back, entry: entry)
                    KeyButton(key: .home, entry: entry)
                    KeyButton(key: .playPause, entry: entry)
                    KeyButton(key: .power, entry: entry, light: true)
                }
                // Volume wheel across the first three columns, Options in the fourth.
                GeometryReader { geo in
                    let column = (geo.size.width - 8 * 3) / 4
                    HStack(spacing: 8) {
                        VolumeWheelControl(entry: entry, vertical: false)
                            .frame(width: column * 3 + 8 * 2)
                        KeyButton(key: .options, entry: entry)
                    }
                }
                AppRow(entry: entry)
            }
        }
    }

    private func large(title: String) -> some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(Theme.icon)
                        .lineLimit(1)
                    Text("Roku")
                        .font(.caption2)
                        .foregroundStyle(Theme.label)
                }
                Spacer()
                KeyButton(key: .power, entry: entry, light: true)
                    .frame(width: 36, height: 36)
            }
            HStack(spacing: 10) {
                VStack(spacing: 8) {
                    KeyButton(key: .back, entry: entry)
                    KeyButton(key: .home, entry: entry)
                    KeyButton(key: .instantReplay, entry: entry)
                }
                .frame(width: 40)
                DPad(entry: entry)
                VolumeWheelControl(entry: entry, vertical: true)
                    .frame(width: 40)
            }
            HStack(spacing: 10) {
                KeyButton(key: .rewind, entry: entry)
                KeyButton(key: .playPause, entry: entry)
                KeyButton(key: .fastForward, entry: entry)
                KeyButton(key: .options, entry: entry)
            }
            .frame(height: 38)
            AppRow(entry: entry, showNames: true)
                .frame(height: 56)
        }
    }
}

/// One round remote button. Tapping it runs WidgetPressKeyIntent in the background.
struct KeyButton: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let key: RokuKey
    let entry: RemoteEntry
    var light = false

    var body: some View {
        let glass = renderingMode != .fullColor
        Button(intent: WidgetPressKeyIntent(key: key, deviceID: entry.deviceID, host: entry.host)) {
            Image(systemName: key.symbol)
                .font(.system(size: 13, weight: glass ? .medium : .regular))
                .foregroundStyle(glass ? Color.white : (light ? Color.black.opacity(0.8) : Theme.icon))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(KnobFace(light: light, glass: glass))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key.title)
    }
}

/// The volume scroll wheel. Widgets can't be dragged, so it has three tap zones:
/// the − end, the glowing line in the middle (Mute) and the + end.
struct VolumeWheelControl: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: RemoteEntry
    var vertical: Bool

    var body: some View {
        let glass = renderingMode != .fullColor
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        ZStack {
            VolumeWheelFace(vertical: vertical, glass: glass, ribSpacing: 4)
            layout {
                // Vertical: + on top. Horizontal: − on the left.
                zone(vertical ? .volumeUp : .volumeDown)
                Button(intent: WidgetPressKeyIntent(key: .mute, deviceID: entry.deviceID, host: entry.host)) {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: vertical ? nil : 26, height: vertical ? 26 : nil)
                .accessibilityLabel("Mute")
                zone(vertical ? .volumeDown : .volumeUp)
            }
        }
    }

    private func zone(_ key: RokuKey) -> some View {
        let up = key == .volumeUp
        let alignment: Alignment = vertical ? (up ? .top : .bottom) : (up ? .trailing : .leading)
        return Button(intent: WidgetPressKeyIntent(key: key, deviceID: entry.deviceID, host: entry.host)) {
            Image(systemName: up ? "plus" : "minus")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.85))
                .padding(vertical ? 9 : 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key.title)
    }
}

/// Round arrow pad: dots for the arrows, a dark OK button in the middle.
struct DPad: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: RemoteEntry

    var body: some View {
        let glass = renderingMode != .fullColor
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                DPadFace(glass: glass)
                VStack(spacing: 0) {
                    arrow(.up).frame(width: side * 0.42, height: side * 0.32)
                    HStack(spacing: 0) {
                        arrow(.left).frame(width: side * 0.32)
                        Button(intent: WidgetPressKeyIntent(key: .select, deviceID: entry.deviceID, host: entry.host)) {
                            OKFace(fontSize: side * 0.11, glass: glass)
                        }
                        .buttonStyle(.plain)
                        .frame(width: side * 0.36, height: side * 0.36)
                        .accessibilityLabel("OK")
                        arrow(.right).frame(width: side * 0.32)
                    }
                    .frame(height: side * 0.36)
                    arrow(.down).frame(width: side * 0.42, height: side * 0.32)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func arrow(_ key: RokuKey) -> some View {
        Button(intent: WidgetPressKeyIntent(key: key, deviceID: entry.deviceID, host: entry.host)) {
            ArrowDot(size: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key.title)
    }
}

/// Opens an app on the TV.
struct AppButton: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let slot: AppSlot
    let entry: RemoteEntry
    var showName = false

    var body: some View {
        Button(intent: WidgetLaunchAppIntent(channel: slot.channel, deviceID: entry.deviceID, host: entry.host)) {
            VStack(spacing: 4) {
                ChannelIconView(channel: slot.channel, icon: slot.icon, glass: renderingMode != .fullColor)
                if showName {
                    Text(slot.channel.name)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(renderingMode == .fullColor ? Theme.label : Color.white.opacity(0.7))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(slot.channel.name)")
    }
}

/// The four app buttons side by side.
struct AppRow: View {
    let entry: RemoteEntry
    var showNames = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(entry.apps) { slot in
                AppButton(slot: slot, entry: entry, showName: showNames)
            }
        }
    }
}

struct NotConfiguredView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tv")
                .font(.system(size: 22, weight: .light))
            Text("Open Roku Remote to add your TV, or press and hold here and choose Edit Widget to type its IP address.")
                .font(.caption)
                .multilineTextAlignment(.center)
            Text("Sharing: \(DeviceStore.sharingStatus)")
                .font(.system(size: 8))
                .multilineTextAlignment(.center)
                .opacity(0.7)
        }
        .foregroundStyle(Theme.label)
    }
}
