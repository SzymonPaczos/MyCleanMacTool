# MyCleanMacTool

**Co zajęło miejsce na Macu od wczoraj?** MyCleanMacTool pokazuje historię zajętości dysku, zmiany rozmiarów wybranych folderów i niewyjaśnioną część bilansu.

**0.1.0 · pierwsza wersja testowa na macOS.** Natywna aplikacja SwiftUI. Skaner odczytuje metadane. Nie przenosi i nie usuwa plików. Podgląd archiwum działa lokalnie. Poczta, chmury i sterowanie przez asystenta są w planach.

[Postęp prac](https://github.com/SzymonPaczos/MyCleanMacTool/issues) · [Plan wersji 0.1.0](https://github.com/SzymonPaczos/MyCleanMacTool/milestone/1) · [Zgłoś pomysł lub problem](https://github.com/SzymonPaczos/MyCleanMacTool/issues/new/choose)

## Jak uruchomić

Potrzebujesz macOS 14 lub nowszego, narzędzi Xcode ze Swift 5.10 lub nowszym oraz sklonowanego repozytorium. W katalogu projektu uruchom

```sh
./scripts/build.sh
open .build/MyCleanMacTool.app
```

Skrypt buduje pakiet dla bieżącego Maca i podpisuje go lokalnie. Możesz skopiować gotową aplikację do `~/Applications`. Pakiet nie ma notaryzacji Apple. Wariant `./scripts/build.sh debug` tworzy osobny `MyCleanPreview.app` z historią w katalogu tymczasowym.

1. Wybierz **Ten Mac → Dalej**. Zaznacz interesujące Cię foldery, zostaw włączony zapis historii i kliknij **Otwórz aplikację**.
2. W **Przeglądzie dysku** poczekaj na pierwszy skan. Po czynności, której wpływ chcesz zmierzyć, kliknij **Zmierz ponownie**. W **Diagnostyce zmian** rozwiń przedział między skanami.
3. Próbki dysku są zbierane co minutę, foldery domyślnie co 15 minut. Harmonogram zmienisz w **Ustawieniach skanu**. Zamknięcie okna pozostawia aplikację na pasku menu. Zakończenie aplikacji przerywa pomiary.
4. W **Zewnętrznym archiwum** wybierz folder. Sprawdź propozycje podziału według rozszerzeń. Opcjonalny eksport JSON zawiera ścieżki plików. Zapisz go poza źródłem, na dysku domowym. Pojedynczy plan mieści do 100 000 pozycji.

## Co oznaczają pomiary

**Dlaczego dysk ciągle pokazuje 79%?** Główny procent wynika z bieżącego wolnego miejsca. Drugi uwzględnia pojemność, którą macOS może udostępnić na ważne zapisy. Wykres pokazuje zmiany pierwszej miary. Tabela zawiera też rozmiar pamięci wymiany. Zdarzenia między próbkami mogą umknąć. Aplikacja nie identyfikuje procesu odpowiedzialnego za zapis.

**Skąd różnica w bilansie?** Skaner sumuje przydzielone bloki zwykłych plików. Współdzielone bloki APFS, migawki i zmiany poza obserwowanymi folderami mogą wpływać na wynik. Bilans wymaga dwóch pełnych skanów tych samych folderów. Przy niepełnym odczycie rozwiń listę pominiętych pozycji w diagnostyce.

**Co zostaje na Macu?** Preferencje zawierają wybrane foldery. Lokalna baza `~/Library/Application Support/MyCleanMacTool/measurements.sqlite` zawiera pomiary dysku z ostatnich 90 dni oraz skany folderów z 8 dni, w tym ścieżki do 100 największych pozycji na folder. Widok wczytuje do 200 ostatnich skanów. Historię wyczyścisz w ustawieniach.

## Kolejność prac

| Etap | Zakres | Zadania |
|---|---|---|
| 0.1.0 · macOS | Pierwsze uruchomienie, historia pomiarów, wyjaśnianie zmian i plan archiwum | [Konfiguracja](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) · [Wykres](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) · [Diagnoza](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) · [Archiwum](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) |
| Następny etap | Uporządkowana kopia plików, kontrola integralności i wznowienie | [Wykonanie planu](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) |
| Do zbadania | Lokalna analiza treści i opcjonalne sterowanie aplikacją przez asystenta | [Treść plików](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) · [Asystent](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) |

## Testy i prototyp notatek

```sh
swift test
```

Testy aplikacji sprawdzają m.in. odczyt wolumenu, bilans, trwałość historii, dowiązania i reguły [planu archiwum](docs/archiwum.md). W pakiecie znajduje się krój Inter na [licencji OFL](Resources/OFL.txt).

Niezależny [prototyp wymiany notatek](docs/agenci.md) pozwala lokalnym narzędziom przekazać informację, że konkretny zasób jest potrzebny do trwającego zadania. To opcjonalny eksperyment. Nie skanuje dysku i nie usuwa plików.

Do uruchomienia testów prototypu notatek wystarczy Python 3.9 lub nowszy.

```sh
python3 -B tests/test_notes.py
```

## Dokumentacja

- [Jak będzie wyglądała praca z aplikacją](docs/produkt.md)
- [Jak rozliczyć zajęte miejsce i uniknąć podwójnego liczenia](docs/pomiary.md)
- [Etapy i scenariusze testowe](docs/plan.md)
- [Dalsze funkcje i porty](docs/platformy.md)

Jeśli masz przykład nietypowego zachowania dysku, opisz go w Issues. Zastąp nazwy prywatnych plików i kont przykładowymi. Nie załączaj pełnych spisów dysków ani zawartości prywatnych dokumentów.
