// ZanGo line follower for Arduino Uno / Nano + HC-05 / HC-06 + L298N + 5 IR sensors.
// Tune it from the ZanGo app (LFR screen). "Save in robot" keeps the values in EEPROM.
#include <SoftwareSerial.h>
#include <EEPROM.h>

// ===== WIRING: change these to match your robot =====
SoftwareSerial bt(2, 3);                       // RX, TX (HC-05 TXD -> 2, RXD -> 3 through a divider)
const byte ENA = 5, IN1 = 7, IN2 = 8;          // left motor
const byte ENB = 6, IN3 = 9, IN4 = 10;         // right motor
const byte IR[5] = {A0, A1, A2, A3, A4};       // left -> right
const byte BLACK = LOW;                        // what a sensor reads on the line

// ===== STARTING VALUES ("Copy as Arduino code" in the app gives these lines) =====
#define LFR_KP_DEFAULT 1.00
#define LFR_KI_DEFAULT 0.00
#define LFR_KD_DEFAULT 1.00
#define LFR_SPEED_DEFAULT 160
#define LFR_SPIN_DEFAULT 180

struct Settings { byte magic; float kp, ki, kd; int speed, spin; };
const byte MAGIC = 0x5A;
Settings cfg;

bool running = false;                          // waits for "Start" from the app
int s[5], lastError = 0, lastSide = 0;
float integral = 0;
unsigned long lastReport = 0;
char line[24];
byte lineLength = 0;

void defaults() {
  cfg = {MAGIC, LFR_KP_DEFAULT, LFR_KI_DEFAULT, LFR_KD_DEFAULT, LFR_SPEED_DEFAULT, LFR_SPIN_DEFAULT};
}

void motor(byte en, byte a, byte b, int v) {
  v = constrain(v, -255, 255);
  digitalWrite(a, v >= 0 ? HIGH : LOW);
  digitalWrite(b, v <= 0 ? HIGH : LOW);
  analogWrite(en, abs(v));
}

void wheel(int left, int right) {
  motor(ENA, IN1, IN2, left);
  motor(ENB, IN3, IN4, right);
}

void readSensors() {
  for (byte i = 0; i < 5; i++) s[i] = digitalRead(IR[i]) == BLACK ? 1 : 0;
}

void reportValues() {
  bt.print(F("PID:kp="));  bt.print(cfg.kp);
  bt.print(F(",ki="));     bt.print(cfg.ki);
  bt.print(F(",kd="));     bt.print(cfg.kd);
  bt.print(F(",speed="));  bt.print(cfg.speed);
  bt.print(F(",spin="));   bt.println(cfg.spin);
}

void command(char *c) {
  char *value = strchr(c, '=');
  if (value) {
    *value++ = 0;
    float v = atof(value);
    if (!strcmp(c, "KP")) cfg.kp = constrain(v, 0, 3);
    else if (!strcmp(c, "KI")) { cfg.ki = constrain(v, 0, 1); integral = 0; }
    else if (!strcmp(c, "KD")) cfg.kd = constrain(v, 0, 3);
    else if (!strcmp(c, "SPD")) cfg.speed = constrain((int)v, 60, 255);
    else if (!strcmp(c, "SPIN")) cfg.spin = constrain((int)v, 80, 255);
  }
  else if (!strcmp(c, "GO")) { running = true; integral = 0; lastError = 0; }
  else if (!strcmp(c, "STOP")) { running = false; wheel(0, 0); }
  else if (!strcmp(c, "SAVE")) { EEPROM.put(0, cfg); bt.println(F("SAVED")); }
  else if (!strcmp(c, "RESET")) { defaults(); EEPROM.put(0, cfg); reportValues(); }
  else if (!strcmp(c, "GET")) reportValues();
  else if (!strcmp(c, "CAL")) bt.println(F("Digital sensors: turn the knob on each sensor until its bar follows the line."));
}

void readCommands() {
  while (bt.available()) {
    char c = bt.read();
    if (c == '\n' || c == '\r') {
      if (lineLength) { line[lineLength] = 0; command(line); lineLength = 0; }
    } else if (lineLength < sizeof(line) - 1) {
      line[lineLength++] = c;
    }
  }
}

void follow() {
  int sum = s[0] + s[1] + s[2] + s[3] + s[4];
  if (s[0]) lastSide = 1; else if (s[4]) lastSide = 2;

  if (sum == 0) {                              // line lost: spin towards where it was
    if (lastSide == 1) wheel(-cfg.spin, cfg.spin);
    else if (lastSide == 2) wheel(cfg.spin, -cfg.spin);
    return;
  }
  int error = (s[0] * 10 + s[1] * 20 + s[2] * 30 + s[3] * 40 + s[4] * 50) / sum - 30;
  integral = constrain(integral + error * 0.01, -100, 100);
  if (error == 0) integral = 0;
  int correction = cfg.kp * error + cfg.ki * integral + cfg.kd * (error - lastError);
  lastError = error;
  wheel(cfg.speed + correction, cfg.speed - correction);
  delay(5);
}

void setup() {
  bt.begin(9600);
  const byte outputs[] = {ENA, IN1, IN2, ENB, IN3, IN4};
  for (byte pin : outputs) pinMode(pin, OUTPUT);
  for (byte pin : IR) pinMode(pin, INPUT);
  EEPROM.get(0, cfg);
  if (cfg.magic != MAGIC) defaults();
  wheel(0, 0);
}

void loop() {
  readCommands();
  readSensors();
  if (millis() - lastReport > 200) {           // sensor bits for the app
    lastReport = millis();
    bt.print(F("IR:"));
    for (byte i = 0; i < 5; i++) bt.print(s[i]);
    bt.println();
  }
  if (running) follow();
}
