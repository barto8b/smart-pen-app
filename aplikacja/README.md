# Smart długopis – aplikacja na iPhone'a

Odbiera skany z długopisu przez Bluetooth (BLE), wysyła je do Claude Haiku z Twoim poleceniem
i odsyła odpowiedź: na ekran telefonu oraz z powrotem do długopisu.

## Instalacja z Windows (darmowe Apple ID)

1. Wejdź w zakładkę **Actions**, otwórz ostatni zielony build i pobierz `SmartPen-ipa`. Rozpakuj zip, w środku jest `SmartPen.ipa`.
2. Zainstaluj na Windows iTunes oraz Sideloadly, podłącz iPhone'a kablem.
3. Przeciągnij `SmartPen.ipa` do Sideloadly, wpisz swoje Apple ID i kliknij Start.
4. Na iPhonie: Ustawienia → Ogólne → VPN i zarządzanie urządzeniem → zaufaj swojemu Apple ID.
   Jeśli telefon o to poprosi, włącz też Tryb dewelopera (Ustawienia → Prywatność i ochrona).
5. Co 7 dni powtórz krok 3 (ograniczenie darmowego konta Apple).

## Klucz API

Klucz tworzysz w konsoli Claude (console.anthropic.com) po doładowaniu konta i wpisujesz w aplikacji.
Jest zapisywany w pęku kluczy iPhone'a; nie trafia do tego repozytorium.

## Protokół Bluetooth (dla programu długopisu w `../dlugopis`)

Długopis jest urządzeniem peryferyjnym BLE i rozgłasza usługę Nordic UART:

| Rola | UUID |
|---|---|
| Usługa | `6E400001-B5A3-F393-E0A9-E50E24DCCA9E` |
| Aplikacja → długopis (write) | `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` |
| Długopis → aplikacja (notify) | `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` |

W obie strony ta sama ramka: **4 bajty długości (little-endian) + treść**, pocięta na dowolne kawałki.
Długopis wysyła JPEG (maks. 2 MB), aplikacja odsyła tekst UTF-8.
