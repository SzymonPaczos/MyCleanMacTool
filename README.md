# MyCleanMacTool

**Ile miejsca można odzyskać na Macu?** MyCleanMacTool pokazuje, ile zajmują pamięci podręczne i pliki kompilacji. Osobny wykres pomaga sprawdzić, co zmieniło się od ostatniej instalacji zależności lub kompilacji projektu.

**0.15.0 · Build 18 · wersja testowa na macOS.** Natywny interfejs SwiftUI. Skan działa lokalnie. Podsumowanie można udostępnić asystentowi. Po potwierdzeniu można przenieść wybrane pliki pamięci npm, pip i Yarn do Kosza i przywrócić je z historii.

[Stan prac](docs/tematy.md) · [Wyniki CI](https://github.com/SzymonPaczos/MyCleanMacTool/actions/workflows/macos.yml) · [Scenariusze testowe](docs/plan.md) · [Zgłoszenia na GitHubie](https://github.com/SzymonPaczos/MyCleanMacTool/issues)

[Plan funkcji i prac do 1.0](docs/droga-do-1.0.md) · [Zasady wersjonowania](docs/wersjonowanie.md) · [Porównanie z CleanMyMac](docs/porownanie-cleanmymac.md)

## Jak uruchomić

Wymagania to macOS 14 lub nowszy oraz narzędzia Xcode ze Swift 5.10 lub nowszym. [Pakiet Swift](Package.swift) korzysta z bibliotek systemowych. Z katalogu głównego repozytorium wykonaj

```sh
./scripts/build.sh
open .build/MyCleanMacTool.app
```

[Skrypt](scripts/build.sh) składa pakiet dla bieżącego Maca i weryfikuje lokalny podpis ad hoc. Pakiet nie ma notaryzacji Apple. Wariant `./scripts/build.sh debug` tworzy `MyCleanPreview.app` z osobnymi preferencjami i historią w katalogu tymczasowym.

## Miejsca

**Auto Care** pozostaje pierwszą pozycją paska. Wybierz **MacBook** lub **Ten Mac**, aby otworzyć wykres zajętości. Nad wykresem można przejść do Folderów, Projektów i Autostartu. Tabela pomiarów i Diagnostyka są przy wykresie.

- **iCloud Drive** pokazuje stan dostępu. Po udanym teście w Dostępach wybierz „Zmierz lokalne kopie”. Skan obejmuje folder iCloud Drive na Macu i pomija elementy oznaczone jako zdalne. Wynik nie określa wykorzystania limitu konta.
- **Podłączony dysk** ma własny wiersz z nazwą. Wybierz go, a potem „Przejrzyj foldery…” lub „Zaproponuj porządek…”. Samo otwarcie miejsca nie rozpoczyna odczytu zawartości. Pasek rozpoznaje lokalne dyski zewnętrzne i wymienne z jednoznacznym identyfikatorem. Inny folder można wskazać przez **Widok › Archiwum**.
- **Projekty** są domyślnie przypięte. Kliknij pinezkę w tym widoku, aby zmienić ustawienie. Poprzedni układ przywrócisz, wyłączając **Widok › Grupuj według miejsc** lub korzystając z menu obok nazwy aplikacji.

## Pierwszy skan

1. Wybierz **Skanuj Maca** w pierwszej zakładce **Auto Care** albo w przewodniku **Dostępy**. Możesz pominąć chronione foldery. Jeśli skan już trwa, wybierz **Pokaż skan** w Auto Care lub **Skan w tle** na pasku innej zakładki.
2. Obserwuj nazwę bieżącego katalogu. Animacja sygnalizuje pracę. Pełnej liczby plików jeszcze nie znamy. **Anuluj** lub **Esc** przerywa skan w pełnym podglądzie i zachowuje ostatni udany wynik.
3. **Największe foldery** otwiera listę największych folderów ze wszystkich kategorii, od największego. Kliknij jedną kategorię, żeby sprawdzić, co trzeba będzie pobrać lub zbudować ponownie. Ikona folderu otwiera lokalizację w Finderze.
4. Po instalacji zależności w projekcie testowym ponów skan. W **Zajętości dysku** porównaj odczyty bez zmiany zakresu.

**Potencjalnie do odzyskania** to suma miejsca zajmowanego przez rozpoznane pliki w sprawdzonych folderach. Na wynik wpływają współdzielone bloki APFS i odtwarzanie pamięci podręcznej przez aplikacje. Rozmiary całych projektów, zależności `node_modules` oraz obrazu Docker Desktop sprawdzisz osobno w **Projektach**.

Podczas pracy aplikacji pomiar wolumenu odbywa się co minutę, a skan folderów domyślnie co 15 minut. Zamknięcie okna pozostawia aplikację na pasku menu. Monitoring można wstrzymać lub zakończyć aplikację.

## Porządkowanie pamięci npm, pip i Yarn

Po zakończeniu instalacji pakietów wybierz **Auto Care → Posprzątaj…** i wskaż **npm**, **pip** albo **Yarn**. Zaznacz zweryfikowane pliki, kliknij **Przenieś do Kosza…** i sprawdź listę przed potwierdzeniem. Kolejna instalacja może wymagać internetu. Aplikacja nie opróżnia Kosza. Osobno pokazuje rozmiar przeniesionych plików i zmianę wolnego miejsca.

Dla pip potrzebny jest zakres **Dostępy → Pamięć podręczna**. Do wyboru są rozpoznane pakiety wheel z pamięci HTTP. W kategorii Yarn można przenosić globalne archiwa Berry. **Uwaga na [Yarn Plug’n’Play](https://yarnpkg.com/features/pnp)**. Projekt może bezpośrednio korzystać z archiwum i przestać działać po jego przeniesieniu. Dlatego przed przeniesieniem Yarn wymaga dodatkowego potwierdzenia ryzyka.

**Opcjonalna recenzja.** W **Ustawienia → Tryb deweloperski** wybierz **Codex** lub **Claude**. Przed przeniesieniem i przywróceniem wybierz **Pokaż dane**, a następnie **Poproś o ocenę**. Pozytywna ocena odblokowuje przycisk potwierdzenia. Odmowa lub błąd zatrzymuje operację. Na nowej instalacji ocena jest wyłączona. [Zakres danych i wymagania](docs/agenci.md#ocena-planu-porządków)

**Auto Care → Historia porządków → Decyzje AI** pokazuje ostatnie 200 ocen na tym Macu, w tym odmowy, anulowania i wynik wykonania. Wyczyszczenie ocen zachowuje spisy potrzebne do cofnięcia operacji. [Jak czytać dziennik](docs/agenci.md#dziennik-decyzji-ai)

Aby cofnąć operację, wybierz **Auto Care → Historia porządków → Przywróć…**. Pliki muszą być nadal dostępne. [Zakres i ograniczenia](docs/porzadki-npm.md) · [Mapa przejść](docs/porzadki-przejscia.md)

## Analiza skanu i sprawdzanie projektów

**Asystent → Analizy** (⇧⌘J) pokazuje zapisane oceny. Wybierz **Analizuj każdy skan…** i potwierdź, aby Codex CLI zalogowany do ChatGPT analizował ostatni dostępny wynik oraz każdy kolejny skan folderów. Analiza działa w tle także po zamknięciu okna. Po ponownym uruchomieniu aplikacja wznawia pracę w tym samym zakresie. Każda ocena zużywa limit konta. Możesz zatrzymać analizy, zachowując wyniki. [Zakres danych i sterowanie](docs/agenci.md#asystent-skanu)

W **Rozmowie** możesz zadać pojedyncze pytanie i podejrzeć jego treść. Działa też ręczne kopiowanie raportu dla innego agenta. [Plan porównania małych modeli lokalnych](docs/ocena-modeli.md) obejmuje siedem fikcyjnych przypadków.

W **Auto Care → Pliki kompilacji Swift** kliknij **Sprawdź przed porządkami** przy lokalnym katalogu `.build`. Zobaczysz powody, dla których warto go zachować. Ręcznie dodany plik może wyglądać jak produkt kompilacji. Sprawdzenie działa bez AI. Przenoszenie produktów SwiftPM do Kosza pozostaje wyłączone. [Próba pomiaru i przywracania](docs/proba-pomiaru.md) korzysta z oddzielnych danych testowych.

## Jak czytać wyniki

| Obserwacja | Interpretacja |
|---|---|
| Dwa wskazania dostępnego miejsca | Wykres korzysta z bieżącego wolnego miejsca. Osobno widać szacunek macOS dla ważnych zapisów. |
| Niewyjaśniona część zmiany | Od zmiany zajętości wolumenu odejmujemy przyrosty obserwowanych folderów. Pełny bilans wymaga dwóch kompletnych skanów tego samego zakresu. Na wynik wpływają m.in. współdzielone bloki APFS i zapisy poza zakresem. |
| Git worktree i zależności | Katalog roboczy może zawierać własne `node_modules` lub wyniki kompilacji. Zsumowanie tych kategorii policzyłoby część danych dwukrotnie. |
| Docker Desktop | Rozmiar przydzielonych bloków obrazu maszyny i statystyki `docker system df` opisują różne poziomy tych samych danych. Szacunek odzysku Dockera nie gwarantuje zwolnienia tylu bajtów na Macu. |
| Time Machine | Daty migawek lokalnych i kopii na podłączonym dysku APFS wyznaczają zdarzenia. Aplikacja nie montuje kopii ani nie odtwarza z tych dat historii wolnego miejsca. |

Próbkowanie może pominąć krótkie skoki. Aplikacja nie ustala, który proces wykonał zapis.

## Co uruchamia się w tle?

W **Autostarcie** naciśnij **⌘F** i wyszukaj program lub identyfikator. Zobaczysz źródło wpisu i zadeklarowany harmonogram. Możesz nadać mu własną nazwę w aplikacji i zachować widoczny identyfikator systemowy. Lista obejmuje pliki LaunchAgents i LaunchDaemons w [trzech katalogach](docs/autostart.md#co-obejmuje-lista). Sam wpis nie potwierdza działania procesu.

**Zapytaj AI** pokazuje dane jednego wpisu przed decyzją. Możesz skorzystać z dostępnego modelu Apple, skopiować pytanie do własnego czatu albo wysłać je do OpenAI z użyciem osobno rozliczanego klucza API. Aplikacja nie zapisuje klucza. [Zakres danych i ograniczenia](docs/autostart.md#kiedy-dane-mogą-opuścić-maca)

## Dostępy i prywatność

- **Zakres automatyczny.** Skan obejmuje także ukryte projekty. Domyślnie pomija Biurko, Dokumenty, Pobrane, Obrazy, Muzykę, Filmy, Kosz i Bibliotekę. Oddzielnie można włączyć m.in. Docker Desktop, dane Xcode, pamięć podręczną i dzienniki. Ręczne otwarcie folderu w eksploratorze lub archiwum może wywołać systemowe pytanie o dostęp.
- **Sprawdzanie dostępu.** Przewodnik obejmuje 14 zakresów. Udany test potwierdza odczyt konkretnego folderu w chwili próby. Podfoldery mogą mieć inne ograniczenia. Po odmowie lub zniknięciu katalogu automatyczne próby odczytu tego zakresu zostają wstrzymane. Po zmianie podpisu aplikacji trzeba ponownie potwierdzić włączone zakresy.
- **Zdjęcia.** Dostęp PhotoKit jest niezależny od folderu Obrazy. Liczenie widocznych zdjęć jest opcjonalne. Monitoring pomija pakiety `.photoslibrary`.
- **Historia.** Lokalna baza `~/Library/Application Support/MyCleanMacTool/measurements.sqlite` przechowuje pomiary dysku przez 90 dni i skany folderów przez 8 dni. Zapis obejmuje ścieżki do 100 największych pozycji na folder, do 30 na kategorię narzędzi oraz przykłady błędów. Opcjonalne zestawienia i oceny pozostają w tej samej bazie do wyczyszczenia ich w panelu asystenta lub usunięcia całej historii w ustawieniach.
- **Dziennik porządków.** Spisy plików przechowywane w `~/Library/Application Support/MyCleanMacTool/npm-trash` umożliwiają przywracanie po zamknięciu aplikacji. Czyszczenie historii pomiarów zachowuje dziennik.
- **Archiwum zewnętrzne.** Aplikacja proponuje grupowanie według rozszerzeń, do 100 000 pozycji na plan. Eksport JSON zachowuje także odznaczone pozycje i przyczyny pominięcia. Zawiera nazwy i ścieżki plików. Zapisz go poza źródłem na wolumenie domowym.

## Architektura

Jeden proces łączy okno SwiftUI i menu systemowe. Asystent skanu korzysta z Codex CLI. Opcjonalna recenzja planu korzysta z Codex CLI lub Claude Code w osobnym procesie. Oba widoki korzystają z tego samego stanu pomiarów.

| Kod | Odpowiedzialność |
|---|---|
| [Monitor.swift](Sources/MyCleanMacTool/Monitor.swift) | Harmonogram na `MainActor`, skan w osobnym zadaniu, anulowanie i odrzucanie wyników po zmianie zakresu. |
| [Access.swift](Sources/MyCleanMacTool/Access.swift) | Reguły wykluczeń, wyniki prób odczytu i obsługa PhotoKit. |
| [Scan.swift](Sources/MyCleanMacTool/Scan.swift) | Przejście po drzewie przez `fts` w obrębie wolumenu, bez podążania za dowiązaniami symbolicznymi. Skaner sumuje przydzielone bloki i rozpoznaje dowiązania twarde w ramach jednego skanowanego katalogu. |
| [CacheArchive.swift](Sources/MyCleanMacTool/CacheArchive.swift) | Sprawdzenie struktury ZIP, identyfikatora pakietu Yarn i metadanych odpowiedzi pip. |
| [DecisionJournal.swift](Sources/MyCleanMacTool/DecisionJournal.swift) | Lokalny zapis decyzji, potwierdzenia i skutków operacji. |
| [Recovery.swift](Sources/MyCleanMacTool/Recovery.swift) | Wykrywanie pamięci podręcznych i wyników kompilacji w trakcie skanowania. Kontrola nakładających się zakresów i rozróżnienie niepełnego wyniku od braku pomiaru. |
| [Development.swift](Sources/MyCleanMacTool/Development.swift) | Grupowanie danych projektów podczas tego samego przejścia. Rozpoznawanie worktree wykorzystuje krótki plik wskaźnikowy `.git` do 4 KiB. |
| [ArchiveSelection.swift](Sources/MyCleanMacTool/ArchiveSelection.swift) | Wspólny wybór zdjęcia i jego plików XMP lub AAE. Dowiązania twarde trafiają do ręcznej oceny i nie zwiększają sumy zaznaczonych bajtów. |
| [Storage.swift](Sources/MyCleanMacTool/Storage.swift) | Próbki pojemności, kontrola porównywalności, bilans i historia w SQLite. |
| [DiskChanges.swift](Sources/MyCleanMacTool/DiskChanges.swift) | Wyszukiwanie największych zmian i zachowanie lokalnych minimów, maksimów oraz luk przy rysowaniu długich serii. |
| [StartupCatalog.swift](Sources/MyCleanMacTool/StartupCatalog.swift) i [StartupNames.swift](Sources/MyCleanMacTool/StartupNames.swift) | Odczyt definicji zadań i lokalne nazwy. |
| [StartupExplanation.swift](Sources/MyCleanMacTool/StartupExplanation.swift) | Przygotowanie trzech pól dla modelu i obsługa odpowiedzi. |
| [LocalTools.swift](Sources/MyCleanMacTool/LocalTools.swift) | Odczyty z `tmutil`, `diskutil` i lokalnego silnika Docker Desktop. |

## Testy

```sh
swift test
python3 -B tests/test_notes.py
python3 -B tests/test_ux_flows.py
python3 -B scripts/ux_flows.py --check
python3 -B scripts/ux_flows.py --startup --check
python3 -B scripts/ux_flows.py --places --check
python3 -B scripts/ux_flows.py --advisor --check
python3 -B scripts/ux_flows.py --cleanup --check
```

[Testy Swift](tests/MyCleanMacToolTests) obejmują m.in. porównywalność skanów, ponowne otwarcie bazy, dowiązania, zagnieżdżone zależności, utratę dostępu i plan archiwum. Wykorzystują katalogi tymczasowe i odczyt rzeczywistej pojemności wolumenu. Zachowanie systemowych okien zgód wymaga osobnej [próby na macOS](docs/plan.md#próby-ręczne-na-macos).

Drugie polecenie sprawdza niezależny [prototyp wymiany notatek](docs/agenci.md). Wymaga Pythona 3.9 lub nowszego.

## Badania interfejsu

Oba układy paska zachowują bezpośrednie polecenia w menu **Widok**. Kliknij zajętość w stopce, a następnie **Tabela pomiarów**, aby zobaczyć próbki z okresu wybranego na wykresie. W trakcie pracy kliknij **Skan w tle**, **Analiza archiwum**, **Skan iCloud Drive** lub **Skan folderu**, aby wrócić do zadania. **⌘,** otwiera Ustawienia. **⌘R** w Autostarcie odświeża wpisy, w pozostałych zakładkach odświeża pomiar dysku.

[Mapa nawigacji](docs/nawigacja.md) i [porównanie sześciu zadań](docs/miejsca-przejscia.md) pokazują obie wersje paska. [Projekt okna macOS](docs/projekt-macos.md) przedstawia decyzje projektowe i scenariusze do sprawdzenia.

[Mapa przejść i 27 scenariuszy](docs/przejscia.md) porównują Auto Care z poprzednimi wersjami i zaobserwowanymi ścieżkami w Smart Care. [Mapa Autostartu](docs/autostart-przejscia.md) obejmuje 19 scenariuszy, w tym rezygnację z wysyłki. [Audyt macOS](docs/audyt-macos.md) łączy zalecenia Apple z konkretnymi zmianami w kodzie. [Matryca funkcji](docs/konkurencja.md) obejmuje osiem kolejnych narzędzi. [Metoda audytu](.agents/skills/myclean-ux/SKILL.md) opisuje aktualizację po zmianie interfejsu. Testy sprawdzają spójność modelu i dokumentacji. Odnalezienie przycisku bez podpowiedzi wymaga osobnego testu z użytkownikiem.

## Dalsza lektura

- [Założenia produktu](docs/produkt.md), [model pomiarów](docs/pomiary.md) i [projekt archiwum](docs/archiwum.md) opisują również funkcje rozważane na przyszłość.
- [Inne platformy](docs/platformy.md) i [zasady współpracy](AGENTS.md).
- Krój Inter jest dołączony na [licencji OFL](Resources/OFL.txt).

W [zgłoszeniach](https://github.com/SzymonPaczos/MyCleanMacTool/issues) używaj przykładowych nazw plików i kont. Pomiń prywatne ścieżki, bazy historii i pełne eksporty archiwów.
