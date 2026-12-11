import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center / Lock Screen / Action button control that presses one Roku button.
/// Add it several times to get, for example, Play/Pause, Mute and Power.
struct RokuButtonControl: ControlWidget {
    static let kind = "RokuButtonControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, intent: RokuControlConfiguration.self) { configuration in
            ControlWidgetButton(action: WidgetPressKeyIntent(key: configuration.key, deviceID: configuration.tv?.id, host: nil)) {
                Label(configuration.key.title, systemImage: configuration.key.symbol)
            }
        }
        .displayName("Roku Button")
        .description("Press a button on your Roku TV.")
        .promptsForUserConfiguration()
    }
}

/// A Control Center / Lock Screen / Action button control that opens an app on the TV.
struct RokuAppControl: ControlWidget {
    static let kind = "RokuAppControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, intent: RokuAppControlConfiguration.self) { configuration in
            let channel = configuration.channel?.channel ?? ChannelStore.favorites[0]
            ControlWidgetButton(action: WidgetLaunchAppIntent(channel: channel, deviceID: configuration.tv?.id, host: nil)) {
                Label(channel.name, systemImage: "play.tv")
            }
        }
        .displayName("Roku App")
        .description("Open an app on your Roku TV.")
        .promptsForUserConfiguration()
    }
}
