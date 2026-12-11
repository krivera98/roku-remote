import Foundation
import ImageIO
import UniformTypeIdentifiers

/// An app (Roku calls them channels) or TV input, e.g. Netflix or tvinput.hdmi1.
struct RokuChannel: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var name: String
}

/// TV apps and the four app buttons, stored in the App Group so the widget can read them.
enum ChannelStore {
    private static let channelsKey = "channels"
    private static let favoritesKey = "favoriteChannels"

    /// Used for the app buttons until you choose your own. IDs are the same on every Roku.
    static let popular: [RokuChannel] = [
        RokuChannel(id: "12", name: "Netflix"),
        RokuChannel(id: "837", name: "YouTube"),
        RokuChannel(id: "13", name: "Prime Video"),
        RokuChannel(id: "291097", name: "Disney+"),
    ]

    private static var defaults: UserDefaults { DeviceStore.defaults }

    /// Apps last read from your TVs.
    static func cached() -> [RokuChannel] {
        guard let data = defaults.data(forKey: channelsKey),
              let list = try? JSONDecoder().decode([RokuChannel].self, from: data)
        else { return [] }
        return list
    }

    static func merge(_ channels: [RokuChannel]) {
        var list = cached()
        for channel in channels {
            if let i = list.firstIndex(where: { $0.id == channel.id }) {
                list[i] = channel
            } else {
                list.append(channel)
            }
        }
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: channelsKey)
        }
    }

    /// What to offer when picking an app: the TV's apps if known, otherwise popular ones.
    static func choices() -> [RokuChannel] {
        let base = cached().isEmpty ? popular : cached()
        return unique(base + favorites)
    }

    static func channel(id: String) -> RokuChannel? {
        unique(cached() + popular + favorites).first { $0.id == id }
    }

    /// True when app buttons were chosen in the app and can be read here.
    static var hasSavedFavorites: Bool {
        defaults.data(forKey: favoritesKey) != nil
    }

    /// The four app buttons, always exactly four.
    static var favorites: [RokuChannel] {
        get {
            var list: [RokuChannel] = []
            if let data = defaults.data(forKey: favoritesKey),
               let saved = try? JSONDecoder().decode([RokuChannel].self, from: data) {
                list = Array(saved.prefix(4))
            }
            while list.count < 4 { list.append(popular[list.count]) }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(Array(newValue.prefix(4))) {
                defaults.set(data, forKey: favoritesKey)
            }
        }
    }

    /// Reads the app list from the app's active TV and caches it.
    static func refreshFromActiveTV() async {
        guard let host = DeviceStore.activeDevice?.host,
              let list = try? await RokuClient(host: host).channels()
        else { return }
        merge(list)
    }

    private static func unique(_ list: [RokuChannel]) -> [RokuChannel] {
        var seen = Set<String>()
        return list.filter { seen.insert($0.id).inserted }
    }

    // MARK: Icons (cached as files so the widget can show them)

    private static var iconDirectory: URL? {
        let group = DeviceStore.appGroupID
        guard !group.isEmpty,
              let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        let dir = base.appendingPathComponent("ChannelIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func iconFile(id: String) -> URL? {
        let safe = id.replacingOccurrences(of: "/", with: "_")
        return iconDirectory?.appendingPathComponent("\(safe).thumb.png")
    }

    static func cachedIcon(id: String) -> Data? {
        iconFile(id: id).flatMap { try? Data(contentsOf: $0) }
    }

    /// Cached icon, or downloads it from the TV and caches a small copy.
    /// Only the app calls this; widgets read the cache and never wait on the network.
    static func icon(id: String, host: String?) async -> Data? {
        if let data = cachedIcon(id: id) { return data }
        guard let host,
              let original = try? await RokuClient(host: host).icon(channelID: id),
              let data = thumbnail(original)
        else { return nil }
        if let file = iconFile(id: id) { try? data.write(to: file) }
        return data
    }

    /// Shrinks an icon to at most `maxPixelSize` pixels on its longer side.
    /// Widgets refuse to draw when their images are too big, so icons must stay small.
    static func thumbnail(_ data: Data, maxPixelSize: Int = 180) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, UTType.png.identifier as CFString, 1, nil
        ) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
