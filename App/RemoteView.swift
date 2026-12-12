import SwiftUI

struct RemoteView: View {
    @Environment(AppModel.self) private var model
    @Binding var showDevices: Bool
    @State private var text = ""
    @State private var editingApps = false
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(Theme.icon)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.pink.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                navigationPanel
                playbackPanel
                appsPanel
                keyboard

                if !model.channels.isEmpty {
                    channelsPanel
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.background.ignoresSafeArea())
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

    // MARK: Sections

    /// TV name (tap to switch TVs) and the white Power button.
    private var header: some View {
        HStack(alignment: .center) {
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
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(model.active?.name ?? "Roku")
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .foregroundStyle(Theme.icon)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.label)
                    }
                    Text(model.active?.host ?? "")
                        .font(.caption)
                        .foregroundStyle(Theme.label)
                }
            }
            Spacer()
            KnobButton(key: .power, size: 50, light: true)
        }
        .padding(.top, 12)
    }

    private var navigationPanel: some View {
        VStack(spacing: 24) {
            HStack {
                KnobButton(key: .back, label: "Back")
                Spacer()
                KnobButton(key: .home, label: "Home")
                Spacer()
                KnobButton(key: .instantReplay, label: "Replay")
                Spacer()
                KnobButton(key: .options, label: "Options")
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
            AppDPad(size: 224)
                .padding(.vertical, 6)
        }
        .panel()
    }

    private var playbackPanel: some View {
        HStack(spacing: 18) {
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    KnobButton(key: .rewind, size: 46)
                    PlayKnob(size: 116)
                    KnobButton(key: .fastForward, size: 46)
                }
                Text("Play / Pause")
                    .font(.caption)
                    .foregroundStyle(Theme.label)
            }
            .frame(maxWidth: .infinity)

            Rectangle().fill(Theme.hairline).frame(width: 1)

            VolumeWheel()
        }
        .panel()
    }

    private var appsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Apps")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.icon)
                Spacer()
                Button("Edit") { editingApps = true }
                    .font(.subheadline)
                    .foregroundStyle(Theme.label)
            }
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(model.favorites.enumerated()), id: \.offset) { _, channel in
                    AppShortcut(channel: channel)
                }
            }
        }
        .panel()
    }

    /// Typing into search boxes on the TV.
    private var keyboard: some View {
        HStack(spacing: 10) {
            Image(systemName: "keyboard")
                .foregroundStyle(Theme.label)
            TextField("Type on TV", text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($typing)
                .submitLabel(.send)
                .foregroundStyle(Theme.icon)
                .onSubmit {
                    model.send(text: text)
                    text = ""
                }
            Button {
                model.pressRaw("Backspace")
            } label: {
                Image(systemName: "delete.left")
                    .foregroundStyle(Theme.icon)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Theme.panel, in: Capsule())
    }

    private var channelsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("All Apps")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.icon)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                ForEach(model.channels) { channel in
                    ChannelTile(channel: channel, host: model.active?.host ?? "")
                }
            }
        }
        .panel()
    }
}

// MARK: - Building blocks

private extension View {
    func panel() -> some View {
        padding(20)
            .frame(maxWidth: .infinity)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Round button with an optional small label underneath.
struct KnobButton: View {
    @Environment(AppModel.self) private var model
    let key: RokuKey
    var label: String? = nil
    var size: CGFloat = 52
    var light = false

    var body: some View {
        VStack(spacing: 7) {
            Button {
                model.press(key)
            } label: {
                Image(systemName: key.symbol)
                    .font(.system(size: size * 0.34, weight: .regular))
                    .foregroundStyle(light ? Color.black.opacity(0.8) : Theme.icon)
                    .frame(width: size, height: size)
                    .background(KnobFace(light: light))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(key.title)

            if let label {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(Theme.label)
            }
        }
    }
}

/// Round arrow pad with dot arrows, a dark OK button, and guide lines on the sides.
struct AppDPad: View {
    @Environment(AppModel.self) private var model
    var size: CGFloat

    var body: some View {
        ZStack {
            HStack {
                Rectangle().fill(Theme.hairline).frame(width: 28, height: 1)
                Spacer()
                Rectangle().fill(Theme.hairline).frame(width: 28, height: 1)
            }
            .frame(width: size + 80)

            DPadFace()
                .frame(width: size, height: size)

            VStack(spacing: 0) {
                arrow(.up).frame(width: size * 0.42, height: size * 0.32)
                HStack(spacing: 0) {
                    arrow(.left).frame(width: size * 0.32)
                    Button {
                        model.press(.select)
                    } label: {
                        OKFace(fontSize: size * 0.08)
                    }
                    .buttonStyle(PressScaleStyle())
                    .frame(width: size * 0.38, height: size * 0.38)
                    .accessibilityLabel("OK")
                    arrow(.right).frame(width: size * 0.32)
                }
                .frame(height: size * 0.38)
                arrow(.down).frame(width: size * 0.42, height: size * 0.32)
            }
            .frame(width: size, height: size)
        }
    }

    private func arrow(_ key: RokuKey) -> some View {
        Button {
            model.press(key)
        } label: {
            ArrowDot(size: 7)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(key.title)
    }
}

/// Big play/pause button inside a ribbed ring.
struct PlayKnob: View {
    @Environment(AppModel.self) private var model
    var size: CGFloat

    var body: some View {
        Button {
            model.press(.playPause)
        } label: {
            ZStack {
                Circle().fill(Color.black.opacity(0.35))
                KnurlRing()
                    .padding(2)
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(white: 0.24), Color(white: 0.08)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .padding(size * 0.15)
                    .shadow(color: .black.opacity(0.6), radius: 6, y: 3)
                Image(systemName: "play.fill")
                    .font(.system(size: size * 0.18))
                    .foregroundStyle(Theme.icon)
                    .offset(x: size * 0.015)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("Play/Pause")
    }
}

/// Volume scroll wheel: roll it up or down; every notch sends one volume step.
/// The rail beside it has + and − marks that can also be tapped. Mute sits underneath.
struct VolumeWheel: View {
    @Environment(AppModel.self) private var model
    var height: CGFloat = 196

    /// Points of drag per volume step.
    private let notch: CGFloat = 16
    @State private var phase: CGFloat = 0
    @State private var lastTranslation: CGFloat = 0
    @State private var steps = 0
    @State private var sent = 0

    var body: some View {
        VStack(spacing: 12) {
            Text(steps == 0 ? "Volume" : (steps > 0 ? "+\(steps)" : "\(steps)"))
                .font(.caption.monospacedDigit())
                .foregroundStyle(steps == 0 ? Theme.label : Theme.icon)
                .animation(nil, value: steps)

            HStack(spacing: 10) {
                VolumeWheelFace(vertical: true, phase: phase)
                    .frame(width: 52, height: height)
                    .contentShape(Rectangle())
                    .gesture(dragToTurn)
                    .accessibilityElement()
                    .accessibilityLabel("Volume")
                    .accessibilityHint("Swipe up or down to change the volume.")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: model.press(.volumeUp)
                        case .decrement: model.press(.volumeDown)
                        @unknown default: break
                        }
                    }

                scale
                    .frame(height: height)
            }

            KnobButton(key: .mute, label: "Mute", size: 38)
        }
    }

    /// Thin rail with tappable + and − marks, like the side scale of a mixing desk.
    private var scale: some View {
        VStack(spacing: 6) {
            Button { model.press(.volumeUp) } label: { VolumeMark(symbol: "plus", size: 22) }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Volume Up")
            ZStack {
                Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1)
                Rectangle().fill(Theme.label).frame(width: 9, height: 1)
            }
            Button { model.press(.volumeDown) } label: { VolumeMark(symbol: "minus", size: 22) }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Volume Down")
        }
    }

    private var dragToTurn: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let dy = value.translation.height
                phase += dy - lastTranslation
                lastTranslation = dy
                // Up is louder. Send one key press for each notch passed.
                steps = Int((-dy / notch).rounded(.towardZero))
                while sent < steps { model.press(.volumeUp); sent += 1 }
                while sent > steps { model.press(.volumeDown); sent -= 1 }
            }
            .onEnded { _ in
                lastTranslation = 0
                steps = 0
                sent = 0
            }
    }
}

/// One of the four app buttons: icon tile with the name underneath.
struct AppShortcut: View {
    @Environment(AppModel.self) private var model
    let channel: RokuChannel

    var body: some View {
        Button {
            model.launch(channel)
        } label: {
            VStack(spacing: 8) {
                ChannelIconView(channel: channel, icon: ChannelStore.cachedIcon(id: channel.id))
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                Text(channel.name)
                    .font(.caption2)
                    .foregroundStyle(Theme.label)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("Open \(channel.name)")
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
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
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                ChannelIconView(channel: channel, icon: nil)
            }
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
