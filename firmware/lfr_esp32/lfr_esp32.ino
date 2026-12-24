// ZanGo line follower for ESP32 over Bluetooth LE ("Connect Bluetooth" in the app).
// Needs the ESP32 board package 3.x, no extra libraries. Wiring defaults match the ZAN TriBot.
// (For Wi-Fi, the ZAN TriBot sketch already works with "Connect ZAN TriBot".)
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <Preferences.h>

// ===== WIRING =====
const int ENA = 25, IN1 = 26, IN2 = 27, IN3 = 14, IN4 = 12, ENB = 13;
const int IR[5] = {34, 35, 32, 33, 18};        // left -> right
const int BLACK = LOW;

#define LFR_KP_DEFAULT 1.00
#define LFR_KI_DEFAULT 0.00
#define LFR_KD_DEFAULT 1.00
#define LFR_SPEED_DEFAULT 160
#define LFR_SPIN_DEFAULT 180

// Nordic UART service, which the app looks for
#define UART_SERVICE "6e400001-b5a3-f393-e0a9-e50e24dcca9e"
#define UART_RX      "6e400002-b5a3-f393-e0a9-e50e24dcca9e"
#define UART_TX      "6e400003-b5a3-f393-e0a9-e50e24dcca9e"

float kp, ki, kd, integral = 0;
int speedValue, spinValue;
bool running = false;
int s[5], lastError = 0, lastSide = 0;
unsigned long lastReport = 0;
Preferences prefs;
BLECharacteristic *tx;
QueueHandle_t commands;                        // BLE callback -> loop()

void say(String text) {                        // short packets, as BLE expects
  text += "\n";
  for (unsigned i = 0; i < text.length(); i += 20) {
    tx->setValue(text.substring(i, i + 20).c_str());
    tx->notify();
    delay(8);
  }
}

void load() {
  prefs.begin("lfr", true);
  kp = prefs.getFloat("kp", LFR_KP_DEFAULT);
  ki = prefs.getFloat("ki", LFR_KI_DEFAULT);
  kd = prefs.getFloat("kd", LFR_KD_DEFAULT);
  speedValue = prefs.getInt("speed", LFR_SPEED_DEFAULT);
  spinValue = prefs.getInt("spin", LFR_SPIN_DEFAULT);
  prefs.end();
}

void save() {
  prefs.begin("lfr", false);
  prefs.putFloat("kp", kp);
  prefs.putFloat("ki", ki);
  prefs.putFloat("kd", kd);
  prefs.putInt("speed", speedValue);
  prefs.putInt("spin", spinValue);
  prefs.end();
}

void reportValues() {
  say("PID:kp=" + String(kp) + ",ki=" + String(ki) + ",kd=" + String(kd) +
      ",speed=" + String(speedValue) + ",spin=" + String(spinValue));
}

void wheel(int left, int right) {
  left = constrain(left, -255, 255);
  right = constrain(right, -255, 255);
  digitalWrite(IN1, left >= 0);  digitalWrite(IN2, left <= 0);  ledcWrite(ENA, abs(left));
  digitalWrite(IN3, right >= 0); digitalWrite(IN4, right <= 0); ledcWrite(ENB, abs(right));
}

void command(String c) {
  int at = c.indexOf('=');
  if (at > 0) {
    String key = c.substring(0, at);
    float v = c.substring(at + 1).toFloat();
    if (key == "KP") kp = constrain(v, 0.0f, 3.0f);
    else if (key == "KI") { ki = constrain(v, 0.0f, 1.0f); integral = 0; }
    else if (key == "KD") kd = constrain(v, 0.0f, 3.0f);
    else if (key == "SPD") speedValue = constrain((int)v, 60, 255);
    else if (key == "SPIN") spinValue = constrain((int)v, 80, 255);
  }
  else if (c == "GO") { running = true; integral = 0; lastError = 0; }
  else if (c == "STOP") { running = false; wheel(0, 0); }
  else if (c == "SAVE") { save(); say("SAVED"); }
  else if (c == "RESET") { prefs.begin("lfr", false); prefs.clear(); prefs.end(); load(); reportValues(); }
  else if (c == "GET") reportValues();
  else if (c == "CAL") say("Digital sensors: turn the knob on each sensor.");
}

class Receive : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *ch) override {
    static char line[24];
    static unsigned length = 0;
    String data = ch->getValue();
    for (unsigned i = 0; i < data.length(); i++) {
      char c = data[i];
      if (c == '\n' || c == '\r') {
        if (length) { line[length] = 0; xQueueSend(commands, line, 0); length = 0; }
      } else if (length < sizeof(line) - 1) {
        line[length++] = c;
      }
    }
  }
};

class Advertise : public BLEServerCallbacks {
  void onDisconnect(BLEServer *server) override { server->startAdvertising(); }
};

void follow() {
  int sum = s[0] + s[1] + s[2] + s[3] + s[4];
  if (s[0]) lastSide = 1; else if (s[4]) lastSide = 2;
  if (sum == 0) {
    if (lastSide == 1) wheel(-spinValue, spinValue);
    else if (lastSide == 2) wheel(spinValue, -spinValue);
    return;
  }
  int error = (s[0] * 10 + s[1] * 20 + s[2] * 30 + s[3] * 40 + s[4] * 50) / sum - 30;
  integral = constrain(integral + error * 0.01f, -100.0f, 100.0f);
  if (error == 0) integral = 0;
  int correction = kp * error + ki * integral + kd * (error - lastError);
  lastError = error;
  wheel(speedValue + correction, speedValue - correction);
  delay(5);
}

void setup() {
  const int outputs[] = {IN1, IN2, IN3, IN4};
  for (int pin : outputs) pinMode(pin, OUTPUT);
  for (int pin : IR) pinMode(pin, INPUT);
  ledcAttach(ENA, 1000, 8);
  ledcAttach(ENB, 1000, 8);
  wheel(0, 0);
  load();
  commands = xQueueCreate(8, 24);

  BLEDevice::init("ZanGo-LFR");
  BLEServer *server = BLEDevice::createServer();
  server->setCallbacks(new Advertise());
  BLEService *service = server->createService(UART_SERVICE);
  tx = service->createCharacteristic(UART_TX, BLECharacteristic::PROPERTY_NOTIFY);
  tx->addDescriptor(new BLE2902());
  BLECharacteristic *rx = service->createCharacteristic(
      UART_RX, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  rx->setCallbacks(new Receive());
  service->start();
  server->getAdvertising()->addServiceUUID(UART_SERVICE);
  server->getAdvertising()->start();
}

void loop() {
  char line[24];
  while (xQueueReceive(commands, line, 0)) command(String(line));
  for (int i = 0; i < 5; i++) s[i] = digitalRead(IR[i]) == BLACK ? 1 : 0;
  if (millis() - lastReport > 250) {
    lastReport = millis();
    String bits = "IR:";
    for (int i = 0; i < 5; i++) bits += s[i];
    say(bits);
  }
  if (running) follow();
}
