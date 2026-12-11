import Foundation

enum RokuError: LocalizedError {
    case noDevice
    case invalidHost
    case badStatus(Int)

    var errorDescription: String? {
        switch self {
        case .noDevice:
            "No Roku TV is set up. Open Roku Remote to add one."
        case .invalidHost:
            "That doesn't look like a valid IP address."
        case .badStatus(403):
            "The TV refused the command. On the TV, set Settings > System > Advanced system settings > Control by mobile apps to Enabled."
        case .badStatus(let code):
            "The TV answered with HTTP \(code)."
        }
    }
}

struct RokuDeviceInfo: Sendable {
    var name: String
    var model: String?
    var serial: String?
}

/// Talks to a Roku over its External Control Protocol (HTTP on port 8060).
struct RokuClient: Sendable {
    let host: String
    /// Seconds to wait for the TV to answer a command.
    var timeout: TimeInterval = 4
    static let port = 8060

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 8
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    private func url(_ path: String) throws -> URL {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: "http://\(trimmed):\(Self.port)/\(path)")
        else { throw RokuError.invalidHost }
        return url
    }

    // MARK: Commands

    func keypress(_ key: RokuKey) async throws {
        try await post("keypress/\(key.rawValue)")
    }

    func keypress(raw name: String) async throws {
        try await post("keypress/\(name)")
    }

    /// Types text into the TV's on-screen keyboard, one character at a time.
    func sendText(_ text: String) async throws {
        for scalar in text.unicodeScalars {
            let char = String(scalar)
            let encoded = char.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? char
            try await post("keypress/Lit_\(encoded)")
        }
    }

    func launch(channelID: String) async throws {
        try await post("launch/\(channelID)")
    }

    // MARK: Queries

    func deviceInfo(timeout: TimeInterval = 4) async throws -> RokuDeviceInfo {
        let data = try await get("query/device-info", timeout: timeout)
        var values: [String: String] = [:]
        for element in FlatXMLParser.parse(data) where values[element.name] == nil {
            values[element.name] = element.text
        }
        guard values["device-info"] != nil || values["model-name"] != nil else {
            throw RokuError.badStatus(0)
        }
        let name = [values["user-device-name"], values["friendly-device-name"], values["model-name"]]
            .compactMap { $0 }
            .first { !$0.isEmpty } ?? "Roku"
        let serial = [values["serial-number"], values["device-id"]]
            .compactMap { $0 }
            .first { !$0.isEmpty }
        return RokuDeviceInfo(name: name, model: values["model-name"], serial: serial)
    }

    func channels() async throws -> [RokuChannel] {
        let data = try await get("query/apps")
        return FlatXMLParser.parse(data)
            .filter { $0.name == "app" }
            .compactMap { element in
                guard let id = element.attributes["id"] else { return nil }
                return RokuChannel(id: id, name: element.text)
            }
    }

    func icon(channelID: String, timeout: TimeInterval = 3) async throws -> Data {
        try await get("query/icon/\(channelID)", timeout: timeout)
    }

    func iconURL(channelID: String) -> URL? {
        try? url("query/icon/\(channelID)")
    }

    // MARK: HTTP

    private func post(_ path: String) async throws {
        var request = URLRequest(url: try url(path))
        request.httpMethod = "POST"
        request.httpBody = Data()
        request.timeoutInterval = timeout
        let (_, response) = try await Self.session.data(for: request)
        try Self.check(response)
    }

    private func get(_ path: String, timeout: TimeInterval = 4) async throws -> Data {
        var request = URLRequest(url: try url(path))
        request.timeoutInterval = timeout
        let (data, response) = try await Self.session.data(for: request)
        try Self.check(response)
        return data
    }

    private static func check(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw RokuError.badStatus(http.statusCode)
        }
    }
}

/// Minimal XML reader: returns every element with its attributes and text.
final class FlatXMLParser: NSObject, XMLParserDelegate {
    struct Element {
        let name: String
        let attributes: [String: String]
        var text: String
    }

    private var elements: [Element] = []
    private var stack: [Int] = []

    static func parse(_ data: Data) -> [Element] {
        let delegate = FlatXMLParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.elements
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        elements.append(Element(name: elementName, attributes: attributeDict, text: ""))
        stack.append(elements.count - 1)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if let index = stack.last { elements[index].text += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        if let index = stack.popLast() {
            elements[index].text = elements[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}
