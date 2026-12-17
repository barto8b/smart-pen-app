# Firmware długopisu (XIAO ESP32S3 Sense)

Przycisk budzi płytkę, kamera robi zdjęcie (1280 × 960, JPEG), płytka wysyła je przez Bluetooth LE
do aplikacji na iPhonie (usługa Nordic UART, ta sama ramka co w aplikacji), czeka na odpowiedź i zasypia.

## Podłączenie

- Przycisk: między pinem **D1** a **GND** (bez rezystora, podciąganie jest w płytce).
- Dioda: wbudowana. Świeci w trakcie pracy, 2 wolne mrugnięcia = odpowiedź jest w telefonie,
  5 szybkich = błąd (kamera, telefon się nie połączył w 20 s albo brak odpowiedzi w 60 s).

## Wgrywanie (Arduino IDE na Windows)

1. Plik → Preferencje → dodatkowe adresy płytek: `https://espressif.github.io/arduino-esp32/package_esp32_index.json`
2. Menedżer płytek → zainstaluj **esp32** (wersja 3.3.x).
3. Otwórz `dlugopis/smart_pen/smart_pen.ino`, wybierz płytkę **XIAO_ESP32S3** i **PSRAM: OPI PSRAM**.
4. Podłącz płytkę kablem USB-C i kliknij Wgraj. Jeśli port nie działa: przytrzymaj BOOT, wciśnij RESET, puść BOOT.

## Test

Otwórz aplikację na iPhonie, wciśnij przycisk i skieruj kamerę na kartkę z ok. 15–25 cm.
Self-check parsera ramek na komputerze: `g++ -I smart_pen test_frame.cpp -o t && ./t`.
