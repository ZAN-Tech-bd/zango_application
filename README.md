# ZanGo — ZAN Tech Robot Controller

**ZanGo** is a Flutter app that controls ZAN Tech robots from your phone, tablet, or computer.  
Drive an RC car, walk and dance a robo dog, and voice-control smart-home devices — all from one hub.

> Version: `1.2.0+4` | Flutter SDK: `^3.13.5` | Builds: Android, iOS, Windows, macOS, Linux, Web

---

## 📱 What's inside

| Screen | What it does |
|--------|--------------|
| **Hub** | Pick an app: RC Car, Robo Dog, or Voice Assistant. Shows the robot mascot and a greeting. |
| **RC Car** | Drive & steer with one or two joysticks, arrow buttons or tilt, set speed (Low/Med/Turbo, a speed bar, or by how far the stick is pushed), headlights, rear lights, hazard blinkers, horn, and STOP. |
| **Robo Dog** | Walk with a 4-way joystick, posture presets (Stand/Crouch/Play Bow), tricks (Wave/Sit/Dance/Moon/Spin/Bounce), and custom moves. |
| **Line Follower (LFR)** | Start/stop, see the sensors, tune Kp/Ki/Kd and speed, save in the robot. Robot code is in [`firmware/`](firmware/README.md). |
| **My Panel** | Build your own control panel: buttons, switches, sliders, joystick, values, gauges and charts. |
| **Voice Assistant** | Speak commands ("Forward", "Do a dance", "Headlights on", "Stop") or tap chips. Control smart-home devices (Light, Fan, Plug). |
| **Serial Monitor** | Live TX/RX log of everything sent to and received from the robot, plus a manual "Send" box. Stays open while you drive. |

---

## 🔌 Connection types

ZanGo talks to your robot over text lines. Pick the link that matches your hardware:

| Type | For | Notes |
|------|-----|-------|
| **Bluetooth Classic** | HC-05, HC-06 | Android only. Pair first (PIN `1234` or `0000`). |
| **Bluetooth LE** | HM-10, ESP32 (Nordic UART) | Android, iOS, Web. Services `ffe0` / `6e400001-...`. |
| **Wi-Fi** | ESP8266 / ESP32 | WebSocket server on `host:port` (default `192.168.4.1:81`). Join the robot's Wi-Fi first. |
| **Serial port** | HC-05 paired to a computer | Windows/Linux/macOS COM port. |

On computers without Bluetooth, pair the HC-05 in system settings, then choose **Connect COM port**.  
Wi-Fi robots must run a WebSocket server on port 81 (or the port you type in).

---

## ✨ Features

- **One hub, three robots** — RC car, robo dog, voice assistant, switchable from the bottom nav.
- **Four connection types** — Bluetooth Classic, Bluetooth LE, Wi-Fi, Serial port. Last robot reconnects automatically.
- **RC car** — 8-direction joystick, tilt steering (phones), 3 speed levels, lights, horn, blinkers, keyboard control (WASD / arrows / H / Space).
- **Robo dog** — Walk, sit, wave, dance, moonwalk, spin, bounce, postures, and your own custom moves (some need robot firmware).
- **Voice control** — Speech-to-text with suggested chips; smart-home on/off for light, fan, plug.
- **Serial monitor** — Timestamped TX/RX log, raw send, docked on wide screens or bottom strip on phones.
- **Custom commands** — Change what every button sends in settings; reset to defaults anytime.
- **Safety** — Robot stops when you leave a screen, background the app, or lose the link. Left-handed layout supported.
- **Responsive** — Phone, tablet, desktop, sideways phone (gamepad layout), and web.

---

## 🚀 Getting started

### 1. Install Flutter

```bash
# Follow the official install guide
https://docs.flutter.dev/get-started/install
```

Flutter `3.47.6` is used in CI (`.github/flutter.sh`).

### 2. Get the app

```bash
git clone <this-repo>
cd ZANTech_robot_controller/app
flutter pub get
```

### 3. Run it

```bash
# Pick a device first: flutter devices
flutter run
```

### 4. Build a release

```bash
flutter build apk      # Android
flutter build windows  # Windows
flutter build web      # Web (serve the folder in Chrome/Edge)
```

Pre-built releases are listed in `.github/release-notes.md`.

---

## 🤖 Connecting your robot

1. Tap **Connect** in the header.
2. Choose your link type:
   - **Bluetooth** — scan for your HC-05 / HM-10 / ESP32.
   - **Wi-Fi** — join the robot's Wi-Fi, type its IP and port, tap Connect.
   - **Serial port** — pick the paired HC-05 COM port.
3. The header shows **Connected** and the link kind. Open the Serial Monitor to watch traffic.

> Tip: phones ask for Bluetooth permission the first time. On a computer, pair the HC-05 in system Bluetooth settings before using COM port.

---

## ⌨️ Controls cheat sheet

| Action | Key / gesture |
|--------|---------------|
| Forward / Back / Left / Right | Joystick, tilt, or `WASD` / arrow keys |
| Stop | `Space` or STOP button |
| Speed Low / Med / Turbo | Speed segment |
| Headlights / Back / Blink | Toggle buttons |
| Horn | Hold Horn button or `H` |
| Switch hand | Hand button (left-handed layout) |
| Back to Hub | Back button |

---

## 🎯 Use cases

| Use case | What you do |
|----------|-------------|
| Drive an RC car | Connect over Bluetooth/Wi-Fi/Serial, steer with joystick or tilt, set speed, flash lights/horn, stop safely. |
| Walk & dance a robo dog | Use the 4-way joystick to walk, pick postures (Stand/Crouch/Play Bow), run tricks (Wave/Sit/Dance/Moon/Spin/Bounce) or record custom moves. |
| Voice-control your robot | Tap the mic and say "Forward", "Do a dance", "Headlights on", "Stop", or tap a command chip. |
| Control smart-home devices | Turn Light, Fan, or Plug on/off by voice or tap; "All off" shuts everything down. |
| Monitor robot traffic | Open the Serial Monitor to see live TX/RX lines and send raw data manually while driving. |
| Customize commands | Change what every button sends in settings; reset to defaults anytime. |

---

## 🤝 Contributing

Anyone can use, modify, and contribute to this app.

1. **Fork** the repo and create a branch: `git checkout -b your-feature`
2. **Make changes** — add a screen, fix a command, improve the UI, or add a connection type.
3. **Test** on your device: `flutter run`
4. **Commit** with a clear message and open a pull request.

Bug reports, feature ideas, and improvements are welcome.

---

## 🧰 Project layout

```
ZANTech_robot_controller/
├── README.md              # this file (project overview)
├── app/                   # Flutter application
│   ├── README.md          # app-specific README
│   ├── lib/
│   │   ├── main.dart      # app shell, header, serial monitor, navigation
│   │   ├── model.dart     # AppModel: connections, commands, voice, safety
│   │   ├── link/          # connection links (Wi-Fi, Bluetooth, Serial)
│   │   └── ui/            # screens, widgets, sheets, robot painters
│   ├── assets/            # icons, mascot, art SVGs, Roboto fonts
│   ├── android/, ios/, windows/, linux/, macos/, web/
│   └── pubspec.yaml       # dependencies
├── preview/               # web preview (index.html + images)
├── release/               # pre-built APKs
└── .github/               # CI, release notes, scripts
```

---

## 📄 License & notes

**MIT License**

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

These builds pass automated tests and a start-up check. They have **not** been tried with a real robot yet.  
Computer apps are not code-signed (Windows: *More info → Run anyway*; Mac: *Open Anyway*).  
Android APKs are signed with a temporary test key — remove the old app before installing a newer version.

Made with ❤️ by **ZAN Tech**.
