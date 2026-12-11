import Foundation

/// A Roku TV saved by the user.
struct RokuDevice: Codable, Identifiable, Hashable, Sendable {
    /// Serial number reported by the TV (falls back to the IP address).
    var id: String
    var name: String
    /// IP address or host name on the local network.
    var host: String
    var model: String?
}

/// Saved TVs, stored in the App Group so the widget can read them.
enum DeviceStore {
    private static let devicesKey = "devices"
    private static let activeKey = "activeDeviceID"

    static var appGroupID: String {
        (Bundle.main.object(forInfoDictionaryKey: "RokuAppGroupID") as? String) ?? ""
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func devices() -> [RokuDevice] {
        guard let data = defaults.data(forKey: devicesKey),
              let list = try? JSONDecoder().decode([RokuDevice].self, from: data)
        else { return [] }
        return list
    }

    static func save(_ devices: [RokuDevice]) {
        if let data = try? JSONEncoder().encode(devices) {
            defaults.set(data, forKey: devicesKey)
        }
    }

    static func device(id: String?) -> RokuDevice? {
        guard let id else { return nil }
        return devices().first { $0.id == id }
    }

    static var activeID: String? {
        get { defaults.string(forKey: activeKey) }
        set { defaults.set(newValue, forKey: activeKey) }
    }

    /// The TV the app last controlled, or the first saved one.
    static var activeDevice: RokuDevice? {
        device(id: activeID) ?? devices().first
    }

    /// Adds a TV, or updates it (e.g. its IP address changed) if already saved.
    static func upsert(_ device: RokuDevice) {
        var list = devices()
        if let i = list.firstIndex(where: { $0.id == device.id }) {
            list[i] = device
        } else {
            list.append(device)
        }
        save(list)
    }

    static func remove(id: String) {
        save(devices().filter { $0.id != id })
        if activeID == id { activeID = devices().first?.id }
    }
}
