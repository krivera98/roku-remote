import AppIntents

/// Buttons on a Roku remote. Raw values are Roku External Control Protocol (ECP) key names.
enum RokuKey: String, AppEnum, CaseIterable, Sendable {
    case power = "Power"
    case home = "Home"
    case back = "Back"
    case up = "Up"
    case down = "Down"
    case left = "Left"
    case right = "Right"
    case select = "Select"
    case playPause = "Play"
    case rewind = "Rev"
    case fastForward = "Fwd"
    case instantReplay = "InstantReplay"
    case options = "Info"
    case volumeUp = "VolumeUp"
    case volumeDown = "VolumeDown"
    case mute = "VolumeMute"

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Roku Button"

    static var caseDisplayRepresentations: [RokuKey: DisplayRepresentation] = [
        .power: "Power",
        .home: "Home",
        .back: "Back",
        .up: "Up",
        .down: "Down",
        .left: "Left",
        .right: "Right",
        .select: "OK",
        .playPause: "Play/Pause",
        .rewind: "Rewind",
        .fastForward: "Fast Forward",
        .instantReplay: "Instant Replay",
        .options: "Options",
        .volumeUp: "Volume Up",
        .volumeDown: "Volume Down",
        .mute: "Mute",
    ]

    var title: String {
        switch self {
        case .power: "Power"
        case .home: "Home"
        case .back: "Back"
        case .up: "Up"
        case .down: "Down"
        case .left: "Left"
        case .right: "Right"
        case .select: "OK"
        case .playPause: "Play/Pause"
        case .rewind: "Rewind"
        case .fastForward: "Fast Forward"
        case .instantReplay: "Instant Replay"
        case .options: "Options"
        case .volumeUp: "Volume Up"
        case .volumeDown: "Volume Down"
        case .mute: "Mute"
        }
    }

    /// SF Symbol for the button.
    var symbol: String {
        switch self {
        case .power: "power"
        case .home: "house.fill"
        case .back: "arrow.uturn.backward"
        case .up: "chevron.up"
        case .down: "chevron.down"
        case .left: "chevron.left"
        case .right: "chevron.right"
        case .select: "circle.fill"
        case .playPause: "playpause.fill"
        case .rewind: "backward.fill"
        case .fastForward: "forward.fill"
        case .instantReplay: "arrow.counterclockwise"
        case .options: "asterisk"
        case .volumeUp: "speaker.plus.fill"
        case .volumeDown: "speaker.minus.fill"
        case .mute: "speaker.slash.fill"
        }
    }
}
