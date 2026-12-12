# MyCleanMacTool

**Co zajęło miejsce na Macu od ostatniej kompilacji?** MyCleanMacTool zestawia historię zajętości dysku ze zmianami rozmiarów katalogów. Pozwala przejść od skoku na wykresie do konkretnego projektu, sprawdzić dane Dockera i zobaczyć, jaka część zmiany pozostaje niewyjaśniona.

**0.4.0 · wersja testowa na macOS.** Natywny interfejs SwiftUI. Pomiary zostają na Macu. Aplikacja nie przenosi ani nie usuwa skanowanych plików.

[Stan prac](docs/tematy.md) · [Wyniki CI](https://github.com/SzymonPaczos/MyCleanMacTool/actions/workflows/macos.yml) · [Scenariusze testowe](docs/plan.md) · [Zgłoszenia na GitHubie](https://github.com/SzymonPaczos/MyCleanMacTool/issues)

## Jak uruchomić

Wymagania to macOS 14 lub nowszy oraz narzędzia Xcode ze Swift 5.10 lub nowszym. [Pakiet Swift](Package.swift) korzysta z bibliotek systemowych. Z katalogu głównego repozytorium wykonaj

```sh
./scripts/build.sh
open .build/MyCleanMacTool.app
```

[Skrypt](scripts/build.sh) składa pakiet dla bieżącego Maca i weryfikuje lokalny podpis ad hoc. Pakiet nie ma notaryzacji Apple. Wariant `./scripts/build.sh debug` tworzy `MyCleanPreview.app` z osobnymi preferencjami i historią w katalogu tymczasowym.

## Pierwsze porównanie

1. **Wybierz zakres.** Przy pierwszym uruchomieniu monitoring dostępnej części katalogu domowego rusza w tle. W **Dostępach** możesz pominąć chronione lokalizacje. W **Ustawieniach skanu** możesz też ograniczyć pomiary do jednego projektu.
2. **Poczekaj na pierwszy skan.** Wykonaj typową czynność, np. zainstaluj zależności w projekcie testowym. W zakładce **Przegląd** uruchom kolejny pomiar folderów bez zmiany zakresu.
3. **Sprawdź różnice.** W **Przeglądzie** wybierz wahanie A, B lub C, jeśli są dostępne. W **Diagnostyce zmian** porównaj odczyty. W **Projektach i narzędziach** rozwiń kategorię, np. `node_modules`, i przejdź do katalogu w Finderze.

Podczas pracy aplikacji pomiar wolumenu odbywa się co minutę, a skan folderów domyślnie co 15 minut. Zamknięcie okna pozostawia aplikację na pasku menu. Monitoring można wstrzymać lub zakończyć aplikację.

## Jak czytać wyniki

| Obserwacja | Interpretacja |
|---|---|
| Dwa wskazania dostępnego miejsca | Wykres korzysta z bieżącego wolnego miejsca. Osobno widać szacunek macOS dla ważnych zapisów. |
| Niewyjaśniona część zmiany | Od zmiany zajętości wolumenu odejmujemy przyrosty obserwowanych folderów. Pełny bilans wymaga dwóch kompletnych skanów tego samego zakresu. Na wynik wpływają m.in. współdzielone bloki APFS i zapisy poza zakresem. |
| Git worktree i zależności | Katalog roboczy może zawierać własne `node_modules` lub wyniki kompilacji. Zsumowanie tych kategorii policzyłoby część danych dwukrotnie. |
| Docker Desktop | Rozmiar przydzielonych bloków obrazu maszyny i statystyki `docker system df` opisują różne poziomy tych samych danych. Szacunek odzysku Dockera nie gwarantuje zwolnienia tylu bajtów na Macu. |
| Time Machine | Daty migawek lokalnych i kopii na podłączonym dysku APFS wyznaczają zdarzenia. Aplikacja nie montuje kopii ani nie odtwarza z tych dat historii wolnego miejsca. |

Próbkowanie może pominąć krótkie skoki. Aplikacja nie ustala, który proces wykonał zapis.

## Dostępy i prywatność

- **Zakres automatyczny.** Skan obejmuje także ukryte projekty. Domyślnie pomija Biurko, Dokumenty, Pobrane, Obrazy, Muzykę, Filmy, Kosz i Bibliotekę. Oddzielnie można włączyć m.in. Docker Desktop, dane Xcode, pamięć podręczną i dzienniki. Ręczne otwarcie folderu w eksploratorze lub archiwum może wywołać systemowe pytanie o dostęp.
- **Sprawdzanie dostępu.** Przewodnik obejmuje 14 zakresów. Udany test potwierdza odczyt konkretnego folderu w chwili próby. Podfoldery mogą mieć inne ograniczenia. Po odmowie lub zniknięciu katalogu automatyczne próby odczytu tego zakresu zostają wstrzymane. Po zmianie podpisu aplikacji trzeba ponownie potwierdzić włączone zakresy.
- **Zdjęcia.** Dostęp PhotoKit jest niezależny od folderu Obrazy. Liczenie widocznych zdjęć jest opcjonalne. Monitoring pomija pakiety `.photoslibrary`.
- **Historia.** Lokalna baza `~/Library/Application Support/MyCleanMacTool/measurements.sqlite` przechowuje pomiary dysku przez 90 dni i skany folderów przez 8 dni. Zapis obejmuje ścieżki do 100 największych pozycji na folder, do 30 na kategorię narzędzi oraz przykłady błędów. Historię można wyczyścić w ustawieniach.
- **Archiwum zewnętrzne.** Aplikacja proponuje grupowanie według rozszerzeń, do 100 000 pozycji na plan. Eksport JSON zachowuje także odznaczone pozycje i przyczyny pominięcia. Zawiera nazwy i ścieżki plików. Zapisz go poza źródłem na wolumenie domowym.

## Architektura

Jeden proces łączy okno SwiftUI i menu systemowe. Oba widoki korzystają z tego samego stanu pomiarów.

| Kod | Odpowiedzialność |
|---|---|
| [Monitor.swift](Sources/MyCleanMacTool/Monitor.swift) | Harmonogram na `MainActor`, skan w osobnym zadaniu, anulowanie i odrzucanie wyników po zmianie zakresu. |
| [Access.swift](Sources/MyCleanMacTool/Access.swift) | Reguły wykluczeń, wyniki prób odczytu i obsługa PhotoKit. |
| [Scan.swift](Sources/MyCleanMacTool/Scan.swift) | Przejście po drzewie przez `fts` w obrębie wolumenu, bez podążania za dowiązaniami symbolicznymi. Skaner sumuje przydzielone bloki i rozpoznaje dowiązania twarde w ramach jednego skanowanego katalogu. |
| [Development.swift](Sources/MyCleanMacTool/Development.swift) | Grupowanie danych projektów podczas tego samego przejścia. Rozpoznawanie worktree wykorzystuje krótki plik wskaźnikowy `.git` do 4 KiB. |
| [ArchiveSelection.swift](Sources/MyCleanMacTool/ArchiveSelection.swift) | Wspólny wybór zdjęcia i jego plików XMP lub AAE. Dowiązania twarde trafiają do ręcznej oceny i nie zwiększają sumy zaznaczonych bajtów. |
| [Storage.swift](Sources/MyCleanMacTool/Storage.swift) | Próbki pojemności, kontrola porównywalności, bilans i historia w SQLite. |
| [DiskChanges.swift](Sources/MyCleanMacTool/DiskChanges.swift) | Wyszukiwanie największych zmian i zachowanie lokalnych minimów, maksimów oraz luk przy rysowaniu długich serii. |
| [LocalTools.swift](Sources/MyCleanMacTool/LocalTools.swift) | Odczyty z `tmutil`, `diskutil` i lokalnego silnika Docker Desktop. |

## Testy

```sh
swift test
python3 -B tests/test_notes.py
```

[Testy Swift](tests/MyCleanMacToolTests) obejmują m.in. porównywalność skanów, ponowne otwarcie bazy, dowiązania, zagnieżdżone zależności, utratę dostępu i plan archiwum. Wykorzystują katalogi tymczasowe i odczyt rzeczywistej pojemności wolumenu. Zachowanie systemowych okien zgód wymaga osobnej [próby na macOS](docs/plan.md#próby-ręczne-na-macos).

Drugie polecenie sprawdza niezależny [prototyp wymiany notatek](docs/agenci.md). Wymaga Pythona 3.9 lub nowszego.

## Dalsza lektura

- [Założenia produktu](docs/produkt.md), [model pomiarów](docs/pomiary.md) i [projekt archiwum](docs/archiwum.md) opisują również funkcje rozważane na przyszłość.
- [Inne platformy](docs/platformy.md) i [zasady współpracy](AGENTS.md).
- Krój Inter jest dołączony na [licencji OFL](Resources/OFL.txt).

W [zgłoszeniach](https://github.com/SzymonPaczos/MyCleanMacTool/issues) używaj przykładowych nazw plików i kont. Pomiń prywatne ścieżki, bazy historii i pełne eksporty archiwów.
