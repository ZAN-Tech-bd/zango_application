// ================= ZanGo tuning code: paste at the TOP of your sketch =================
// Then:
//   1. In setup():            zangoBegin();
//   2. First lines of loop():  zangoUpdate();
//                              if (!lineRunning) { /* stop your motors here */ return; }
//   3. Drive your motors with Kp, Ki, Kd, baseSpeed and spinSpeed
//      (delete your own lines that declare variables with these names).
//   Optional, to see the sensors in the app:  zangoSensors(values, 5);
//
// Arduino Uno/Nano + HC-05: HC-05 TXD -> pin 2, RXD -> pin 3 (through a divider).
// ESP32 (original ESP32 board): uses its own Bluetooth, name "ZanGo-LFR" (Android phones).
#include <EEPROM.h>
#if defined(ESP32)
  #include <BluetoothSerial.h>
  BluetoothSerial zangoBT;
  const int ZANGO_ADDRESS = 0;
#else
  #include <SoftwareSerial.h>
  SoftwareSerial zangoBT(2, 3);          // RX, TX: change if your robot uses these pins
  const int ZANGO_ADDRESS = E2END - 31;  // end of EEPROM, away from your own data
#endif

float Kp = 1.0, Ki = 0.0, Kd = 1.0;      // starting values until you save from the app
int baseSpeed = 160, spinSpeed = 180;
bool lineRunning = false;                // Start and Stop buttons in the app

struct ZangoSaved { byte magic; float kp, ki, kd; int speed, spin; };

void zangoReport() {
  zangoBT.print(F("PID:kp="));  zangoBT.print(Kp);
  zangoBT.print(F(",ki="));     zangoBT.print(Ki);
  zangoBT.print(F(",kd="));     zangoBT.print(Kd);
  zangoBT.print(F(",speed="));  zangoBT.print(baseSpeed);
  zangoBT.print(F(",spin="));   zangoBT.println(spinSpeed);
}

void zangoSave() {
  ZangoSaved s = {0x5B, Kp, Ki, Kd, baseSpeed, spinSpeed};
  EEPROM.put(ZANGO_ADDRESS, s);
#if defined(ESP32)
  EEPROM.commit();
#endif
}

void zangoBegin() {
#if defined(ESP32)
  EEPROM.begin(64);
  zangoBT.begin("ZanGo-LFR");
#else
  zangoBT.begin(9600);
#endif
  ZangoSaved s;
  EEPROM.get(ZANGO_ADDRESS, s);
  if (s.magic == 0x5B) {
    Kp = s.kp; Ki = s.ki; Kd = s.kd; baseSpeed = s.speed; spinSpeed = s.spin;
  }
}

void zangoCommand(char *c) {
  char *value = strchr(c, '=');
  if (value) {
    *value++ = 0;
    float v = atof(value);
    if (!strcmp(c, "KP")) Kp = constrain(v, 0, 3);
    else if (!strcmp(c, "KI")) Ki = constrain(v, 0, 1);
    else if (!strcmp(c, "KD")) Kd = constrain(v, 0, 3);
    else if (!strcmp(c, "SPD")) baseSpeed = constrain((int)v, 60, 255);
    else if (!strcmp(c, "SPIN")) spinSpeed = constrain((int)v, 80, 255);
  }
  else if (!strcmp(c, "GO")) lineRunning = true;
  else if (!strcmp(c, "STOP")) lineRunning = false;
  else if (!strcmp(c, "SAVE")) { zangoSave(); zangoBT.println(F("SAVED")); }
  else if (!strcmp(c, "RESET")) {
    Kp = 1.0; Ki = 0.0; Kd = 1.0; baseSpeed = 160; spinSpeed = 180;
    zangoSave();
    zangoReport();
  }
  else if (!strcmp(c, "GET")) zangoReport();
}

// Reads what the app sends. Call it often; it never waits.
void zangoUpdate() {
  static char line[24];
  static byte length = 0;
  while (zangoBT.available()) {
    char c = zangoBT.read();
    if (c == '\n' || c == '\r') {
      if (length) { line[length] = 0; zangoCommand(line); length = 0; }
    } else if (length < sizeof(line) - 1) {
      line[length++] = c;
    }
  }
}

// Sends sensor readings (0/1 or analog), left to right, five times a second.
void zangoSensors(const int *values, byte count) {
  static unsigned long last = 0;
  if (millis() - last < 200) return;
  last = millis();
  zangoBT.print(F("IR:"));
  for (byte i = 0; i < count; i++) {
    if (i) zangoBT.print(',');
    zangoBT.print(values[i]);
  }
  zangoBT.println();
}
// ================= end of ZanGo tuning code =================
