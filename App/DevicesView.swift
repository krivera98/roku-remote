import SwiftUI

struct DevicesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var scanner = NetworkScanner()
    @State private var manualHost = ""
    @State private var addError: String?
    @State private var isAdding = false

    private var newDevices: [RokuDevice] {
        scanner.found.filter { found in !model.devices.contains { $0.id == found.id && $0.host == found.host } }
    }

    var body: some View {
        NavigationStack {
            List {
                if !model.devices.isEmpty {
                    Section("Your TVs") {
                        ForEach(model.devices) { device in
                            Button {
                                model.select(device)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(device.name).foregroundStyle(.primary)
                                        Text(device.host).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if device.id == model.active?.id {
                                        Image(systemName: "checkmark").foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { model.devices[$0] }.forEach(model.remove)
                        }
                    }
                }

                Section {
                    Button {
                        Task { await scanner.scan() }
                    } label: {
                        Label(scanner.isScanning ? "Scanning…" : "Scan Wi-Fi for Roku TVs", systemImage: "magnifyingglass")
                    }
                    .disabled(scanner.isScanning)

                    if scanner.isScanning {
                        ProgressView(value: scanner.progress)
                    }

                    ForEach(newDevices) { device in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                Text([device.model, device.host].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Add") { model.add(device) }
                                .buttonStyle(.bordered)
                        }
                    }

                    if let message = scanner.message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Find TVs")
                }

                Section {
                    HStack {
                        TextField("192.168.1.50", text: $manualHost)
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(addManual)
                        if isAdding {
                            ProgressView()
                        } else {
                            Button("Add", action: addManual)
                                .disabled(manualHost.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    if let addError {
                        Text(addError).font(.footnote).foregroundStyle(.red)
                    }
                } header: {
                    Text("Add by IP Address")
                } footer: {
                    Text("Find it on the TV under Settings > Network > About. Tip: give the TV a fixed IP (DHCP reservation) in your router so the widget keeps working.")
                }

                Section("Troubleshooting") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sharing with widgets")
                            .font(.footnote.weight(.semibold))
                        Text(DeviceStore.sharingStatus)
                            .font(.caption.monospaced())
                            .foregroundStyle(DeviceStore.isShared ? Color.secondary : Color.red)
                            .textSelection(.enabled)
                        if !DeviceStore.isShared {
                            Text("Widgets can't see your saved TVs. Type the TV's IP in Edit Widget once; new widgets will remember it.")
                                .font(.caption)
                        }
                    }
                    if let failure = WidgetLog.last {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Last widget error, \(failure.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.footnote.weight(.semibold))
                            Text(failure.message)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    Text("If buttons do nothing, on the TV open Settings > System > Advanced system settings > Control by mobile apps and set Network access to Default or Permissive.")
                        .font(.footnote)
                    Text("To turn the TV on from the remote, enable Settings > System > Power > Fast TV start.")
                        .font(.footnote)
                }
            }
            .navigationTitle("TVs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                if model.devices.isEmpty { await scanner.scan() }
            }
        }
    }

    private func addManual() {
        let host = manualHost
        guard !host.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isAdding = true
        addError = nil
        Task {
            defer { isAdding = false }
            do {
                try await model.addHost(host)
                manualHost = ""
            } catch {
                addError = "Couldn't reach a Roku at \(host). \(error.localizedDescription)"
            }
        }
    }
}
