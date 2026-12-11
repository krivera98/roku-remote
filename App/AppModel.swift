import SwiftUI
import UIKit
import WidgetKit

@MainActor
@Observable
final class AppModel {
    var devices: [RokuDevice] = DeviceStore.devices()
    var activeID: String? = DeviceStore.activeDevice?.id
    var channels: [RokuChannel] = []
    var favorites: [RokuChannel] = ChannelStore.favorites
    var lastError: String?

    var active: RokuDevice? {
        devices.first { $0.id == activeID } ?? devices.first
    }

    private var client: RokuClient? {
        active.map { RokuClient(host: $0.host) }
    }

    // MARK: TVs

    func select(_ device: RokuDevice) {
        activeID = device.id
        DeviceStore.activeID = device.id
        channels = []
        lastError = nil
        refreshWidgets()
        Task { await loadChannels() }
    }

    func add(_ device: RokuDevice) {
        DeviceStore.upsert(device)
        devices = DeviceStore.devices()
        if activeID == nil || activeID == device.id || devices.count == 1 {
            select(device)
        } else {
            refreshWidgets()
        }
    }

    /// Looks up a TV by IP address and saves it.
    func addHost(_ host: String) async throws {
        let address = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let info = try await RokuClient(host: address).deviceInfo()
        add(RokuDevice(id: info.serial ?? address, name: info.name, host: address, model: info.model))
    }

    func remove(_ device: RokuDevice) {
        DeviceStore.remove(id: device.id)
        devices = DeviceStore.devices()
        if activeID == device.id {
            activeID = DeviceStore.activeID
            channels = []
        }
        refreshWidgets()
    }

    // MARK: App buttons

    /// Apps to choose from for the app buttons.
    var channelChoices: [RokuChannel] {
        var seen = Set<String>()
        let base = channels.isEmpty ? ChannelStore.choices() : channels
        return (base + favorites).filter { seen.insert($0.id).inserted }
    }

    func setFavorite(_ channel: RokuChannel, at index: Int) {
        guard favorites.indices.contains(index) else { return }
        favorites[index] = channel
        ChannelStore.favorites = favorites
        refreshWidgets()
        if let host = active?.host {
            Task {
                _ = await ChannelStore.icon(id: channel.id, host: host)
                refreshWidgets()
            }
        }
    }

    private func refreshWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
    }

    // MARK: Commands

    func press(_ key: RokuKey) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        run { try await $0.keypress(key) }
    }

    func pressRaw(_ name: String) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        run { try await $0.keypress(raw: name) }
    }

    func send(text: String) {
        guard !text.isEmpty else { return }
        run { try await $0.sendText(text) }
    }

    func launch(_ channel: RokuChannel) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        run { try await $0.launch(channelID: channel.id) }
    }

    func loadChannels() async {
        guard let client else { return }
        do {
            channels = try await client.channels()
            ChannelStore.merge(channels)
            // Save the icons where the widget can read them.
            for channel in channels where ChannelStore.cachedIcon(id: channel.id) == nil {
                _ = await ChannelStore.icon(id: channel.id, host: client.host)
            }
            refreshWidgets()
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func run(_ action: @escaping @Sendable (RokuClient) async throws -> Void) {
        guard let client else {
            lastError = RokuError.noDevice.localizedDescription
            return
        }
        Task {
            do {
                try await action(client)
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }
}
