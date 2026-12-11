import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var showDevices = false

    var body: some View {
        NavigationStack {
            Group {
                if model.active != nil {
                    RemoteView()
                } else {
                    ContentUnavailableView {
                        Label("No TV Yet", systemImage: "tv")
                    } description: {
                        Text("Add your Roku TV to start. Your iPhone must be on the same Wi-Fi network.")
                    } actions: {
                        Button("Add a TV") { showDevices = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle(model.active?.name ?? "Roku Remote")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(model.devices) { device in
                            Button {
                                model.select(device)
                            } label: {
                                if device.id == model.active?.id {
                                    Label(device.name, systemImage: "checkmark")
                                } else {
                                    Text(device.name)
                                }
                            }
                        }
                        Divider()
                        Button("Manage TVs…", systemImage: "gearshape") { showDevices = true }
                    } label: {
                        Image(systemName: "tv")
                    }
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
