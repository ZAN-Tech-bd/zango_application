ZanGo — ZAN Tech robot controller (RC car, robot dog, voice and smart home).

| Your device | File |
|---|---|
| Android phone (any) | `ZanGo-android-universal.apk` |
| Android, smaller download | `...-arm64.apk` (newer phones), `...-arm32.apk` (older phones) |
| iPhone / iPad | `ZanGo-iphone-unsigned.ipa` — see below, a normal tap will not install it |
| Windows PC, Intel / AMD | `ZanGo-windows-x64.zip` — unzip, run `zango.exe` |
| Windows PC, ARM | `ZanGo-windows-arm64.zip` |
| Mac, Apple silicon or Intel | `ZanGo-macos-universal.zip` |
| Linux, Intel / AMD | `ZanGo-linux-x64.tar.gz` — unpack, run `./zango` |
| Linux, ARM64 | `ZanGo-linux-arm64.tar.gz` |
| Any other computer | `ZanGo-web.zip` — serve the folder and open it in Chrome or Edge |

**iPhone / iPad**
Apple only installs apps that are signed. This file is not signed, so install it from a computer with a sideloading tool such as Sideloadly or AltStore, using your own Apple ID. With a free Apple ID the app stops opening after 7 days and has to be installed again. iPhone cannot use HC-05 / HC-06: the robot needs Wi-Fi or Bluetooth LE (HM-10, ESP32).

**Good to know**
- Android 7.0 or newer. The APKs are signed with a temporary test key: remove the old app before installing a newer version.
- The computer apps are not code-signed. Windows: *More info → Run anyway*. Mac: *System Settings → Privacy & Security → Open Anyway*.
- HC-05 / HC-06: Android connects directly; on a computer pair it first, then use *Connect COM port*.
- Wi-Fi robots need a WebSocket server on port 81.
- These builds pass automated tests and a start-up check. They have not yet been tried with a real robot.
