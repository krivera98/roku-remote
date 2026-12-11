import SwiftUI

struct RemoteView: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var editingApps = false
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.red.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                }

                HStack {
                    RemoteButton(key: .power, tint: .red.opacity(0.6))
                    Spacer()
                    RemoteButton(key: .back)
                    RemoteButton(key: .home)
                }

                // Arrow pad
                Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                    GridRow { Color.clear.frame(width: 1, height: 1); RemoteButton(key: .up, size: 76); Color.clear.frame(width: 1, height: 1) }
                    GridRow { RemoteButton(key: .left, size: 76); RemoteButton(key: .select, size: 76, tint: .white.opacity(0.28)); RemoteButton(key: .right, size: 76) }
                    GridRow { Color.clear.frame(width: 1, height: 1); RemoteButton(key: .down, size: 76); Color.clear.frame(width: 1, height: 1) }
                }

                HStack(spacing: 28) {
                    RemoteButton(key: .instantReplay)
                    RemoteButton(key: .options)
                }

                HStack(spacing: 28) {
                    RemoteButton(key: .rewind)
                    RemoteButton(key: .playPause)
                    RemoteButton(key: .fastForward)
                }

                HStack(spacing: 28) {
                    RemoteButton(key: .volumeDown)
                    RemoteButton(key: .mute)
                    RemoteButton(key: .volumeUp)
                }

                // The four app buttons (also shown on the widgets)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("App Buttons").font(.headline)
                        Spacer()
                        Button("Edit") { editingApps = true }
                    }
                    HStack(spacing: 10) {
                        ForEach(Array(model.favorites.enumerated()), id: \.offset) { _, channel in
                            ChannelTile(channel: channel, host: model.active?.host ?? "")
                        }
                    }
                }

                // Typing into search boxes on the TV
                HStack {
                    TextField("Type on TV", text: $text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($typing)
                        .submitLabel(.send)
                        .onSubmit {
                            model.send(text: text)
                            text = ""
                        }
                    Button {
                        model.pressRaw("Backspace")
                    } label: {
                        Image(systemName: "delete.left")
                    }
                }
                .padding(12)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                if !model.channels.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Channels").font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                            ForEach(model.channels) { channel in
                                ChannelTile(channel: channel, host: model.active?.host ?? "")
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.immediately)
        .background(
            LinearGradient(
                colors: [Color(red: 0.20, green: 0.09, blue: 0.40), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .task(id: model.active?.id) {
            await model.loadChannels()
        }
        .refreshable {
            await model.loadChannels()
        }
        .sheet(isPresented: $editingApps) {
            AppButtonsEditor()
        }
    }
}

struct RemoteButton: View {
    @Environment(AppModel.self) private var model
    let key: RokuKey
    var size: CGFloat = 60
    var tint: Color = .white.opacity(0.12)

    var body: some View {
        Button {
            model.press(key)
        } label: {
            Group {
                if key == .select {
                    Text("OK").font(.system(.title3, design: .rounded).weight(.heavy))
                } else {
                    Image(systemName: key.symbol).font(.system(size: size * 0.34, weight: .semibold))
                }
            }
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint, in: Circle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(key.title)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct ChannelTile: View {
    @Environment(AppModel.self) private var model
    let channel: RokuChannel
    let host: String

    var body: some View {
        Button {
            model.launch(channel)
        } label: {
            AsyncImage(url: RokuClient(host: host).iconURL(channelID: channel.id)) { image in
                image.resizable().aspectRatio(contentMode: .fit)
            } placeholder: {
                Text(channel.name)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.white.opacity(0.08))
            }
            .aspectRatio(290.0 / 218.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(channel.name)
    }
}

struct AppButtonsEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(0..<4, id: \.self) { index in
                    Picker("Button \(index + 1)", selection: binding(for: index)) {
                        ForEach(model.channelChoices) { channel in
                            Text(channel.name).tag(channel.id)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section {
                    EmptyView()
                } footer: {
                    Text("These four buttons appear in the app and on the Roku Remote and Roku Apps widgets. To give one widget different apps, press and hold it and choose Edit Widget.")
                }
            }
            .navigationTitle("App Buttons")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                if model.channels.isEmpty { await model.loadChannels() }
            }
        }
    }

    private func binding(for index: Int) -> Binding<String> {
        Binding(
            get: { model.favorites[index].id },
            set: { id in
                if let channel = model.channelChoices.first(where: { $0.id == id }) {
                    model.setFavorite(channel, at: index)
                }
            }
        )
    }
}
