# Roku Remote for iPhone (with Home Screen widget)

An iPhone app that controls a Roku TV over your Wi-Fi. Its widget buttons
press the TV's buttons **without opening the app**.

- **Home Screen widget** (small, medium, large). Each button is an
  interactive widget button (iOS 17+) that runs an App Intent in the
  background, so the app never opens.
- **Control Center button** (iOS 18). Add "Roku Button" to Control Center,
  the Lock Screen or the Action button, and pick which key it presses:
  Play/Pause, Mute, Power, and so on. Add it more than once for more keys.
- **Shortcuts / Siri**: the "Press Roku Button" action works in Shortcuts.
- **The app**: finds TVs on your Wi-Fi, gives you a full remote, lets you type
  into TV search boxes, and has a channel grid that opens apps on the TV.

It uses Roku's External Control Protocol: plain HTTP to port 8060 on the TV
(for example `POST http://192.168.1.50:8060/keypress/Home`). There's no cloud
service or account, and no third-party code.

## What you need

- A Mac with Xcode 16 or newer
- An iPhone on iOS 18 or newer, on the same Wi-Fi as the TV
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- An Apple ID signed in to Xcode. A paid Apple Developer account works best
  (see "Free Apple ID" below).

## Build and install

1. Open `project.yml` and fill in the three `EDIT ME` settings:
   - `DEVELOPMENT_TEAM`: your Team ID (Xcode > Settings > Accounts, select the team)
   - `BUNDLE_ID_PREFIX`: something unique, such as `com.yourname`
   - `APP_GROUP_ID`: leave it as it is, unless you want a different name
2. Generate the project and open it:
   ```sh
   cd roku-remote
   xcodegen generate
   open RokuRemote.xcodeproj
   ```
3. Plug in your iPhone, choose it as the run destination, select the
   **RokuRemote** scheme and press Run. With automatic signing, Xcode registers
   the App Group for you.
4. On the iPhone, open the app. When iOS asks to find devices on your local
   network, tap **Allow**. The widget needs this permission too. Then
   let it scan, or type the TV's IP address, and tap **Add**.
5. Long-press the Home Screen > **Edit** > **Add Widget** > **Roku Remote**.
   Press and hold the widget > **Edit Widget** to choose a TV if you have more
   than one.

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
| Intents | `Shared/Intents.swift` | `PressRokuKeyIntent` (`openAppWhenRun = false`), the TV entity, widget and control settings |
| Widget | `Widget/RemoteWidget.swift` | Layouts; each key is `Button(intent: PressRokuKeyIntent(...))` |
| Control | `Widget/RokuButtonControl.swift` | Control Center / Lock Screen button |
| App | `App/*` | Remote, TV discovery (scans your /24 subnet over HTTP), typing, channels |

`Shared/` is compiled into both the app and the widget extension, so the widget
runs the HTTP request itself when you tap a button.

## Free Apple ID (no paid developer account)

- Apps installed with a free account stop working after **7 days**. Run them
  from Xcode again to renew.
- If Xcode won't sign the App Group with a free account, remove the two
  `entitlements:` blocks from `project.yml` and regenerate. The widget then
  can't see the TVs saved in the app. Instead, open **Edit Widget** and type the
  TV's IP address in the **IP Address** field. Control Center buttons need the
  App Group in this case, so they won't work.

## Troubleshooting

- **Widget buttons do nothing**: open the app once and press a button there.
  If that also fails, check Settings > Privacy & Security > Local Network >
  Roku Remote is on, and check the TV settings above.
- **"No Roku TVs found"**: the phone must be on the same Wi-Fi as the TV and
  not on a guest network. Some mesh routers isolate devices; add the TV by IP.
- **Volume buttons don't work**: they only work on Roku TVs, on sticks that
  control the TV over HDMI-CEC, or with a Roku soundbar.
