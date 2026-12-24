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

## 🎯 Use cases

- **Drive an RC car** — joystick/tilt drive, 3 speeds, lights, horn, blinkers, STOP.
- **Walk & dance a robo dog** — walk, postures, tricks, custom moves.
- **Voice-control your robot** — speak commands or tap chips; control Light/Fan/Plug.
- **Monitor robot traffic** — Serial Monitor with live TX/RX log and manual send.

## 🤝 Contributing

Anyone can use, modify, and contribute to this app.

1. **Fork** the repo and create a branch: `git checkout -b your-feature`
2. **Make changes** — add a screen, fix a command, improve the UI, or add a connection type.
3. **Test**: `flutter run`
4. **Commit** with a clear message and open a pull request.

Bug reports, feature ideas, and improvements are welcome.

## 📄 License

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

## Resources

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter documentation](https://docs.flutter.dev/)
