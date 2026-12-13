# Stan projektu i priorytety

[Uruchomienie](../README.md) · [Plan funkcji i prac](droga-do-1.0.md) · [Plan weryfikacji](plan.md) · [GitHub Issues](https://github.com/SzymonPaczos/MyCleanMacTool/issues)

**[0.15.0 · Build 18](https://github.com/SzymonPaczos/MyCleanMacTool/commit/421290f) · macOS 14+ · wersja testowa**

Weryfikacja lokalna obejmuje 214 testów Swift, 17 testów ścieżek UX, 5 testów prototypu notatek i budowę pakietu z podpisem ad hoc. [GitHub Actions](https://github.com/SzymonPaczos/MyCleanMacTool/actions/workflows/macos.yml) powtarza te kroki na macOS.

**Ile miejsca można odzyskać i na czym?** W Auto Care użytkownik uruchamia skan, odczytuje szacunek i otwiera największą kategorię lub ranking folderów. Widok **Zajętość dysku** odpowiada na drugie pytanie o to, co zmieniło się między pomiarami, np. po instalacji zależności i kompilacji projektu.

## Analiza i pierwsze porządki

**[Decyzje AI](agenci.md#dziennik-decyzji-ai)** w Auto Care → Historia porządków pokazują do 200 ostatnich ocen. Można sprawdzić, co zaakceptował lub odrzucił model, czy operacja się rozpoczęła, ile przeniesiono i jak zmieniło się wolne miejsce. Osobne wyczyszczenie ocen zachowuje spisy przywracania.

**[Porządki npm, pip i Yarn](porzadki-npm.md)** w Auto Care pozwalają wybrać zweryfikowane pliki z jednej kategorii, przenieść je do Kosza i przywrócić. Wersja 0.15.0 dodaje pobrane pakiety wheel pip i globalne archiwa Yarn Berry. Dla Yarn trzeba dodatkowo potwierdzić ryzyko przerwania działania projektu Plug’n’Play. Aplikacja nie opróżnia Kosza. [Mapa 48 scenariuszy](porzadki-przejscia.md) obejmuje zmianę kategorii, dostęp do pamięci podręcznej i obsługę dziennika. Na danych testowych sprawdzono przy minimalnym rozmiarze okna układ panelu w obu motywach.

**[Tryb deweloperski](agenci.md#ocena-planu-porządków)** w Ustawieniach pozwala wybrać Codex lub Claude do oceny planu przed przeniesieniem do Kosza i przed przywróceniem z historii. Pozytywna ocena odblokowuje osobne potwierdzenie. Odmowa lub błąd zatrzymuje operację. Na nowej instalacji ocena jest wyłączona. Włączenie nie zmienia ustawień stałych analiz.

Oba narzędzia zwróciły poprawną decyzję dla fikcyjnego planu. W podglądzie poza ekranem sprawdzono ustawienia, pytanie, zgodę i odmowę w obu motywach. [Testy](../tests/MyCleanMacToolTests/NPMCleanupTests.swift) obejmują m.in. odpowiedź po anulowaniu, błędy, ponowienie i podmianę wyboru przy identycznych sumach. Następna próba z użytkownikiem powinna sprawdzić, czy odróżnia on akceptację modelu od wykonania operacji. Kontynuować 0A i 3A z listy poniżej.

[Asystent skanu #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) otwiera zakładkę **Analizy**. Po włączeniu Codex ocenia ostatni nieoceniony wynik i kolejne udane skany folderów. [Historia](agenci.md#asystent-skanu) pozostaje na Macu do ręcznego wyczyszczenia. Zmiana zakresu zatrzymuje automat. Ręczna rozmowa ma osobny kontekst i nie trafia do historii analiz.

Sprawdzono w działającej aplikacji włączenie skrótem i potwierdzenie, zapis odpowiedzi, a następnie zapis oceny kolejnego skanu przy zamkniętym panelu. [Testy sesji](../tests/MyCleanMacToolTests/AdvisorSessionTests.swift) obejmują m.in. skan bez okna, równoczesne wyniki, odtworzenie kolejki, przerwanie oraz cofnięcie zgody. [Mapa przejść](analizy-przejscia.md) porównuje dostęp do ocen w 0.11.0 i 0.12.0. [Zestaw siedmiu scenariuszy](ocena-modeli.md) jest gotowy do późniejszych prób z małymi modelami lokalnymi. Nie ma jeszcze wyników porównania.

Po rozszerzeniu pilotażu na pip i Yarn kontynuujemy weryfikację pochodzenia produktów SwiftPM i pomiar Kosza (3A i 0A). Pilotaż miejsc pozostaje otwarty.

**3A.** W Auto Care przy wybranym lokalnym folderze `.build` można sprawdzić zawartość przed porządkami. [Próba 75 projektów](../tests/MyCleanMacToolTests/SwiftProductReviewTests.swift) potwierdziła ograniczenie rankingu do 30 pozycji. W 15 projektach ręcznie dodany plik `.o` spełniał regułę tak samo jak produkt kompilacji. Nazwa i położenie nie potwierdzają pochodzenia. Żaden katalog nie uzyskał zgody na przeniesienie.

**0A.** [Symulacja w katalogu tymczasowym](proba-pomiaru.md) objęła trzy miary miejsca, sprawdzenie tożsamości i treści po przywróceniu oraz konflikt nazwy. W dwóch [próbach npm na osobnym wolumenie APFS](porzadki-npm.md#weryfikacja) systemowy Kosz przyjął wybrane pliki. Po ponownym uruchomieniu procesu odtworzono je z dziennika i sprawdzono zgodność bajt po bajcie. W 0.15.0 dwukrotnie sprawdzono na oddzielnym wolumenie przeniesienie i przywrócenie wszystkich trzech kategorii. Zgadzały się sumy 18 plików kontrolnych. Pozostaje pomiar w trzech punktach na izolowanym koncie.

## Miejsca w wersji testowej

[Zgłoszenie #9](https://github.com/SzymonPaczos/MyCleanMacTool/issues/9) pozostaje otwarte do pilotażu. Nowy układ jest domyślny, a **Widok › Grupuj według miejsc** pozwala przełączać oba działające warianty. [Sześć tras](miejsca-przejscia.md) porównano na podstawie kodu. Stan dostępu iCloud jest o jedno kliknięcie bliżej, Autostart o jedno dalej. Projekty są domyślnie przypięte. Filtry i zaznaczenia pozostają w pamięci na czas sesji okna.

[Próby iCloud Drive](../tests/MyCleanMacToolTests/CloudSpaceTests.swift) obejmują fikcyjny folder, brak i cofnięcie dostępu, odwołanie odczytu oraz zachowanie ostatniego wyniku po błędzie. [Próby dysków](../tests/MyCleanMacToolTests/ExternalSpaceTests.swift) obejmują symulację podłączenia, zmiany nazwy, odłączenia, niejednoznacznych identyfikatorów i wymiany nośnika. Do sprawdzenia na koncie testowym pozostają prawdziwa synchronizacja i fizyczne nośniki.

## Najbliższe prace

[Plan do 1.0](droga-do-1.0.md) uwzględnia [recenzję pierwszego szkicu przez Claude Fable 5.2](droga-do-1.0.md#wnioski-z-recenzji-planu). Odbiór wymaga osobnego sprawdzenia czasu i skutków działania na Macu. Sam rozmiar pozycji w Koszu nie dowodzi wzrostu wolnego miejsca.

1. **Eksperymenty 0A i 3A.** Na izolowanym koncie powtórzyć pomiar z systemowym Koszem. Dla małego katalogu produktów jednego celu SwiftPM sprawdzić manifest kompilacji, ignorowanie przez Git i wykrywanie zmian ręcznych. Przy braku dowodów zawęzić regułę lub wybrać inną kategorię. [Próby 32–42](plan.md#pierwsze-porządki-w-auto-care) opisują oczekiwane zachowanie. Produkty SwiftPM pozostają w podglądzie.
2. **Równolegle 1A, 2A i 2B.** Porównać [oba działające układy z pięcioma osobami](nawigacja.md#jak-sprawdzić-wariant-przed-wdrożeniem), sprawdzić granice odczytu i zebrać pomiary bazowe monitoringu. Zachować możliwość wyboru klasycznego paska na czas prób.
3. **Porządki i cofanie.** Na koncie testowym zweryfikować odmowę dostępu do Kosza, odłożenie folderu przez Finder i przywracanie po restarcie Maca. W [próbie Plug’n’Play](porzadki-npm.md#weryfikacja) przeniesienie aktywnego archiwum uniemożliwiło znalezienie pakietu do czasu jego przywrócenia. Sprawdzić z użytkownikami, czy rozumieją ten skutek przed zatwierdzeniem. Zmierzyć koszt walidacji dużych zbiorów i ocenić zrozumiałość listy npm. Dla produktów SwiftPM zachować kolejność 3B, 4A, 5A, 4B po potwierdzeniu pochodzenia plików.

[Pomiar efektu #8](https://github.com/SzymonPaczos/MyCleanMacTool/issues/8) · [Próba menu #9](https://github.com/SzymonPaczos/MyCleanMacTool/issues/9) · [Plan SwiftPM #10](https://github.com/SzymonPaczos/MyCleanMacTool/issues/10) · [Przywracanie #11](https://github.com/SzymonPaczos/MyCleanMacTool/issues/11)

## Co działa i jak to sprawdzić

| Obszar | Dostępne w aplikacji | Następna próba |
|---|---|---|
| [Skan miejsca do odzyskania](../Sources/MyCleanMacTool/Recovery.swift) | Przycisk „Skanuj Maca” w Auto Care i przewodniku dostępów. Wynik pokazuje rozpoznane pamięci podręczne i pliki kompilacji od największej kategorii. Panel boczny pokazuje ścieżki i skutki usunięcia. „Największe foldery” łączy największe foldery z każdej kategorii. [Testy](../tests/MyCleanMacToolTests/RecoveryTests.swift) obejmują nakładające się katalogi i wykluczenia. | Przy minimalnym rozmiarze okna sprawdzić, czy nowy użytkownik bez wskazówek znajduje skan i potrafi wskazać największe źródło. Na danych testowych porównać szacunek z faktyczną zmianą wolnego miejsca w APFS. |
| [Autostart i wyjaśnianie wpisu](autostart.md) | Wyszukiwanie definicji launchd, harmonogram, lokalna nazwa i opcjonalne pytanie o jeden wpis. W działającej aplikacji sprawdzono ⌘F, wybór wyniku, podgląd trzech pól, blokadę wysyłki bez klucza i powrót przez Esc z zachowaniem filtra. | Ocenić trafność nazw na fikcyjnych danych i modelu dostępnym na Macu. Odpowiedzi API testowano z zastępczym serwerem, bez płatnych zapytań. |
| [Dostępy #3](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) | Monitoring dostępnej części katalogu domowego rusza przy pierwszym uruchomieniu. Przewodnik pokazuje 14 zakresów i osobne opcje dla PhotoKit, pełnego dostępu oraz testu wolumenu. Utrata dostępu wstrzymuje automatyczne próby. | Na koncie testowym sprawdzić odmowę w oknie macOS, powrót z ustawień i cofnięcie zgody po aktualizacji. Testy automatyczne symulują te zdarzenia. |
| [Historia dysku #4](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) | Widok Zajętość dysku pokazuje wolne miejsce i do trzech wahań do zbadania. Szacunek macOS dla ważnych zapisów jest w Diagnostyce. Wykres zachowuje przerwy w pomiarach. Dostępna jest tabela próbek. | Zmierzyć obciążenie i przyrost bazy w spoczynku oraz podczas kompilacji. Sprawdzić ciągłość historii po uśpieniu. |
| [Diagnostyka projektów #5](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) | Skaner rozpoznaje m.in. obraz Docker Desktop, pamięć npm, zależności i katalogi robocze Git. [Bilans](pomiary.md) wymaga porównywalnych skanów. Statystyki silnika Docker są pokazywane oddzielnie. | Odtworzyć dwa przeciwstawne zdarzenia o niewielkim saldzie. Sprawdzić, czy brak próbki i odmowa dostępu pozostają widoczne w analizie. |
| [Archiwum zewnętrzne #1](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) | Wybór plików, proponowane ścieżki według rozszerzeń, alokacja i eksport JSON. Zdjęcia oraz powiązane XMP i AAE są wybierane razem. | Na nośniku testowym sprawdzić konflikty nazw, pary Live Photos i odłączenie podczas odczytu. [Kryteria bezpieczeństwa](archiwum.md) obejmują zachowanie oryginałów. |

## Decyzje projektowe

- **[Wersjonowanie](wersjonowanie.md).** Poprawki zmieniają trzeci człon, nowe funkcje drugi. Wydanie 1.0.0 oznacza gotowość do codziennego użytku. Numer kompilacji rośnie oddzielnie.
- **Interfejs macOS.** Zaakceptowano wygląd i animacje Auto Care oraz układ pozostałych dziewięciu zakładek w wersji 0.9.0. Te widoki są punktem odniesienia dla kolejnych funkcji.
- **Zakres na starcie.** W [pierwszej wersji](https://github.com/SzymonPaczos/MyCleanMacTool/commit/6e1c63a) konfiguracja poprzedzała pomiary. [Automatyczny start](https://github.com/SzymonPaczos/MyCleanMacTool/commit/8cdb498) pozwala od razu tworzyć historię. [Oddzielne zgody](https://github.com/SzymonPaczos/MyCleanMacTool/commit/6acbaab) pozwalają pominąć chronione foldery. Zmiana zakresu rozpoczyna nowe porównanie folderów i zachowuje historię dysku.
- **Wiarygodność pomiaru.** Wykres pokazuje zmianę zajętości wolumenu. Skan katalogu mierzy przydzielone bloki. Aplikacja nie identyfikuje procesu odpowiedzialnego za zapis. Pominięcie folderu nie oznacza zwolnienia miejsca.
- **Granica zapisu.** Skaner pozostawia pliki na miejscu. Historia zostaje na Macu. Zaznaczenie w archiwum zmienia plan. Rozmiar zaznaczonych plików nie przesądza o możliwym odzysku miejsca.

## Sprawdzenie interfejsu

**[Przeprojektowanie aplikacji na Macu](projekt-macos.md)** objęło pozostałe dziewięć zakładek i wybór źródeł. W każdej zakładce można teraz śledzić skan i go anulować. Dostępy odróżniają udany test od objęcia folderu skanem. [Dwie mapy i macierz dziewięciu tras](nawigacja.md) pokazują m.in. drogę od wykresu do pomiarów i folderów. W działającej wersji 0.9.0 sprawdzono przejście z wykresu do tabeli, powrót do trwającego skanu i otwarcie Ustawień skrótem ⌘, na Macu. Pozostaje sprawdzić całą trasę klawiaturą, powrót fokusu i VoiceOver według [planu weryfikacji](plan.md).

[Porównanie ścieżek](przejscia.md) obejmuje 27 scenariuszy. W każdej badanej wersji własnej aplikacji wystarcza jedno polecenie skanu. Od 0.6.0 jedno kliknięcie prowadzi też do rankingu folderów ze wszystkich kategorii. [Matryca funkcji konkurencji](konkurencja.md) i [narzędzia do audytu](narzedzia-ux.md) pomagają zaplanować dalsze testy. Następna próba ma sprawdzić, czy użytkownik bez podpowiedzi znajduje największy folder i wyjaśnia konsekwencje jego usunięcia.

[Audyt macOS](audyt-macos.md) obejmuje obsługę niepełnego skanu, koszt odtworzenia danych i powrót klawiaturą. [Mapa Autostartu](autostart-przejscia.md) opisuje 19 scenariuszy. W teście z użytkownikiem warto sprawdzić, czy odróżnia on zadeklarowaną godzinę startu od faktycznego wykonania zadania.

Po wdrożeniu trzech widoków z prototypu Claude Design rozdzielono skan i historię dysku. [Test układu](../tests/MyCleanMacToolTests/LayoutTests.swift) mierzy cztery ekrany przy dwóch szerokościach. [Test całego okna](../tests/MyCleanMacToolTests/WorkspaceLayoutTests.swift) sprawdza 48 wariantów przy minimalnym rozmiarze. Obejmuje dwanaście widoków z danymi i bez danych w obu motywach. [Testy miejsc](../tests/MyCleanMacToolTests/PlacesTests.swift) sprawdzają też oba paski i stan odłączenia dysku. [Testy skanera](../tests/MyCleanMacToolTests/ScanActivityTests.swift) sprawdzają zmianę nazwy, pominięcia i przerwanie pracy, a [testy Auto Care](../tests/MyCleanMacToolTests/CareStageTests.swift) obejmują ograniczenie ruchu.

## Dalsze kierunki

| Temat | Co trzeba ustalić przed wdrożeniem |
|---|---|
| Time Machine | Dziś widoczne są daty migawek. Na testowych kopiach porównać ten sam folder i oznaczyć źródło, wykluczenia oraz braki. Sama data nie odtwarza dawnej zajętości wolumenu. |
| [Kopia według planu #2](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) | Na danych jednorazowych sprawdzić integralność kopii, kolizję nazw i wznowienie po przerwaniu. Zachować źródło. |
| [Lokalna analiza treści #6](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) | Porównać trafność klasyfikacji z regułami według rozszerzeń na przykładowym zbiorze. Analiza treści wymaga osobnego wyboru. |
| [Opcjonalny asystent #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) | Ocenić małe modele lokalne na tym samym zestawie raportów. Rozszerzyć integrację o innych dostawców i agenta lokalnego. Sprawdzić cofnięcie zgody przy zmianie klienta, widoczną historię działań i przerwanie w trakcie nawigacji. [Prototyp wymiany notatek](agenci.md) działa osobno i nie wymaga zmiany układu projektów. |
| Poczta i chmury | Oddzielić lokalną kopię od stanu konta. Sprawdzić zachowanie przy braku sieci i cofnięciu zgody. |
| [Inne platformy](platformy.md) | Po sprawdzeniu scenariusza na Macu ocenić osobno możliwości Windows, iOS, iPadOS i Androida. |
