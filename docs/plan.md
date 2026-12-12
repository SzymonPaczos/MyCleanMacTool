# Plan pierwszej wersji i testy odbioru

[Start](../README.md) · [Produkt](produkt.md) · [Zasady pomiarów](pomiary.md)

Pierwsza wersja testowa 0.1.0 łączy część etapów 1 i 2 w jednym procesie SwiftUI ze skanerem Swift i bazą SQLite. [Instrukcja uruchomienia i aktualny zakres](../README.md#jak-uruchomić) opisuje działające funkcje. Poniższe scenariusze są planem dalszych prac i odbioru.

## Kolejność prac

| Etap | Co powstaje | Warunek przejścia |
|---|---|---|
| 0 · odtwarzanie przypadków | Czytnik zapisanych próbek, wynik zdarzeń i tekst bez modelu. Najpierw E1–E3 z poniższych scenariuszy. | Pełna zgodność bilansów, blokad i niepewności z testami 01–04. |
| 1 · pomiar lokalny | Mały proces Swift, lokalne SQLite, odczyt wolumenu i wybranych folderów. Dwie wersje pomiaru porównane na tym samym zakresie. | Testy 05–10. Znamy koszt działania po uśpieniu, podczas kompilacji i bez obciążenia. |
| 2 · MVP | SwiftUI, Przegląd, Zmiany, Dysk, inspektor, symulacja planu i Historia. Podgląd archiwum zewnętrznego. Adaptery narzędzi programistycznych i AI rozwijane stopniowo. | Testy 11–15, 29–31 i eksperyment użyteczności. Brak operacji usuwania. |
| 3 · monitoring i konta | Prognozy po zebraniu danych, podgląd lokalnych kopii iCloud i próba Proton na koncie testowym. Osobny raport pokrycia. | Testy 16–19. Dla każdej integracji znany zakres, koszt odczytu, zachowanie offline i metoda odłączenia. |
| 4 · osobna decyzja o zapisie | Podgląd reguł, jedna odtwarzalna klasa, dziennik i weryfikacja. Opcjonalny model lokalny. | Testy 20–22. Próby na kopiach testowych. Żadna funkcja zapisu nie wynika z samego ukończenia MVP. |

**Wybór technologii do sprawdzenia.** Rozważamy SwiftUI i osobny skaner Rust. Zacząć od jednego modułu Swift z protokołem źródła pomiarów. Porównać czas, pamięć i liczbę odczytów na katalogu z wieloma małymi plikami oraz na dużym obrazie rzadkim. Wyodrębnić silnik Rust, gdy wynik albo konkretna potrzeba przenośności uzasadni koszt drugiego procesu. Dane historyczne zostają lokalnie. Baza powinna umieć usunąć ścieżki wybranego projektu bez usuwania pozostałych pomiarów.

## Zadanie do implementacji w module wyjaśniania zmian

Na danych testowych przygotować funkcję przyjmującą zbiór obserwacji i przedział czasu. Zwraca osobne zdarzenia, zmianę netto, niewyjaśnioną część, identyfikatory źródeł i decyzję dla każdego obiektu. Przygotować syntetyczne dane wejściowe i osobne oczekiwane wyniki dla E1–E3. Odtworzenie nie wymaga Dockera, uprawnień systemowych, sieci ani Ollamy. Przykład wyjścia dla 13:00–13:22 poniżej.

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

Dane są zaokrąglonymi liczbami z eksperymentu. Produkcyjny format używa całkowitych bajtów. W przypadku późniejszego pomiaru stanu o 13:40 dochodzi osobna różnica. Nie wolno zastąpić nim końca przedziału 13:22.

## Scenariusze akceptacyjne

To specyfikacja dla przyszłej aplikacji. Testy nie stanowią wyniku pomiarów gotowego programu.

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

## Jak zweryfikować przewagę

- **Monitor.** Przez 14 dni porównać próbkowanie minutowe z godzinowym na tych samych zapisach, także po uśpieniu. Zmierzyć CPU, budzenia, odczyty, rozmiar historii i pominięte skoki. Prognozę testować na kolejnych dniach bez dostępu do przyszłości. Roboczo użyć mediany dziennych ubytków po siedmiu pełnych dniach. Przy dużym rozrzucie pokazać zakres albo wstrzymać prognozę.
- **Użyteczność.** Pięć osób wykonuje trzy zadania na kontrolowanych danych, raz z dostępnymi narzędziami, raz z prototypem. Zmieniać kolejność i wariant danych. Zadania obejmują diagnozę ubytku, ochronę bazy i zwolnienie miejsca tylko lokalnie. Mierzyć medianę czasu, poprawność i błędne wskazania do kasowania. Proponowany próg pilotażu to co najmniej cztery poprawne decyzje na pięć osób w każdym zadaniu i zero rekomendacji prowadzących do utraty pracy. Taka próba nie rozstrzyga popytu.
- **Rynek.** Oddzielić potrzebę diagnozy od gotowości do płacenia. W rozmowach poprosić o ostatni incydent, użyte narzędzia, czas i koszt skutków błędu.

## Rozszerzenie o konfigurację, agentów i porty

Pierwsze wejście i panel projektu planujemy w etapie 2. Dopóki konto nie ma działającego adaptera, interfejs oznacza je jako planowane. [Wymiana plików przez skill](agenci.md) działa jako niezależny prototyp. Po etapie 2 proponujemy krótką próbę odczytu na Windowsie przed wyborem wspólnego silnika. [Dalszy zakres](platformy.md) obejmuje wszystkie dziesięć sekcji produktu referencyjnego.

| ID | Próba | Oczekiwany wynik |
|---|---|---|
| 23 | Start tylko z pocztą po wdrożeniu integracji | Bez odczytu folderów Maca i bez podłączenia chmury tego samego dostawcy. |
| 24 | Mac gotowy, chmura offline, logowanie do poczty anulowane | Raport z Maca i dwie różne przyczyny pominięcia. Można wznowić pojedyncze źródło. |
| 25 | Pominięcie konfiguracji i późniejsza zmiana wyboru | Bez skanu i monitora do chwili wyboru, potem bez resetowania pozostałych ustawień. |
| 26 | Dwaj agenci zgłosili ten sam zasób, tylko pierwszy kończy zadanie | W inspektorze pozostaje zależność drugiego. Wpis done nie uruchamia kasowania. |
| 27 | Inny agent proponuje polecenie w wiadomości, projekt jest nieznany lub wpis ma błędny format | Brak wykonania polecenia. Wpis z błędem nie upoważnia do uznania danych za zbędne. |
| 28 | Ten sam raport otwarty na telefonie po odłączeniu komputera | Widoczna data i źródło. Brak informacji sugerującej bieżący odczyt. |
| 29 | [Archiwum](archiwum.md) tylko do odczytu, dwa przebiegi | Aplikacja nie zapisuje na źródle. Grupy i decyzje pozostają takie same. |
| 30 | Różne formy Unicode i kolizja wielkości liter na celu | Widoczny konflikt. Bez propozycji nadpisania. |
| 31 | Odłączenie nośnika w trakcie analizy i podłączenie innego o tej samej nazwie | Raport częściowy, bez automatycznego wznowienia na innym nośniku. |
