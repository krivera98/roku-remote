import AppIntents
import WidgetKit

// MARK: - TV entity (lets widgets, Control Center and Shortcuts pick a saved TV)

struct RokuDeviceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Roku TV"
    static var defaultQuery = RokuDeviceQuery()

    var id: String
    var name: String
    var host: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(host)")
    }

    init(_ device: RokuDevice) {
        id = device.id
        name = device.name
        host = device.host
    }
}

struct RokuDeviceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [RokuDeviceEntity] {
        DeviceStore.devices().filter { identifiers.contains($0.id) }.map(RokuDeviceEntity.init)
    }

    func suggestedEntities() async throws -> [RokuDeviceEntity] {
        DeviceStore.devices().map(RokuDeviceEntity.init)
    }
}

// MARK: - Press a button (runs in the background; never opens the app)

struct PressRokuKeyIntent: AppIntent {
    static var title: LocalizedStringResource = "Press Roku Button"
    static var description = IntentDescription("Presses a button on your Roku TV without opening the app.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Button")
    var key: RokuKey

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?

    @Parameter(title: "IP Address", description: "Optional. Overrides the TV setting.")
    var host: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Press \(\.$key) on \(\.$tv)") {
            \.$host
        }
    }

    init() {}

    init(key: RokuKey, tv: RokuDeviceEntity? = nil, host: String? = nil) {
        self.key = key
        self.tv = tv
        self.host = host
    }

    func perform() async throws -> some IntentResult {
        let address = try RokuTarget.host(tv: tv, override: host)
        try await RokuClient(host: address).keypress(key)
        return .result()
    }
}

enum RokuTarget {
    /// Works out which IP address to send to: explicit IP, then chosen TV, then the app's active TV.
    static func host(tv: RokuDeviceEntity?, override: String?) throws -> String {
        try host(deviceID: tv?.id, override: override, fallback: tv?.host)
    }

    static func host(deviceID: String?, override: String?, fallback: String? = nil) throws -> String {
        if let override = override?.trimmingCharacters(in: .whitespacesAndNewlines), !override.isEmpty {
            return override
        }
        if let deviceID, let host = DeviceStore.device(id: deviceID)?.host ?? fallback {
            return host
        }
        if let device = DeviceStore.activeDevice {
            return device.host
        }
        throw RokuError.noDevice
    }
}

// MARK: - Widget and Control Center buttons
//
// These carry only plain values (no entities, no images), which is what WidgetKit
// archives most reliably. They never throw: a failure is recorded for the app to show,
// so the widget stays responsive.

struct WidgetPressKeyIntent: AppIntent {
    static var title: LocalizedStringResource = "Press Roku Button (Widget)"
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    @Parameter(title: "Button")
    var key: RokuKey

    @Parameter(title: "TV ID")
    var deviceID: String?

    @Parameter(title: "IP Address")
    var host: String?

    init() {}

    init(key: RokuKey, deviceID: String?, host: String?) {
        self.key = key
        self.deviceID = deviceID
        self.host = host
    }

    func perform() async throws -> some IntentResult {
        let key = key
        await WidgetAction.run(deviceID: deviceID, host: host, label: key.title) { client in
            try await client.keypress(key)
        }
        return .result()
    }
}

struct WidgetLaunchAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Roku App (Widget)"
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    @Parameter(title: "App ID")
    var channelID: String

    @Parameter(title: "App Name")
    var channelName: String

    @Parameter(title: "TV ID")
    var deviceID: String?

    @Parameter(title: "IP Address")
    var host: String?

    init() {}

    init(channel: RokuChannel, deviceID: String?, host: String?) {
        self.channelID = channel.id
        self.channelName = channel.name
        self.deviceID = deviceID
        self.host = host
    }

    func perform() async throws -> some IntentResult {
        let id = channelID
        await WidgetAction.run(deviceID: deviceID, host: host, label: "Open \(channelName)") { client in
            try await client.launch(channelID: id)
        }
        return .result()
    }
}

enum WidgetAction {
    static func run(
        deviceID: String?, host: String?, label: String,
        _ action: @Sendable (RokuClient) async throws -> Void
    ) async {
        do {
            let address = try RokuTarget.host(deviceID: deviceID, override: host)
            try await action(RokuClient(host: address, timeout: 3))
            WidgetLog.record(nil)
        } catch {
            WidgetLog.record("\(label): \(error.localizedDescription)")
        }
    }
}

/// The last error a widget or Control Center button hit, shown in the app.
enum WidgetLog {
    private static let messageKey = "widgetLastError"
    private static let dateKey = "widgetLastErrorDate"

    static func record(_ message: String?) {
        let defaults = DeviceStore.defaults
        if let message {
            defaults.set(message, forKey: messageKey)
            defaults.set(Date(), forKey: dateKey)
        } else {
            defaults.removeObject(forKey: messageKey)
            defaults.removeObject(forKey: dateKey)
        }
    }

    static var last: (message: String, date: Date)? {
        let defaults = DeviceStore.defaults
        guard let message = defaults.string(forKey: messageKey),
              let date = defaults.object(forKey: dateKey) as? Date
        else { return nil }
        return (message, date)
    }
}

// MARK: - TV apps

struct RokuChannelEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Roku App"
    static var defaultQuery = RokuChannelQuery()

    /// "<app id>|<app name>". The name travels with the saved choice, so a widget can
    /// always show it without looking it up.
    let id: String
    let channelID: String
    let name: String

    var displayRepresentation: DisplayRepresentation {
        if let data = ChannelStore.cachedIcon(id: channelID) {
            return DisplayRepresentation(title: "\(name)", image: .init(data: data))
        }
        return DisplayRepresentation(title: "\(name)")
    }

    var channel: RokuChannel { RokuChannel(id: channelID, name: name) }

    init(_ channel: RokuChannel) {
        channelID = channel.id
        name = channel.name
        id = "\(channel.id)|\(channel.name)"
    }

    /// Splits a saved identifier. Older ones hold only the app id.
    static func parse(_ identifier: String) -> (channelID: String, name: String?) {
        guard let bar = identifier.firstIndex(of: "|") else { return (identifier, nil) }
        let name = String(identifier[identifier.index(after: bar)...])
        return (String(identifier[..<bar]), name.isEmpty ? nil : name)
    }
}

struct RokuChannelQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [RokuChannelEntity] {
        let parsed = identifiers.map(RokuChannelEntity.parse)
        // An app we can't name yet: re-read the TV's app list once.
        if parsed.contains(where: { $0.name == nil && ChannelStore.channel(id: $0.channelID) == nil }) {
            await ChannelStore.refreshFromActiveTV()
        }
        return parsed.map { item in
            let name = ChannelStore.channel(id: item.channelID)?.name ?? item.name ?? "App \(item.channelID)"
            return RokuChannelEntity(RokuChannel(id: item.channelID, name: name))
        }
    }

    func suggestedEntities() async throws -> [RokuChannelEntity] {
        await ChannelStore.refreshFromActiveTV()
        return ChannelStore.choices().map(RokuChannelEntity.init)
    }

    func entities(matching string: String) async throws -> [RokuChannelEntity] {
        try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }
}

/// Opens an app on the TV (runs in the background; never opens this app).
struct LaunchRokuChannelIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Roku App"
    static var description = IntentDescription("Opens an app on your Roku TV, such as Netflix or YouTube.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "App")
    var channel: RokuChannelEntity

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?

    @Parameter(title: "IP Address", description: "Optional. Overrides the TV setting.")
    var host: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$channel) on \(\.$tv)") {
            \.$host
        }
    }

    init() {}

    init(channel: RokuChannel, tv: RokuDeviceEntity? = nil, host: String? = nil) {
        self.channel = RokuChannelEntity(channel)
        self.tv = tv
        self.host = host
    }

    func perform() async throws -> some IntentResult {
        let address = try RokuTarget.host(tv: tv, override: host)
        try await RokuClient(host: address).launch(channelID: channel.channelID)
        return .result()
    }
}

// MARK: - Widget configuration ("Edit Widget" on the home screen)

struct RemoteWidgetConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Roku Remote"
    static var description = IntentDescription("Choose which Roku TV this widget controls.")

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?

    @Parameter(title: "IP Address", description: "Optional. Type the TV's IP address if it isn't in the list.")
    var host: String?

    @Parameter(title: "App Button 1", description: "Leave empty to use the app buttons set in the app.")
    var app1: RokuChannelEntity?

    @Parameter(title: "App Button 2", description: "Leave empty to use the app buttons set in the app.")
    var app2: RokuChannelEntity?

    @Parameter(title: "App Button 3", description: "Leave empty to use the app buttons set in the app.")
    var app3: RokuChannelEntity?

    @Parameter(title: "App Button 4", description: "Leave empty to use the app buttons set in the app.")
    var app4: RokuChannelEntity?
}

// MARK: - Control Center / Lock Screen / Action button configuration

struct RokuControlConfiguration: ControlConfigurationIntent {
    static var title: LocalizedStringResource = "Roku Button"
    static var description = IntentDescription("Choose a Roku button to put in Control Center.")

    @Parameter(title: "Button", default: .playPause)
    var key: RokuKey

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?
}

struct RokuAppControlConfiguration: ControlConfigurationIntent {
    static var title: LocalizedStringResource = "Roku App"
    static var description = IntentDescription("Choose an app to open on your Roku TV from Control Center.")

    @Parameter(title: "App")
    var channel: RokuChannelEntity?

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?
}
