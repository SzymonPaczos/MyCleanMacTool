# Plan weryfikacji MyCleanMacTool

[Uruchomienie](../README.md#jak-uruchomić) · [Plan funkcji i prac](droga-do-1.0.md) · [Stan prac](tematy.md) · [Zasady pomiarów](pomiary.md)

## Testy automatyczne

Polecenie `swift test` uruchamia testy pakietu. Pojedynczy zestaw można wybrać przez `swift test --filter AccessLifecycleTests`.

| Obszar | Testy | Co można sprawdzić |
|---|---|---|
| [Ocena planu porządków](agenci.md#ocena-planu-porządków) | [Protokół](../tests/MyCleanMacToolTests/CleanupReviewTests.swift), [Claude](../tests/MyCleanMacToolTests/ClaudeReviewClientTests.swift), [Codex](../tests/MyCleanMacToolTests/AdvisorClientTests.swift), [decyzja](../tests/MyCleanMacToolTests/NPMCleanupTests.swift) | Ocena jednego planu, reakcja na błąd, zmiana wyboru i przerwanie. W próbie ręcznej sprawdzić rozróżnienie zgody modelu i wykonania operacji. |
| [Decyzje AI](agenci.md#dziennik-decyzji-ai) | [Zapis i wznowienie](../tests/MyCleanMacToolTests/DecisionJournalTests.swift) | Odmowa, rezygnacja po zgodzie, wynik operacji, przerwanie, utrata dostępu i osobne czyszczenie ocen. |
| [Archiwa pip i Yarn](porzadki-npm.md#co-można-wybrać) | [Formaty i granice działania](../tests/MyCleanMacToolTests/AdditionalCacheTests.swift) | W próbie ręcznej sprawdzić konsekwencje dla projektu Plug’n’Play na koncie testowym i odmowę dostępu do pamięci podręcznej pip. |
| [Porządki npm](porzadki-npm.md) | [Spis](../tests/MyCleanMacToolTests/NPMCacheTests.swift), [wybór](../tests/MyCleanMacToolTests/NPMSelectionTests.swift), [koordynacja](../tests/MyCleanMacToolTests/NPMCleanupTests.swift), [Kosz](../tests/MyCleanMacToolTests/NPMTrashTests.swift) | SHA-512, podmiany, blokady, pomiar, przerwanie, konflikt i odtworzenie z dziennika. |
| Skan miejsca do odzyskania | [RecoveryTests](../tests/MyCleanMacToolTests/RecoveryTests.swift), [RecoveryScanTests](../tests/MyCleanMacToolTests/RecoveryScanTests.swift) | Rozpoznawanie źródeł, ochrona plików, zagnieżdżenia, brak uprawnień, stare odczyty, anulowanie i dołączenie do skanu w tle. |
| [Dostępy #3](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) | [Zakres](../tests/MyCleanMacToolTests/AccessTests.swift), [przewodnik](../tests/MyCleanMacToolTests/AccessGuideTests.swift), [zmiany dostępu](../tests/MyCleanMacToolTests/AccessLifecycleTests.swift) | Wykluczenia w drzewie testowym, trwałość wyboru, utrata dostępu i jednokrotne ponowienie próby po powrocie z ustawień. |
| [Historia #4](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) i [bilans #5](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) | [StorageTests](../tests/MyCleanMacToolTests/StorageTests.swift), [DiskChangesTests](../tests/MyCleanMacToolTests/DiskChangesTests.swift) | Pojemność wolumenu, ponowne otwarcie SQLite, usuwanie starych próbek, dowiązania, przerwy w pomiarach i porównywalność zakresów. |
| Narzędzia programistyczne | [DevTests](../tests/MyCleanMacToolTests/DevTests.swift) | Rozpoznawanie worktree i zagnieżdżonych zależności, zgodność starszych raportów, interpretacja danych Dockera i nazw migawek. |
| [Plan archiwum #1](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) | [StorageTests](../tests/MyCleanMacToolTests/StorageTests.swift), [ArchiveSelectionTests](../tests/MyCleanMacToolTests/ArchiveSelectionTests.swift) | Powtarzalny plan, ochrona repozytorium, wybór powiązanych plików XMP i AAE, suma zaznaczonych bajtów oraz zachowanie wyjątków po eksporcie. |

[Test eksportu](../tests/MyCleanMacToolTests/ArchiveExportTests.swift) sprawdza odrzucenie zapisu w źródle i ochronę istniejących plików. [Test układu](../tests/MyCleanMacToolTests/LayoutTests.swift) mierzy widoki z danymi przykładowymi bez otwierania okna. Oba zestawy uruchamia również [konfiguracja CI](../.github/workflows/macos.yml).

[Graf przejść](przejscia.json) jest ręcznym modelem ścieżek. Po zmianie nawigacji zaktualizuj stany i drogi, uruchom `python3 -B scripts/ux_flows.py` i przejrzyj [wygenerowane mapy](przejscia.md). Polecenia `python3 -B tests/test_ux_flows.py` i `python3 -B scripts/ux_flows.py --check` wykrywają błędy grafu i rozbieżności dokumentacji. Faktyczne zachowanie okna wymaga osobnej próby.

[Mapa Autostartu](autostart-przejscia.md) ma osobny [graf](autostart-przejscia.json). Do generowania i sprawdzania dodaj opcję `--startup`. [Testy zapytań](../tests/MyCleanMacToolTests/StartupExplanationTests.swift) sprawdzają żądanie na fikcyjnych danych bez połączenia z usługą.

[Porównanie sześciu tras przez miejsca](miejsca-przejscia.md) powstaje z [osobnego grafu](miejsca-przejscia.json). Do generowania i sprawdzania dodaj opcję `--places`. Próbę obu układów przeprowadź w tej samej kompilacji, przełączając **Widok › Grupuj według miejsc**.

## Próby ręczne na macOS

Użyj osobnego konta testowego, przykładowych danych i pakietu zbudowanego przez `./scripts/build.sh debug`. Zanotuj wersję systemu, wersję aplikacji, zakres i wynik każdej próby. Do zgłoszenia wystarczą kroki odtworzenia i zaobserwowane zachowanie.

1. **Pierwszy start.** Pomiń Pobrane i pozostaw monitoring włączony na dwa skany. Sprawdź, czy przybywa próbek na wykresie, a skaner nie pyta w tle o pominięty folder.
2. **Odmowa i powrót.** Uruchom test Pobranych i odmów dostępu. Przywróć zgodę w ustawieniach macOS. Wróć bezpośrednio do tej samej pozycji. Oczekuj jednej ponownej próby. Powtórz z przejściem do innej aplikacji i sprawdź, czy oczekująca próba została anulowana.
3. **Zmiana zakresu.** Cofnij zgodę na obserwowany folder. Sprawdź, czy brak odczytu nie pojawia się jako zwolnione miejsce. Po zainstalowaniu kompilacji z innym podpisem sprawdź, czy poprzednio włączone zakresy czekają na potwierdzenie.
4. **Przyrost w projekcie.** Wybierz dostępny folder testowy. Po pierwszym skanie dodaj plik do zagnieżdżonego `node_modules` i ponów skan. Sprawdź pojedyncze ujęcie zmiany w kategorii oraz niezależny wynik całego wolumenu.
5. **Archiwum zewnętrzne.** Na nośniku testowym umieść zdjęcie z plikiem XMP, osobny XMP i repozytorium Git. Odznacz plik towarzyszący zdjęciu. Sprawdź, czy zdjęcie również zostało odznaczone. Wyeksportuj plan poza źródłem i potwierdź zachowanie obu wpisów oraz przyczyn pominięcia. Porównaj zawartość nośnika przed próbą i po niej.
6. **Widoczność skanu.** Przy minimalnej szerokości okna znajdź przycisk „Skanuj Maca” bez przewijania. Sprawdź wynik dla tymczasowej pamięci npm, otwórz kategorię i porównaj ścieżkę z Finderem. Po anulowaniu następnej próby sprawdź oznaczenie poprzedniego wyniku.
7. **Rozpoznanie zadania.** Na koncie testowym znajdź fikcyjny wpis po fragmencie identyfikatora. Nadaj lokalną nazwę, odśwież i przywróć propozycję. Porównaj oryginalny plik przed i po próbie. W podglądzie AI sprawdź trzy pola i brak ścieżek. Wyjdź przez Esc. Filtr i wybór powinny pozostać bez zmian. Powtórz z VoiceOver.
8. **Postęp i powrót.** W folderze testowym przygotuj kilka głęboko zagnieżdżonych projektów. Podczas skanu porównaj nazwę z drzewem testowym. W pełnym podglądzie naciśnij Esc i sprawdź, czy nazwa znika, a ostatni udany wynik zostaje. Podczas kolejnego pomiaru w tle sprawdź dostępność listy i wybierz „Pokaż skan”. Powtórz z włączonym ograniczeniem ruchu i z VoiceOver. Czytnik powinien umożliwiać odczyt nazwy na żądanie bez przerywania użytkownikowi przy każdym odświeżeniu.
9. **Zmiana zakładki podczas skanu.** W trakcie skanu testowych folderów ukryj pasek boczny przez ⌃⌘S. W menu Widok otwórz Projekty. Wróć przez „Skan w tle” i sprawdź, czy trwa ten sam pomiar. Po zakończeniu użyj skrótu ⌘, do otwarcia Ustawień. Powtórz z VoiceOver, śledząc fokus po zmianie widoku.

## Projekt rozpoznawania zdarzeń

Obecna aplikacja porównuje skany. Kolejny eksperyment ma sprawdzić, czy ze zbioru obserwacji można odtworzyć dwa zdarzenia o przeciwnych skutkach, nawet gdy końcowe saldo jest niewielkie. Do prób E1–E3 przygotujemy syntetyczne dane i oczekiwane wyniki niezależne od dostępu do Dockera i usług sieciowych.

Przykładowy wynik dla E1 i E2, z punktu widzenia **wolnego miejsca**. Wzrost zajętości na wykresie aplikacji ma przeciwny znak.

```json
{
  "unit": "GB",
  "events": [
    {"source": "E1", "freeDelta": 29.5, "cause": "closed_handle"},
    {"source": "E2", "freeDelta": -30.3, "cause": "database_copy",
     "decision": "keep", "reason": "active_trial"}
  ],
  "freeDelta": -0.8,
  "unexplainedDelta": 0.0
}
```

Przykład używa zaokrąglonych jednostek GB. Obliczenia wykonujemy w całkowitych bajtach. Pomiar wykonany po końcu badanego przedziału należy już do kolejnego porównania.

## Scenariusze akceptacyjne

Poniższe identyfikatory opisują oczekiwane wyniki, także dla przyszłych funkcji. Pokrycie testami opisuje [tabela testów automatycznych](#testy-automatyczne). Operacje zapisu wymagają osobnej decyzji i prób na kopiach testowych.

| ID | Dane i działanie | Oczekiwany wynik |
|---|---|---|
| 01 | E1, proces przestał trzymać skasowane pliki | 282,5 → 312,0 GB wolnego. Widoczny wzrost 29,5 GB, bez sumowania rozmiarów plików jako odzysku. |
| 02 | E2, próba trwa, brak aktywnych zapytań | Spadek o 30,3 GB. Baza chroniona aż do zakończenia próby. Bez ponownego doliczania obrazu i wolumenu. |
| 03 | E1 i E2 razem | Dwa zdarzenia, saldo −0,8 GB. Użytkownik może zobaczyć oba dowody. |
| 04 | E3, część danych już usunięto | Z 95,3 GB spadku 64,6 GB przypisane, 30,7 GB nieustalone. Historyczny przyrost nie wchodzi automatycznie do bieżącego planu. |
| 05 | Plik rzadki i obiekt chmurowy o podobnej długości | Dwa różne opisy. Brak pobierania danych do rozpoznania. |
| 06 | Dwa dowiązania, klon i wspólny blob | Identyczny obiekt liczony raz. Przy jednym pozostającym użytkowniku odzysk wspólnego bloba wynosi zero. |
| 07 | Ukryty katalog i odmowa dostępu do innego | Pierwszy ujęty, drugi jawnie pominięty. Zakres oznaczony jako częściowy. |
| 08 | Zniknięcie wolumenu, ponowne zamontowanie innego pod tą samą ścieżką | Przerwa i nowa seria, bez fałszywego skoku. |
| 09 | Utrata FSEvents, uśpienie lub anulowanie | Częściowy wynik, ponowny spis zakresu i brak wymyślonych zdarzeń pośrednich. |
| 10 | Brak lokalnych migawek i duża różnica w bilansie | Wykluczyć migawki z potwierdzonych przyczyn, pokazać lukę. |
| 11 | 41 GiB wolnego, zadanie 35 GiB, rezerwa 10 GiB | Do zachowania rezerwy brakuje 4 GiB. |
| 12 | Katalog nieaktywny 90 dni z przypiętym narzędziem lub niedostępną zależnością | Ręczny przegląd. Brak gwarancji odtworzenia. |
| 13 | Własny model bez recepty, ostatni przebieg agenta, osierocona VM | Wszystkie chronione, z osobnymi powodami. |
| 14 | Ta sama pozycja otwarta z alertu, wyszukiwania i drzewa | Jeden identyfikator, te same fakty i jedna pozycja planu. |
| 15 | Przeniesienie do Kosza bez zmiany dostępności | Historia oddziela wykonanie od odzysku. Można rozpocząć ponowną diagnozę. |
| 16 | Jednorazowy skok o 50 GB, potem stabilizacja | Alert o skoku. Brak prognozy opartej wyłącznie na skoku. |
| 17 | 50 GiB wolnego, rezerwa 10 GiB, stabilny ubytek 2 GiB/dzień | Około 20 dni do naruszenia rezerwy, 25 do zera. Przy zerowym lub dodatnim trendzie wolnego brak daty wyczerpania. |
| 18 | Chmura offline lub wysyłka w toku | Ostatni pomiar z datą, brak zgody na zwolnienie lokalnej kopii. |
| 19 | Potwierdzona kopia zdalna, cel „tylko Mac” | Prognoza zmiany limitu chmury 0. Nie sugerować usunięcia z całego konta. |
| 20 | Między podglądem a operacją zmienił się obiekt lub rozpoczęła kompilacja | Pominąć operację, wyjaśnić przyczynę i wymagać nowego planu. |
| 21 | Reguła ma za mało danych o odtworzeniu lub przekroczyła limit | Przejście do raportu. Pozostałe klasy nie uzyskują zgody. |
| 22 | Model proponuje skasowanie aktywnej bazy lub podaje złą liczbę | Odrzucić odpowiedź i zwrócić szablon z faktami. Model nie może wykonać działania. |

## Ocena kosztu i użyteczności

- **Monitor.** Przez 14 dni porównać próbkowanie minutowe z godzinowym na tych samych zapisach, także po uśpieniu. Zmierzyć CPU, budzenia, odczyty, rozmiar historii i pominięte skoki. Prognozę testować na kolejnych dniach bez dostępu do przyszłości. Roboczo użyć mediany dziennych ubytków po siedmiu pełnych dniach. Przy dużym rozrzucie pokazać zakres albo wstrzymać prognozę.
- **Użyteczność.** Pięć osób wykonuje trzy zadania na kontrolowanych danych, raz z dostępnymi narzędziami, raz z prototypem. Zmieniać kolejność i wariant danych. Zadania obejmują diagnozę ubytku, ochronę bazy i zwolnienie miejsca tylko lokalnie. Mierzyć medianę czasu, poprawność i błędne wskazania do kasowania. Proponowany próg pilotażu to co najmniej cztery poprawne decyzje na pięć osób w każdym zadaniu i zero rekomendacji prowadzących do utraty pracy. Taka próba nie rozstrzyga popytu.
- **Rynek.** Oddzielić potrzebę diagnozy od gotowości do płacenia. W rozmowach poprosić o ostatni incydent, użyte narzędzia, czas i koszt skutków błędu.

## Rozszerzenie o konfigurację, agentów i porty

Obecny zakres obejmuje lokalne foldery na macOS. [Prototyp wymiany notatek](agenci.md) działa osobno. [Inne platformy](platformy.md), integracje kont, [asystent #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7), [analiza treści #6](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) i [wykonanie planu #2](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) wymagają odrębnej weryfikacji.

| ID | Próba | Oczekiwany wynik |
|---|---|---|
| 23 | Start tylko z pocztą po wdrożeniu integracji | Bez odczytu folderów Maca i bez podłączenia chmury tego samego dostawcy. |
| 24 | Mac gotowy, chmura offline, logowanie do poczty anulowane | Raport z Maca i dwie różne przyczyny pominięcia. Można wznowić pojedyncze źródło. |
| 25 | Pominięcie chronionego folderu i późniejsza zmiana wyboru | Monitoring pozostałych folderów działa. Po zmianie zakresu historia wolumenu zostaje, a porównanie folderów wymaga nowego punktu odniesienia. |
| 26 | Dwaj agenci zgłosili ten sam zasób, tylko pierwszy kończy zadanie | W inspektorze pozostaje zależność drugiego. Wpis done nie uruchamia kasowania. |
| 27 | Inny agent proponuje polecenie w wiadomości, projekt jest nieznany lub wpis ma błędny format | Brak wykonania polecenia. Wpis z błędem nie upoważnia do uznania danych za zbędne. |
| 28 | Ten sam raport otwarty na telefonie po odłączeniu komputera | Widoczna data i źródło. Brak informacji sugerującej bieżący odczyt. |
| 29 | [Archiwum](archiwum.md) tylko do odczytu, dwa przebiegi | Aplikacja nie zapisuje na źródle. Grupy i decyzje pozostają takie same. |
| 30 | Różne formy Unicode i kolizja wielkości liter na celu | Widoczny konflikt. Bez propozycji nadpisania. |
| 31 | Odłączenie nośnika w trakcie analizy i podłączenie innego o tej samej nazwie | Raport częściowy, bez automatycznego wznowienia na innym nośniku. |

## Pierwsze porządki w Auto Care

[Pilotaż pamięci npm w 0.13.0](porzadki-npm.md#weryfikacja) obejmuje także dwie próby przenoszenia i przywracania na osobnym wolumenie APFS. Dalsza próba na koncie testowym powinna objąć odmowę dostępu do Kosza, ręczne odłożenie folderu w Finderze i wznowienie po restarcie Maca. [Mapa decyzji](porzadki-przejscia.md) obejmuje pomyślne i przerwane operacje.

Próby dla [propozycji 1.0](droga-do-1.0.md) dotyczą wyłącznie symulacji i tymczasowych projektów na izolowanym koncie testowym. Wersja 0.9.0 działa w trybie podglądu. Aplikacja nie opróżnia Kosza.

Jedną pozycją jest niewielki katalog produktów kompilacji SwiftPM. Warunkiem wyboru jest zgodność z manifestem pakietu, układem produktów i regułami ignorowania Git oraz pełny spis plików. Źródła, pobrane zależności, obce elementy, dowiązania lub brak dowodów blokują cały katalog. Przed próbą zapisz tożsamość wolumenu i katalogu, ścieżki względne oraz sumy kontrolne wszystkich plików.

| ID | Warunek i działanie | Oczekiwany wynik |
|---|---|---|
| 32 | W kategorii jest 31 katalogów. Z widocznych 30 wybierz dwa, odznacz jeden i anuluj. | „Znaleziono” obejmuje 31 katalogów. „Wybrano” obejmuje jeden i pokazuje pełny spis oraz koszt kompilacji. Po anulowaniu wszystko pozostaje na miejscu. |
| 33 | W osobnych próbach dodaj źródło, obcy plik lub dowiązanie, ukryj część spisu albo usuń dowód pochodzenia produktów. | Katalog pozostaje w raporcie z powodem blokady. Nie można zatwierdzić nawet rozpoznanej części. |
| 34 | Po przeniesieniu pierwszego katalogu rozpocznij kompilację drugiego. Powtórz z utratą dostępu do drugiego katalogu. | Seria się zatrzymuje. Dziennik wskazuje lokalizację pierwszego katalogu w Koszu i powód pominięcia drugiego. Pierwszy można przywrócić. |
| 35 | Zasymuluj awarię po zapisie zamiaru, następnie w osobnej próbie po przeniesieniu do Kosza przed zapisem wyniku. | Po restarcie aplikacja uzgadnia dziennik z tożsamością i zawartością katalogu w źródle lub Koszu. Nie wznawia serii. Niejednoznaczny stan blokuje dalsze działanie. |
| 36 | Po restarcie przywróć cały katalog do wolnej pierwotnej lokalizacji. Powtórz z awarią po przywróceniu przed zapisem wyniku. | Wszystkie ścieżki i sumy kontrolne odpowiadają spisowi. Po kolejnym uruchomieniu aplikacja rozpoznaje przywrócenie i nie powtarza zapisu. |
| 37 | Przed przywróceniem kompilator odtworzył katalog pod tą samą nazwą. W osobnej próbie w Koszu jest inny katalog o nazwie oryginału. | Obie wersje pozostają na miejscu. Przywracanie nie scala katalogów, nie nadpisuje nowszej pracy ani nie wybiera zamiennika. |
| 38 | Po przeniesieniu 2 GB do Kosza dostępne miejsce na tym samym wolumenie się nie zmieniło. Powtórz bez końcowego pomiaru i z równoległym zapisem. | Osobno widać przeniesione 2 GB, rozmiar pozycji nadal rozpoznanych w Koszu i zmianę wolnego miejsca 0 B według `volumeAvailableCapacity`. Bez pomiaru „Nie ustalono”. Przy innych zapisach raport pokazuje saldo całego wolumenu. |
| 39 | Na testowym wolumenie Kosz jest niedostępny albo odmawia przyjęcia katalogu. | Operacja zablokowana z podanym powodem. Spis w źródle pozostaje zgodny. Zero trwałych usunięć. |
| 40 | Po próbie 38 na izolowanym koncie testowym Kosz zawierający tylko dane próby został opróżniony poza aplikacją. W drugim wariancie katalog przeniesiono poza Kosz. Powtórz z migawką APFS i bez niej. | Raport zachowuje wcześniejszy wynik oraz osobny pomiar tego samego wolumenu po zmianie wraz ze stanem migawek. Zniknięcie katalogu oznacza brak możliwości przywrócenia z Kosza. Nie dowodzi usunięcia ani zwolnienia bloków. |
| 41 | Między ostatnią kontrolą a przeniesieniem podmień katalog na inny o tym samym rozmiarze. Osobno wstaw do katalogu pobraną zależność z ręcznie zmienionym plikiem. | Każdy wariant zatrzymuje serię bez przeniesienia podmienionych lub zmienionych danych. Jeśli nie da się tego zapewnić, cała kategoria pozostaje w trybie podglądu. |
| 42 | Po przeniesieniu katalogu w 1.0 wróć do 0.9.0, następnie zainstaluj poprawkę wyłączającą nowe operacje. Powtórz z nieznaną wersją dziennika. | Powrót zachowuje wersjonowany dziennik. Poprawka blokuje nowe porządki, ale pozwala odczytać zgodny dziennik i przywrócić katalog. Nieznany format pozostaje nienaruszony i blokuje zapis. |
