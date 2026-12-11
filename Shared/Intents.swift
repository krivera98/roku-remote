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

// MARK: - Widget configuration ("Edit Widget" on the home screen)

struct RemoteWidgetConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Roku Remote"
    static var description = IntentDescription("Choose which Roku TV this widget controls.")

    @Parameter(title: "TV", description: "Leave empty to use the TV last used in the app.")
    var tv: RokuDeviceEntity?

    @Parameter(title: "IP Address", description: "Optional. Type the TV's IP address if it isn't in the list.")
    var host: String?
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
