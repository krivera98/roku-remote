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
        if let override = override?.trimmingCharacters(in: .whitespacesAndNewlines), !override.isEmpty {
            return override
        }
        if let tv {
            return DeviceStore.device(id: tv.id)?.host ?? tv.host
        }
        if let device = DeviceStore.activeDevice {
            return device.host
        }
        throw RokuError.noDevice
    }
}

// MARK: - TV apps

struct RokuChannelEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Roku App"
    static var defaultQuery = RokuChannelQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        if let data = ChannelStore.cachedIcon(id: id) {
            return DisplayRepresentation(title: "\(name)", image: .init(data: data))
        }
        return DisplayRepresentation(title: "\(name)")
    }

    var channel: RokuChannel { RokuChannel(id: id, name: name) }

    init(_ channel: RokuChannel) {
        id = channel.id
        name = channel.name
    }
}

struct RokuChannelQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [RokuChannelEntity] {
        identifiers.map { id in
            RokuChannelEntity(ChannelStore.channel(id: id) ?? RokuChannel(id: id, name: "App \(id)"))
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
        try await RokuClient(host: address).launch(channelID: channel.id)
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
