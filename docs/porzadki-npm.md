# Porządkowanie pamięci npm, pip i Yarn

Od 0.13.0 w Auto Care można przenieść wybrane pliki pamięci podręcznej npm do systemowego Kosza. W 0.15.0 doszły pip i Yarn Berry. Każda partia obejmuje jedną kategorię i wymaga decyzji użytkownika. Sam skan, monitoring i asystent nie przenoszą plików.

Przy włączonej [ocenie w trybie deweloperskim](agenci.md#ocena-planu-porządków) przed każdym końcowym potwierdzeniem wybierz **Poproś o ocenę**. Na tym ekranie możesz sprawdzić, jakie podsumowanie otrzyma Codex lub Claude. Obie operacje wymagają niezależnej pozytywnej oceny.

## Wybór i wynik

1. Zakończ instalacje pakietów. W **Auto Care** poczekaj na wynik obejmujący wybraną pamięć. Kliknij **Posprzątaj…** i wybierz kategorię. Zmiana kategorii zeruje zaznaczenie. Do listy można też wrócić przez **Historia porządków → Pliki**.
2. Poczekaj na sprawdzenie treści. Początkowo nic nie jest zaznaczone. Wybierz pliki lub **Zaznacz wszystkie**. Kliknij ikonę informacji, żeby zobaczyć pełną ścieżkę. Odświeżenie (⌘R) zeruje wybór.
3. Kliknij **Przenieś do Kosza…** i sprawdź liczbę, rozmiar i listę plików. **Anuluj** pozwala poprawić wybór. Dla Yarn zapoznaj się z ostrzeżeniem o Plug’n’Play i zaznacz pole potwierdzenia, jeśli akceptujesz ryzyko. Dopiero **Przenieś do Kosza** rozpoczyna operację.
4. W historii sprawdź ilość przeniesionych danych. Zaraz po operacji widać też różnicę wolnego miejsca na tym samym wolumenie. Może wynosić zero lub być ujemna, np. wskutek równoległych zapisów. Brak odczytu końcowego to „Nie ustalono”. Zamknięcie panelu po operacji uruchamia ponowny skan w bieżącym zakresie.

Aplikacja nie opróżnia Kosza. [Dokumentacja npm](https://docs.npmjs.com/cli/v11/commands/npm-cache/) opisuje pamięć podręczną jako wewnętrzny magazyn bez gwarancji dostępności. Po porządkach instalacja może wymagać ponownego pobrania pakietów lub nie udać się bez sieci.

## Co można wybrać

[Walidator archiwów](../Sources/MyCleanMacTool/CacheArchive.swift) odczytuje strukturę ZIP bez wypakowywania plików. Na liście pip i Yarn pokazuje nazwę oraz wersję pakietu. To opis do wglądu, nie podstawa wyboru ścieżki.

| Kategoria | Obsługiwany katalog i pliki | Ograniczenia |
|---|---|---|
| npm | `~/.npm/_cacache/content-v2/sha512` z sumą SHA-512 w ścieżce zgodną z zawartością | Indeks i pozostałe pliki npm zostają na miejscu. |
| pip | `~/Library/Caches/pip/http-v2` z poprawnym układem klucza, plikami `.body` zawierającymi wheel i pasującymi metadanymi odpowiedzi | Wymaga **Dostępy → Pamięć podręczna** także przy przywracaniu. Metadane zostają na miejscu. Zmiana metadanych blokuje odtworzenie starej odpowiedzi. |
| Yarn Berry | `~/.yarn/berry/cache` z rozpoznanym archiwum ZIP, identyfikatorem pakietu i zgodną strukturą katalogów | Pomijane są Yarn Classic oraz katalogi projektów. [Plug’n’Play](https://yarnpkg.com/features/pnp) może odwoływać się bezpośrednio do globalnych archiwów. Projekt może przestać działać do czasu przywrócenia archiwów lub ponownej instalacji. |

Aplikacja nie wie, które projekty nadal korzystają z globalnego archiwum. W razie wątpliwości pozostaw je na miejscu. [pip](https://pip.pypa.io/en/stable/topics/caching/) może zmieniać układ pamięci między wydaniami. Aplikacja pomija nieobsługiwane formaty. Szczegóły implementacji opisują [SafeFileCache](https://github.com/pypa/pip/blob/main/src/pip/_internal/network/cache.py) oraz [Yarn Cache](https://github.com/yarnpkg/berry/blob/master/packages/yarnpkg-core/sources/Cache.ts).

## Cofnięcie

W **Auto Care → Historia porządków** wybierz wpis i **Przywróć… → Przywróć**. Historia działa też po ponownym uruchomieniu. Pokazuje stan zapisany po operacji. Aplikacja nie przeszukuje Kosza w tle.

macOS może poprosić o dostęp do Kosza. Przy braku dostępu rozwiń **Jak znaleźć w Koszu**. Jeżeli Finder oferuje **Odłóż**, użyj go dla wskazanego folderu i ponów przywracanie w aplikacji. Finder oddaje cały folder do katalogu roboczego. Aplikacja rozkłada zawartość w oryginalnych lokalizacjach.

Przywracanie wymaga zachowania plików i ich katalogów nadrzędnych. Aplikacja zatrzyma się przy konflikcie, na przykład gdy menedżer pakietów już odtworzył plik. Nie zastępuje nowej wersji. Po opróżnieniu Kosza dziennik nie odtworzy utraconej zawartości.

## Granice działania

- [Spis](../Sources/MyCleanMacTool/NPMCache.swift) weryfikuje układ ścieżki, urządzenie, tożsamość katalogów i pliku, właściciela oraz SHA-512 zawartości. Odrzuca m.in. dowiązania i pliki z blokadą. Skan ogólny uwzględnia też inne składniki pamięci, dlatego jego szacunek może być większy.
- [Koordynator](../Sources/MyCleanMacTool/NPMCleanup.swift) sprawdza aktualność planu, zakres i pomiar przed operacją. Po zakończeniu zwykły skan może zostać oceniony zgodnie z ustawieniami asystenta. Lista wybranych plików i dziennik nie trafiają do modelu.
- [Dziennik](../Sources/MyCleanMacTool/NPMTrash.swift) zachowuje lokalnie wersjonowany spis w `~/Library/Application Support/MyCleanMacTool/npm-trash`. Zawiera skróty, metadane plików, identyfikatory pakietów pip i Yarn, stan i nazwę partii. Program odczytuje wcześniejsze wpisy npm w formacie 1. Dla pip i Yarn zapisuje format 2, którego starsze wersje aplikacji nie obsługują. [Decyzje AI](agenci.md#dziennik-decyzji-ai) są w osobnym pliku. Czyszczenie historii pomiarów go nie usuwa. Podczas przygotowania w tym samym miejscu znajduje się prywatny folder z wybranymi plikami. Nie usuwaj go ręcznie.
- Przed przeniesieniem aplikacja ponownie sprawdza pliki. Zmienia nazwy bez zastępowania celu i przekazuje sprawdzoną partię do systemowego Kosza. Przy błędzie próbuje wycofać przygotowanie. Gdy stan jest niepewny, wymaga sprawdzenia wpisu zamiast powtarzać operację. Przerwanie nie cofa zakończonego przekazania do Kosza.
- Blokady są doradcze, a system przyjmuje ścieżkę folderu. Operacja nie gwarantuje wyłączności wobec procesu działającego na tym samym koncie w chwili przekazania. Ponowna kontrola SHA-512 wykrywa zmianę treści od podglądu. Sama suma nie dowodzi pochodzenia pliku.

## Weryfikacja

**0.15.0.** Na oddzielnym wolumenie APFS wytworzono po dwa wpisy npm, pakiety wheel pobrane przez pip 26.3 oraz dwa globalne archiwa Yarn 4.18.1. Spis pip dopuścił dwa z sześciu plików odpowiedzi HTTP. W dwóch przebiegach systemowy Kosz przyjął po jednym wybranym pliku każdej kategorii. Osobny proces przywrócił je z dziennika. Sumy SHA-512 wszystkich 18 plików w testowanych drzewach były identyczne jak na początku. Wszystkie cztery archiwa przeszły końcową kontrolę CRC. [Testy](../tests/MyCleanMacToolTests/AdditionalCacheTests.swift) obejmują też odmowę mieszania kategorii, zmianę metadanych i kontrolę potwierdzenia ryzyka Plug’n’Play.

**Próba Plug’n’Play.** W tymczasowym projekcie Yarn 4.18.1 z globalnym magazynem i wyłączonymi skryptami instalacyjnymi sprawdzono wyszukiwanie zależności przez Node. Przed przeniesieniem archiwum wyszukiwanie działało. Po przeniesieniu do symulowanego Kosza Node zgłosił brak pakietu. Po przywróceniu wyszukiwanie znów działało bez instalacji. Próba dotyczyła rozwiązywania ścieżki bez wykonywania kodu pakietu.

**0.13.0.** Dwie próby na osobnym wolumenie APFS z włączoną obsługą właścicieli objęły cztery sztuczne wpisy utworzone przez bibliotekę `cacache`. W każdej próbie systemowy Kosz tego wolumenu przyjął dwa wybrane pliki (7 MiB), dwa pozostały na miejscu. Drugi proces odczytał dziennik i przywrócił oba pliki. Porównanie wszystkich czterech zawartości bajt po bajcie powiodło się. Po drugiej próbie biblioteka również odczytała wszystkie wpisy z indeksu.

W podglądzie poza ekranem sprawdzono widoczność przycisku w oknie 1050 × 660 i układ listy, potwierdzenia oraz historii w obu motywach. [Mapa 48 scenariuszy](porzadki-przejscia.md) wynika z kodu. Pozostaje sprawdzić, czy osoby testujące rozpoznają pliki po rozmiarze i ścieżce ze skrótem oraz czy samodzielnie odnajdują cofnięcie. Osobnej próby na koncie testowym wymagają odmowy dostępu, odtworzenie po restarcie Maca i [pomiary z migawkami APFS](plan.md#pierwsze-porządki-w-auto-care).
