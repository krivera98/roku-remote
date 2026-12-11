import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var showDevices = false

    var body: some View {
        NavigationStack {
            Group {
                if model.active != nil {
                    RemoteView(showDevices: $showDevices)
                        .toolbar(.hidden, for: .navigationBar)
                } else {
                    ContentUnavailableView {
                        Label("No TV Yet", systemImage: "tv")
                    } description: {
                        Text("Add your Roku TV to start. Your iPhone must be on the same Wi-Fi network.")
                    } actions: {
                        Button("Add a TV") { showDevices = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .background(Theme.background.ignoresSafeArea())
                }
            }
            .sheet(isPresented: $showDevices) {
                DevicesView()
            }
        }
        .onAppear {
            if model.devices.isEmpty { showDevices = true }
        }
    }
}
