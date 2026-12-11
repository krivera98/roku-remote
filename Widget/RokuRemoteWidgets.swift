import SwiftUI
import WidgetKit

@main
struct RokuRemoteWidgets: WidgetBundle {
    var body: some Widget {
        RemoteWidget()
        AppsWidget()
        RokuButtonControl()
        RokuAppControl()
    }
}
