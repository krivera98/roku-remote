import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center / Lock Screen / Action button control that presses one Roku button.
/// Add it several times to get, for example, Play/Pause, Mute and Power.
struct RokuButtonControl: ControlWidget {
    static let kind = "RokuButtonControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, intent: RokuControlConfiguration.self) { configuration in
            ControlWidgetButton(action: PressRokuKeyIntent(key: configuration.key, tv: configuration.tv)) {
                Label(configuration.key.title, systemImage: configuration.key.symbol)
            }
        }
        .displayName("Roku Button")
        .description("Press a button on your Roku TV.")
        .promptsForUserConfiguration()
    }
}
