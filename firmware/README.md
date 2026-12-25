# Line follower robot code

| Your robot | Code | In the app |
|---|---|---|
| Arduino Uno / Nano + HC-05 / HC-06 | `lfr_arduino` | Connect Bluetooth (Android) or Connect COM port |
| ESP32 over Bluetooth LE | `lfr_esp32` | Connect Bluetooth → ZanGo-LFR |
| ZAN TriBot (ESP32, Wi-Fi) | the TriBot kit's own `ZAN_TriBot` sketch, unchanged | Connect ZAN TriBot |

Set the pins at the top of the sketch before uploading. Both sketches compile; neither has been run on a robot yet.

## Already have your own line follower code?
Keep it and paste [`app/assets/zango_lfr_code.ino`](../app/assets/zango_lfr_code.ino) at the top (the app shows the same code under **LFR → Code for my robot**). Add `zangoBegin()` to `setup()`, `zangoUpdate()` to `loop()`, and drive with `Kp`, `Ki`, `Kd`, `baseSpeed` and `spinSpeed`.

## Tuning
1. Lift the wheels, connect, and check that the sensor bars move when a sensor passes over the line.
2. Set Ki to 0, then raise Kp until the robot follows but starts to wiggle.
3. Raise Kd until the wiggle calms down. Raise Speed last.
4. Tap **Save in robot**. The values stay after power off.

**Copy as Arduino code** puts the values on the clipboard as `#define` lines, to paste into the sketch.
The app cannot change the source file or re-upload it over Bluetooth or Wi-Fi.

The TriBot has no Ki, and its sensors are read over its web server. The web and browser build cannot talk to it.

## Protocol (one command per line, 9600 baud)
App to robot: `GO` `STOP` `KP=1.20` `KI=0.00` `KD=1.00` `SPD=160` `SPIN=180` `SAVE` `RESET` `GET` `CAL`

Robot to app: `IR:01100` (left to right; numbers separated by commas also work) and `PID:kp=1.0,ki=0,kd=1.0,speed=160,spin=180`
