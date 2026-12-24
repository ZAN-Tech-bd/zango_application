# zango

**ZanGo** — ZAN Tech robot controller. A Flutter app that drives an RC car, walks a robo dog, and voice-controls smart-home devices over Bluetooth, Wi-Fi, or Serial.

## Screens

| Screen | Purpose |
|--------|---------|
| Hub | App launcher: RC Car, Robo Dog, Voice Assistant |
| RC Car | Joystick/tilt drive, 3 speeds, lights, horn, blinkers, STOP |
| Robo Dog | Walk, postures, tricks, custom moves |
| Voice Assistant | Speech commands, smart-home Light/Fan/Plug |
| Serial Monitor | Live TX/RX log + manual send |

## Connection types

| Type | Hardware | Platform |
|------|----------|----------|
| Bluetooth Classic | HC-05, HC-06 | Android |
| Bluetooth LE | HM-10, ESP32 | Android, iOS, Web |
| Wi-Fi | ESP8266, ESP32 (WebSocket :81) | All |
| Serial port | Paired HC-05 COM port | Desktop |

## Getting started

```bash
cd app
flutter pub get
flutter run
```

See the root `README.md` for the full guide: features, controls, connections, and project layout.

## Resources

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter documentation](https://docs.flutter.dev/)
