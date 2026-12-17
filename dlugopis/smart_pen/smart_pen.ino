// Smart długopis: przycisk -> zdjęcie -> Bluetooth LE do aplikacji na iPhonie -> sen.
// Płytka: Seeed XIAO ESP32S3 Sense, rdzeń Arduino ESP32 3.x.
// Arduino IDE: Narzędzia -> Płytka "XIAO_ESP32S3", PSRAM "OPI PSRAM".
// Protokół zgodny z aplikacją (README repozytorium): usługa Nordic UART, ramka = 4 bajty długości LE + treść.

#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <algorithm>
#include "driver/rtc_io.h"
#include "esp_camera.h"
#include "frame.h"

#define BUTTON_PIN GPIO_NUM_2  // D1: przycisk zwiera do GND
#define LED_PIN 21             // wbudowana dioda, świeci przy LOW

static const char* SVC_UUID = "6E400001-B5A3-F393-E0A9-E50E24DCCA9E";
static const char* RX_UUID = "6E400002-B5A3-F393-E0A9-E50E24DCCA9E";  // aplikacja -> długopis
static const char* TX_UUID = "6E400003-B5A3-F393-E0A9-E50E24DCCA9E";  // długopis -> aplikacja

static const uint32_t CONNECT_TIMEOUT_MS = 20000;  // tyle czekamy, aż telefon się połączy
static const uint32_t REPLY_TIMEOUT_MS = 60000;    // tyle czekamy na odpowiedź AI

static BLEServer* server;
static BLECharacteristic* tx;
static BLE2902* txCccd;
static volatile bool connected = false, replied = false;
static FrameReader reader;

struct ServerCb : BLEServerCallbacks {
  void onConnect(BLEServer*) override { connected = true; }
  void onDisconnect(BLEServer*) override { connected = false; }
};

struct RxCb : BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    String v = c->getValue();
    if (reader.feed((const uint8_t*)v.c_str(), v.length())) replied = true;
  }
};

static void led(bool on) { digitalWrite(LED_PIN, on ? LOW : HIGH); }

static void blink(int times, int ms) {
  for (int i = 0; i < times; i++) {
    led(true);
    delay(ms);
    led(false);
    delay(ms);
  }
}

static bool waitFor(bool (*cond)(), uint32_t timeoutMs) {
  uint32_t start = millis();
  while (!cond()) {
    if (millis() - start > timeoutMs) return false;
    delay(20);
  }
  return true;
}

static bool initCamera() {
  camera_config_t c = {};
  c.ledc_channel = LEDC_CHANNEL_0;
  c.ledc_timer = LEDC_TIMER_0;
  // Piny z camera_pins.h (CAMERA_MODEL_XIAO_ESP32S3).
  c.pin_d0 = 15; c.pin_d1 = 17; c.pin_d2 = 18; c.pin_d3 = 16;
  c.pin_d4 = 14; c.pin_d5 = 12; c.pin_d6 = 11; c.pin_d7 = 48;
  c.pin_xclk = 10; c.pin_pclk = 13; c.pin_vsync = 38; c.pin_href = 47;
  c.pin_sccb_sda = 40; c.pin_sccb_scl = 39;
  c.pin_pwdn = -1; c.pin_reset = -1;
  c.xclk_freq_hz = 20000000;
  c.pixel_format = PIXFORMAT_JPEG;
  c.frame_size = FRAMESIZE_SXGA;  // 1280 x 960: czytelny tekst i wzory
  c.jpeg_quality = 12;            // 0-63, mniej = lepiej i większy plik
  c.fb_count = 1;
  c.fb_location = CAMERA_FB_IN_PSRAM;
  c.grab_mode = CAMERA_GRAB_LATEST;
  return esp_camera_init(&c) == ESP_OK;
}

static camera_fb_t* takePhoto() {
  // Pierwsze klatki po starcie są za ciemne: automatyczna ekspozycja dopiero się ustawia.
  for (int i = 0; i < 3; i++) {
    camera_fb_t* f = esp_camera_fb_get();
    if (f) esp_camera_fb_return(f);
  }
  return esp_camera_fb_get();
}

static void startBle() {
  BLEDevice::init("SmartPen");
  BLEDevice::setMTU(517);
  server = BLEDevice::createServer();
  server->setCallbacks(new ServerCb());
  BLEService* svc = server->createService(SVC_UUID);
  tx = svc->createCharacteristic(TX_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  txCccd = new BLE2902();
  tx->addDescriptor(txCccd);
  BLECharacteristic* rx = svc->createCharacteristic(
      RX_UUID, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  rx->setCallbacks(new RxCb());
  svc->start();
  BLEAdvertising* adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SVC_UUID);  // aplikacja szuka właśnie tej usługi
  adv->setScanResponse(true);
  BLEDevice::startAdvertising();
}

static bool sendFrame(const uint8_t* data, size_t n) {
  uint16_t mtu = server->getPeerMTU(server->getConnId());
  size_t chunk = std::min<size_t>(mtu > 23 ? mtu - 3 : 20, 509);
  uint8_t hdr[4];
  putLength(hdr, n);
  tx->setValue(hdr, 4);
  tx->notify();
  for (size_t i = 0; i < n; i += chunk) {
    if (!connected) return false;
    tx->setValue(data + i, std::min(chunk, n - i));
    tx->notify();
    // shortcut: stała przerwa zamiast kontroli przepływu; jeśli aplikacja gubi kawałki, wydłużyć albo czekać na onStatus.
    delay(8);
  }
  return true;
}

// Jedno pytanie: zdjęcie, wysyłka, czekanie na odpowiedź. Zwraca true, gdy odpowiedź dotarła.
static bool askOnce() {
  if (!initCamera()) return false;
  camera_fb_t* fb = takePhoto();
  if (!fb) return false;
  startBle();
  bool ok = waitFor([] { return connected && txCccd->getNotifications(); }, CONNECT_TIMEOUT_MS) &&
            sendFrame(fb->buf, fb->len) &&
            waitFor([] { return (bool)replied; }, REPLY_TIMEOUT_MS);
  esp_camera_fb_return(fb);
  return ok;
}

static void sleepUntilButton() {
  led(false);
  while (digitalRead(BUTTON_PIN) == LOW) delay(10);  // przy wciśniętym przycisku obudziłby się od razu
  delay(50);
  rtc_gpio_pullup_en(BUTTON_PIN);
  rtc_gpio_pulldown_dis(BUTTON_PIN);
  esp_sleep_enable_ext0_wakeup(BUTTON_PIN, 0);
  gpio_hold_en((gpio_num_t)LED_PIN);  // dioda zgaszona także we śnie
  esp_deep_sleep_start();
}

void setup() {
  gpio_hold_dis((gpio_num_t)LED_PIN);
  pinMode(LED_PIN, OUTPUT);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  if (esp_sleep_get_wakeup_cause() == ESP_SLEEP_WAKEUP_EXT0) {
    led(true);  // świeci w trakcie pracy
    if (askOnce()) blink(2, 300);  // dwa wolne mrugnięcia: odpowiedź jest na telefonie
    else blink(5, 100);            // pięć szybkich: błąd (kamera, brak telefonu albo brak odpowiedzi)
  } else {
    blink(1, 500);  // pierwsze włączenie: jedno mrugnięcie i sen
  }
  sleepUntilButton();
}

void loop() {}  // nieużywane: każde pytanie kończy się głębokim snem
