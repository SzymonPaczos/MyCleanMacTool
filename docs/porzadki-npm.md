# Porządkowanie pamięci npm

Od 0.13.0 w Auto Care można przenieść wybrane pliki pamięci podręcznej npm do systemowego Kosza. Działanie jest lokalne i wymaga decyzji użytkownika. Sam skan, monitoring i asystent nie przenoszą plików.

Przy włączonej [ocenie w trybie deweloperskim](agenci.md#ocena-planu-porządków) przed każdym końcowym potwierdzeniem wybierz **Poproś o ocenę**. Na tym ekranie możesz sprawdzić, jakie podsumowanie otrzyma Codex lub Claude. Obie operacje wymagają niezależnej pozytywnej oceny.

## Wybór i wynik

1. Zakończ instalacje npm. W **Auto Care** poczekaj na wynik obejmujący katalog domowy lub `~/.npm`. Kliknij **Posprzątaj npm…**. Do listy można też wrócić przez **Historia porządków → Pliki**.
2. Poczekaj na sprawdzenie treści. Początkowo nic nie jest zaznaczone. Wybierz pliki lub **Zaznacz wszystkie**. Kliknij ikonę informacji, żeby zobaczyć pełną ścieżkę. Odświeżenie (⌘R) zeruje wybór.
3. Kliknij **Przenieś do Kosza…** i sprawdź liczbę, rozmiar i listę plików. **Anuluj** pozwala poprawić wybór. Dopiero **Przenieś do Kosza** rozpoczyna operację.
4. W historii sprawdź ilość przeniesionych danych. Zaraz po operacji widać też różnicę wolnego miejsca na tym samym wolumenie. Może wynosić zero lub być ujemna, np. wskutek równoległych zapisów. Brak odczytu końcowego to „Nie ustalono”. Zamknięcie panelu po operacji uruchamia ponowny skan w bieżącym zakresie.

Aplikacja nie opróżnia Kosza. [Dokumentacja npm](https://docs.npmjs.com/cli/v11/commands/npm-cache/) opisuje pamięć podręczną jako wewnętrzny magazyn bez gwarancji dostępności. Po porządkach instalacja może wymagać ponownego pobrania pakietów lub nie udać się bez sieci.

## Cofnięcie

W **Auto Care → Historia porządków** wybierz wpis i **Przywróć… → Przywróć**. Historia działa też po ponownym uruchomieniu. Pokazuje stan zapisany po operacji. Aplikacja nie przeszukuje Kosza w tle.

macOS może poprosić o dostęp do Kosza. Przy braku dostępu rozwiń **Jak znaleźć w Koszu**. Jeżeli Finder oferuje **Odłóż**, użyj go dla wskazanego folderu i ponów przywracanie w aplikacji. Finder oddaje cały folder do katalogu roboczego. Aplikacja rozkłada zawartość w oryginalnych lokalizacjach npm.

Przywracanie wymaga zachowania plików i ich katalogów nadrzędnych. Aplikacja zatrzyma się przy konflikcie, na przykład gdy npm już odtworzył plik. Nie zastępuje nowej wersji. Po opróżnieniu Kosza dziennik nie odtworzy utraconej zawartości.

## Granice działania

- [Spis](../Sources/MyCleanMacTool/NPMCache.swift) dotyczy lokalnej struktury `~/.npm/_cacache/content-v2/sha512/aa/bb/…`. Weryfikuje układ ścieżki, urządzenie, tożsamość katalogów i pliku, właściciela oraz SHA-512 zawartości. Odrzuca m.in. dowiązania i pliki z blokadą. Skan ogólny uwzględnia też inne składniki pamięci npm, dlatego jego szacunek może być większy. Indeks, projekty, zależności i inne magazyny pozostają poza operacją.
- [Koordynator](../Sources/MyCleanMacTool/NPMCleanup.swift) sprawdza aktualność planu, zakres i pomiar przed operacją. Po zakończeniu zwykły skan może zostać oceniony zgodnie z ustawieniami asystenta. Lista wybranych plików i dziennik nie trafiają do modelu.
- [Dziennik](../Sources/MyCleanMacTool/NPMTrash.swift) zachowuje lokalnie wersjonowany spis w `~/Library/Application Support/MyCleanMacTool/npm-trash`. Zawiera skróty, metadane plików, stan i nazwę partii. Czyszczenie historii pomiarów go nie usuwa. Podczas przygotowania w tym samym miejscu znajduje się prywatny folder z wybranymi plikami. Nie usuwaj go ręcznie.
- Przed przeniesieniem aplikacja ponownie sprawdza pliki. Zmienia nazwy bez zastępowania celu i przekazuje sprawdzoną partię do systemowego Kosza. Przy błędzie próbuje wycofać przygotowanie. Gdy stan jest niepewny, wymaga sprawdzenia wpisu zamiast powtarzać operację. Przerwanie nie cofa zakończonego przekazania do Kosza.
- Blokady są doradcze, a system przyjmuje ścieżkę folderu. Operacja nie gwarantuje wyłączności wobec procesu działającego na tym samym koncie w chwili przekazania. Skrót potwierdza zgodność danych ze ścieżką. Nie dowodzi autorstwa npm.

## Weryfikacja

Dwie próby na osobnym wolumenie APFS z włączoną obsługą właścicieli objęły cztery sztuczne wpisy utworzone przez bibliotekę `cacache`. W każdej próbie systemowy Kosz tego wolumenu przyjął dwa wybrane pliki (7 MiB), dwa pozostały na miejscu. Drugi proces odczytał dziennik i przywrócił oba pliki. Porównanie wszystkich czterech zawartości bajt po bajcie powiodło się. Po drugiej próbie biblioteka również odczytała wszystkie wpisy z indeksu.

W podglądzie poza ekranem sprawdzono widoczność przycisku w oknie 1050 × 660 i układ listy, potwierdzenia oraz historii w obu motywach. [Mapa 29 scenariuszy](porzadki-przejscia.md) wynika z kodu. Pozostaje sprawdzić, czy osoby testujące rozpoznają pliki po rozmiarze i ścieżce ze skrótem oraz czy samodzielnie odnajdują cofnięcie. Osobnej próby na koncie testowym wymagają odmowy dostępu, odtworzenie po restarcie Maca i [pomiary z migawkami APFS](plan.md#pierwsze-porządki-w-auto-care).
