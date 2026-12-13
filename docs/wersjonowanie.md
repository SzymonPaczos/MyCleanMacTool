# Wersja aplikacji i numer kompilacji

W [Resources/Info.plist](../Resources/Info.plist) zapisujemy dwa numery. **Wersja** (`CFBundleShortVersionString`) opisuje zakres wydania. **Build** (`CFBundleVersion`) identyfikuje konkretną kompilację przekazaną do testów lub użytkowania.

| Wersja po 0.9.0 | Kiedy ją wybrać |
|---|---|
| 0.9.1 | Poprawiamy błędy lub wprowadzamy drobne zmiany wyglądu w istniejących funkcjach. |
| 0.10.0 | Udostępniamy nowe funkcje. |
| 1.0.0 | Aplikacja jest stabilna i gotowa do codziennego użytku przez innych użytkowników. |

Każdy człon wersji jest osobną liczbą całkowitą. Po 0.9.0 mogą pojawić się 0.10.0, 0.11.0 i kolejne wydania testowe. O przejściu na 1.0.0 decyduje gotowość produktu. [Propozycja kryteriów](droga-do-1.0.md) opisuje zakres do sprawdzenia.

Wersja 0.9.0 ma **Build 12**. Wersja 0.10.0 ma **Build 13**. Wersja 0.11.0 ma **Build 14**. Wersja 0.12.0 ma **Build 15**. Wersja 0.13.0 ma **Build 16**. Wersja 0.14.0 ma **Build 17**. Wersja 0.15.0 ma **Build 18**. Kolejna udostępniona kompilacja otrzyma Build 19. Licznik rośnie także przy zmianie wersji. Jedna wersja może mieć kilka kompilacji, jak 0.6.0 z numerami 8 i 9.

Numer zwiększamy w pliku źródłowym przed przygotowaniem kolejnego pakietu do dystrybucji. Zmiany w kodzie, lokalne próby kompilacji i `swift test` nie wymagają zmiany numeru.

## Sprawdzenie numerów

[Skrypt budowania](../scripts/build.sh) kopiuje oba numery do pakietu. Po `./scripts/build.sh` uruchom w katalogu repozytorium poniższe polecenia. Wersja i numer kompilacji powinny być takie same w obu plikach.

```sh
for plist in Resources/Info.plist .build/MyCleanMacTool.app/Contents/Info.plist; do
  echo "$plist"
  plutil -extract CFBundleShortVersionString raw "$plist"
  plutil -extract CFBundleVersion raw "$plist"
done
```
