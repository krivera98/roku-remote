# Roku Remote for iPhone (with Home Screen widget)

[![Build IPA](https://github.com/krivera98/roku-remote/actions/workflows/build-ipa.yml/badge.svg)](https://github.com/krivera98/roku-remote/actions/workflows/build-ipa.yml) · [Download the latest IPA](https://github.com/krivera98/roku-remote/releases/tag/roku-remote-latest)

An iPhone app that controls a Roku TV over your Wi-Fi. Its widget buttons
press the TV's buttons **without opening the app**.

- **Home Screen widget** (small, medium, large). Each button is an
  interactive widget button (iOS 17+) that runs an App Intent in the
  background, so the app never opens.
- **Four app buttons**, like the app shortcut buttons on a Roku remote.
  Each one opens an app on the TV (Netflix, YouTube, an HDMI input, anything
  installed). Set them in the app under **App Buttons > Edit**. They appear in
  the app, on the large and medium Remote widget, and on the **Roku Apps**
  widget. To give one widget different apps, choose **Edit Widget** and set
  **App Button 1–4**. Until you choose, they're Netflix, YouTube, Prime Video
  and Disney+.
- **Control Center button** (iOS 18). Add "Roku Button" to Control Center,
  the Lock Screen or the Action button, and pick which key it presses:
  Play/Pause, Mute, Power, and so on. Add it more than once for more keys.
  There's also a **Roku App** control that opens an app of your choice.
- **Shortcuts / Siri**: "Press Roku Button" and "Open Roku App" actions.
- **The app**: finds TVs on your Wi-Fi, gives you a full remote, lets you type
  into TV search boxes, and has a channel grid that opens apps on the TV.

It uses Roku's External Control Protocol: plain HTTP to port 8060 on the TV
(for example `POST http://192.168.1.50:8060/keypress/Home`). There's no cloud
service or account, and no third-party code.

## Install by sideloading (Impactor), no Mac needed

GitHub Actions builds an unsigned `RokuRemote.ipa` on a Mac runner on every push. You sign and install it with your own Apple ID using
[Impactor](https://github.com/claration/impactor). A free Apple ID works.

1. **Get the IPA.** In this repository on GitHub, open **Releases** and pick
   **Roku Remote (latest build)**, then download `RokuRemote.ipa`. Or open
   **Actions** > **Roku Remote IPA** > the latest run > **Artifacts** (that
   download is a zip with the `.ipa` inside). To build again by hand, use
   **Run workflow** on that page.
2. **Sideload it.** Connect your iPhone, open Impactor, sign in with your Apple
   ID, and drag `RokuRemote.ipa` in. Keep the widget extension included, and
   leave Impactor's App Group handling on. Impactor registers the app, the
   widget and the shared App Group (it adds your team ID to the group name).
   The app finds the renamed group on its own.
3. **On the iPhone**, turn on **Settings > Privacy & Security > Developer
   Mode** if asked and restart. Then trust your Apple ID under **Settings >
   General > VPN & Device Management**.
4. Open **Roku Remote**. When iOS asks to find devices on your local network,
   tap **Allow**. The widget needs this permission too. Add your TV.
5. Add the widgets: long-press the Home Screen > **Edit** > **Add Widget** >
   **Roku Remote** or **Roku Apps**.

**Free Apple ID limits:** the app stops opening after **7 days**, so sideload it
again with Impactor each week. Your saved TVs and settings stay. A free account
can have 3 sideloaded apps at once, and this one counts as one. It also uses 2 of
your 10 App IDs per week (the app and the widget). If Impactor says the bundle ID
is taken, give it a different one in Impactor's install options.

## Build in Xcode instead (Mac)

You need Xcode 16 or newer, an iPhone on iOS 18 or newer, and
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. In `project.yml`, set `DEVELOPMENT_TEAM` to your Team ID (Xcode > Settings >
   Accounts). Change `BUNDLE_ID_PREFIX` if Xcode says the ID is taken.
2. Generate the project and open it:
   ```sh
   git clone https://github.com/krivera98/roku-remote
   cd roku-remote
   xcodegen generate
   open RokuRemote.xcodeproj
   ```
3. Choose your iPhone and press Run. Then continue from step 4 above.

Run `xcodegen generate` again whenever you add or rename files. The
`.xcodeproj` and Info.plists are generated, so they aren't in git.

## Set up the TV

- **Control by mobile apps**: Settings > System > Advanced system settings >
  Control by mobile apps > Network access: **Default** or **Permissive**. If
  it's **Disabled** (or sometimes **Limited**), the TV ignores the buttons or
  returns HTTP 403.
- **Fast TV start** (Roku TVs): Settings > System > Power > Fast TV start.
  Turn it on, or the TV's network is off while the TV is off and **Power**
  can't wake it.
- **A fixed IP**: create a DHCP reservation for the TV in your router so its
  address doesn't change. If it does change, open the app and scan again: the
  saved TV is updated automatically (matched by serial number).

## How it works

| Piece | File | What it does |
|---|---|---|
| Key list | `Shared/RokuKey.swift` | Remote buttons and their ECP names |
| HTTP client | `Shared/RokuClient.swift` | keypress, launch, device-info, apps, icons |
| Saved TVs | `Shared/RokuDevice.swift` | Stored in the App Group so the widget can read them |
| TV apps | `Shared/Channels.swift` | The TV's app list, the four app buttons, and cached app icons |
| Intents | `Shared/Intents.swift` | `PressRokuKeyIntent` and `LaunchRokuChannelIntent` (`openAppWhenRun = false`), TV and app entities, widget and control settings |
| Widgets | `Widget/RemoteWidget.swift`, `Widget/AppsWidget.swift` | Layouts; each key is `Button(intent: ...)` |
| Controls | `Widget/RokuButtonControl.swift` | Control Center / Lock Screen buttons |
| Icon | `tools/make_icon.py` | Draws `AppIcon.png`; edit the colors and run it again |
| App | `App/*` | Remote, TV discovery (scans your /24 subnet over HTTP), typing, channels |

`Shared/` is compiled into both the app and the widget extension, so the widget
runs the HTTP request itself when you tap a button.

## Troubleshooting

- **App buttons show names instead of logos**: open the app while connected
  to the TV once. It saves the TV's app icons where the widget can read them.

- **App crashes on launch after sideloading**: sideload again with the widget
  extension included and App Groups enabled in Impactor.
- **The widget says "Open Roku Remote to add your TV" even after adding one**:
  the app and the widget didn't get the same App Group. Sideload again. As a
  fallback, choose **Edit Widget** and type the TV's IP address.
- **Widget buttons do nothing**: open the app once and press a button there.
  If that also fails, check Settings > Privacy & Security > Local Network >
  Roku Remote is on, and check the TV settings above.
- **"No Roku TVs found"**: the phone must be on the same Wi-Fi as the TV and
  not on a guest network. Some mesh routers isolate devices; add the TV by IP.
- **Volume buttons don't work**: they only work on Roku TVs, on sticks that
  control the TV over HDMI-CEC, or with a Roku soundbar.
