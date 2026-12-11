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

    /// The App Group shared with the widget.
    ///
    /// Sideloading tools (Impactor, AltStore, SideStore) re-sign the app and rename the
    /// group, e.g. `group.x.rokuremote` becomes `group.x.rokuremote.TEAMID`. So the
    /// group that was really granted is read from the installed provisioning profile,
    /// and the build-time value is only the fallback.
    static let appGroupID: String = {
        let configured = (Bundle.main.object(forInfoDictionaryKey: "RokuAppGroupID") as? String) ?? ""
        let granted = provisionedAppGroups()
        let candidates = granted.filter { $0.hasPrefix(configured) && !configured.isEmpty }
            + granted
            + [configured]
        return candidates.first { group in
            !group.isEmpty
                && FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
        } ?? configured
    }()

    /// App Groups listed in this bundle's embedded.mobileprovision (empty in the simulator).
    private static func provisionedAppGroups() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              // The profile is a signed blob with a plain XML plist inside it.
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else { return [] }
        return groups
    }

    /// True when this app or widget really has the shared App Group container.
    static var isShared: Bool {
        !appGroupID.isEmpty
            && FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil
    }

    /// A short status line for troubleshooting.
    static var sharingStatus: String {
        let groups = provisionedAppGroups()
        let granted = groups.isEmpty ? "none" : groups.joined(separator: ", ")
        return "\(isShared ? "OK" : "NOT SHARED") · using \(appGroupID.isEmpty ? "(none)" : appGroupID) · granted: \(granted)"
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
