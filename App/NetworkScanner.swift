import Foundation
import Observation

/// Finds Roku TVs by asking every address on the Wi-Fi subnet for /query/device-info.
/// (Uses plain HTTP, so it needs no special multicast entitlement.)
@MainActor
@Observable
final class NetworkScanner {
    var isScanning = false
    var progress = 0.0
    var found: [RokuDevice] = []
    var message: String?

    func scan() async {
        guard !isScanning else { return }
        isScanning = true
        progress = 0
        found = []
        message = nil
        defer { isScanning = false }

        guard let hosts = LocalNetwork.candidateHosts(), !hosts.isEmpty else {
            message = "Connect your iPhone to the same Wi-Fi network as your TV, then scan again."
            return
        }

        var done = 0
        var pending = hosts.makeIterator()
        await withTaskGroup(of: RokuDevice?.self) { group in
            for _ in 0..<40 {
                guard let host = pending.next() else { break }
                group.addTask { await Self.probe(host) }
            }
            while let result = await group.next() {
                done += 1
                progress = Double(done) / Double(hosts.count)
                if let result, !found.contains(where: { $0.id == result.id }) {
                    found.append(result)
                }
                if let host = pending.next() {
                    group.addTask { await Self.probe(host) }
                }
            }
        }

        if found.isEmpty {
            message = "No Roku TVs found. If iOS asked about Local Network access, allow it and scan again. You can also add the TV by IP address (on the TV: Settings > Network > About)."
        }
    }

    nonisolated private static func probe(_ host: String) async -> RokuDevice? {
        guard let info = try? await RokuClient(host: host).deviceInfo(timeout: 1.5) else { return nil }
        return RokuDevice(id: info.serial ?? host, name: info.name, host: host, model: info.model)
    }
}

enum LocalNetwork {
    /// Every address on the Wi-Fi subnet except our own (at most a /24).
    static func candidateHosts() -> [String]? {
        guard let wifi = wifiIPv4() else { return nil }
        let (ip, mask) = wifi
        let effectiveMask: UInt32 = mask < 0xFFFF_FF00 ? 0xFFFF_FF00 : mask
        let network = ip & effectiveMask
        let broadcast = network | ~effectiveMask
        guard broadcast > network &+ 1 else { return nil }
        return ((network + 1)..<broadcast).filter { $0 != ip }.map(format)
    }

    private static func format(_ address: UInt32) -> String {
        "\((address >> 24) & 0xFF).\((address >> 16) & 0xFF).\((address >> 8) & 0xFF).\(address & 0xFF)"
    }

    /// IPv4 address and netmask of the Wi-Fi interface (en0), in host byte order.
    private static func wifiIPv4() -> (UInt32, UInt32)? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }

        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            guard String(cString: interface.ifa_name) == "en0",
                  let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET),
                  let netmask = interface.ifa_netmask
            else { continue }
            let ip = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            let mask = netmask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            return (ip, mask)
        }
        return nil
    }
}
