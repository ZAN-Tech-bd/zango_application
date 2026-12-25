ZanGo — ZAN Tech robot controller (RC car, robot dog, line follower, voice and smart home).

**New in 1.2.0**
- Phone held sideways is now a full-screen game controller on every screen.
- **My Panel**: build your own control panel with buttons, switches, sliders, joystick, gauges and charts for any Bluetooth or Wi-Fi device.
- Line follower: **Code for my robot**, a snippet to paste into your own Arduino or ESP32 sketch.
- RC car and dog: choose **joystick or arrow buttons**.
- New colour icons; the screen stays on while the app is open (Android).
- Installers for Windows, Mac and Linux.
- "Stick speed" was removed.

| Your device | File |
|---|---|
| Android phone (any) | `ZanGo-android-universal.apk` |
| Android, smaller download | `...-arm64.apk` (newer phones), `...-arm32.apk` (older phones) |
| Windows PC, Intel / AMD | `ZanGo-windows-x64-setup.exe` — double-click to install |
| Windows PC, ARM | `ZanGo-windows-arm64-setup.exe` |
| Mac, Apple silicon or Intel | `ZanGo-macos-universal.dmg` — drag ZanGo to Applications |
| Linux (Ubuntu, Debian, Raspberry Pi OS 64-bit) | `ZanGo-linux-x64.deb` or `-arm64.deb` |
| Without installing | the `.zip` / `.tar.gz` files |
| Any other computer | `ZanGo-web.zip` — serve the folder and open it in Chrome or Edge |

**Good to know**
- Android 7.0 or newer. The APKs are signed with a temporary test key: remove the old app before installing a newer version.
- The computer apps are not code-signed. Windows: *More info → Run anyway*. Mac: *System Settings → Privacy & Security → Open Anyway*.
- HC-05 / HC-06: Android connects directly; on a computer pair it first, then use *Connect COM port*.
- Wi-Fi robots need a WebSocket server on port 81 (the ZAN TriBot works as it is).
- These builds pass automated tests and a start-up check. They have not yet been tried with a real robot.
