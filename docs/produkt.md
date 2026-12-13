# MyCleanMacTool · projekt produktu

[Start](../README.md) · [Plan funkcji i prac](droga-do-1.0.md) · [Pomiary](pomiary.md) · [Kryteria odbioru](plan.md)

## Zakres bieżącej aplikacji

MyCleanMacTool mierzy zajętość dysku i pokazuje, które katalogi zmieniły rozmiar. Przy pierwszym uruchomieniu otwiera **Dostępy**. Pomiary dysku i dostępnych folderów ruszają w tle. Dodatkowe zakresy można sprawdzić pojedynczo, pominąć albo włączyć później. Przycisk **Skanuj Maca** prowadzi do **Auto Care** z szacunkiem miejsca do odzyskania. W **Zajętości dysku** można sprawdzić historię zmian. W **Archiwum** można przygotować plan bez zmiany plików.

Z poziomu wyniku można otworzyć kategorię albo użyć **Największe foldery**. Lista łączy do 30 największych folderów z każdej kategorii. Gdy pomiar obejmuje więcej pozycji, panel wskazuje liczbę pokazanych i łączną liczbę folderów. Ponowienie pokazuje ostatni szacunek pod nazwą bieżącego katalogu. Automatyczny skan przy gotowym wyniku zostawia listę na ekranie. Nazwa folderu jest wtedy w górnym pasku. [Mapa przejść](przejscia.md) rozróżnia uruchomienie na żądanie i w tle.

W [Autostarcie](autostart.md) użytkownik może sprawdzić, co wywołuje zadanie w tle. Proponowaną nazwę da się zastąpić własną bez edycji konfiguracji systemu. Wyjaśnienie AI dotyczy tylko wybranego wpisu. Zawsze można wrócić do listy bez udostępniania danych.

## Kierunek rozwoju

Poniższe scenariusze opisują projekt kolejnych funkcji. [Stan wdrożenia](tematy.md) i [testy](plan.md) są prowadzone osobno. Miarą użyteczności jest czas od zauważenia przyrostu do trafnej decyzji. Uzasadnione pozostawienie pliku może być najlepszym wynikiem.

### Wybór źródeł

Pytanie **„Co chcesz sprawdzić?”** jest dostępne w ustawieniach skanu. Obecnie można wskazać Maca i dysk zewnętrzny. Dostępy obejmują lokalne kopie iCloud Drive i innych dostawców. Obsługa kont chmurowych i pocztowych pozostaje w planie. Po dodaniu integracji użytkownik powinien móc wybrać każde źródło niezależnie.

| Opcja | Objaśnienie w oknie | Co pojawia się po wybraniu |
|---|---|---|
| Ten Mac | Sprawdź wolne miejsce, duże pliki i dane projektów. | Cały dostępny zakres albo wybrane foldery. Lista pominięć i przycisk dodania kolejnego folderu. |
| Dysk zewnętrzny | Zobacz, co jest w archiwum, i zaplanuj nowy układ folderów. | Nośnik albo folder i [podgląd planu](archiwum.md). W pierwszej wersji tylko odczyt. |
| Chmury | Sprawdź, co zajmuje limit konta i co jest również na tym Macu. | Wybór usługi i konta. Oddzielny stan lokalnej kopii i dostępu do serwera. |
| Poczta | Znajdź duże załączniki i sprawdź, gdzie są ich kopie. | Rozróżnienie lokalnych załączników Mail i zdalnej skrzynki. Przed połączeniem widać zakres odczytu. |

**Dalej** otwiera ustawienia tylko zaznaczonych źródeł. **Pomiń na razie** otwiera pusty ekran Auto Care z akcją „Dodaj źródło”. Wybór chmury nie podłącza automatycznie poczty tej samej firmy. Wersja lokalna pokaże przy niegotowych integracjach „W planie” i nie poprosi o dane logowania.

1. **Ustaw zakres.** Na jednym ekranie każda wybrana usługa ma stan „Gotowe”, „Wymaga połączenia”, „Brak dostępu”, „Offline” albo „Pominięte”. Uzasadnienie dostępu pojawia się tuż przed odpowiednim oknem systemowym. Anulowanie jednego połączenia nie kasuje innych wyborów.
2. **Sprawdź gotowe źródła.** Podsumowanie podaje liczbę gotowych źródeł, pominięcia i informację „Pierwszy raport niczego nie usuwa”. Przy zerze gotowych źródeł oferujemy powrót lub pominięcie. Wyniki napływają oddzielnie. Pusty zakres, błąd i zero znalezionych pozycji mają inne komunikaty.
3. **Zobacz, co warto zrobić.** W pierwszym raporcie każde źródło ma własny limit, czas odczytu, pokrycie i jedną sugerowaną czynność. Dla dysku bez historii widać jeden punkt. Przycisk „Zmień źródła” pozwala wrócić do wyboru bez resetowania aplikacji.
4. **Dostosuj obserwację lub dodaj agenta.** Oddzielne zgody na historię, pracę w tle i udostępnienie projektu. Wyłączenie historii zatrzymuje zapisy. Usunięcie historii wymaga osobnego działania. [Agenci](agenci.md) dostają wybrane informacje o projekcie. Dostęp do poczty i kont wymaga osobnej decyzji.

**Przykład przerwanego startu.** Wybrano Maca, iCloud i pocztę. Mac gotowy, iCloud offline, autoryzacja skrzynki anulowana. Przycisk „Sprawdź Maca” uruchamia jeden odczyt. Raport zachowuje dwa pozostałe wiersze z akcjami „Ponów” i „Połącz później”. Nie wyświetla „0 GB” dla żadnego z nich.

## Nawigacja

Aktualny układ i [wariant z miejscami](nawigacja.md#nawigacja-według-miejsc) opisuje mapa nawigacji. Poniżej zachowujemy wcześniejszy wariant oparty na zadaniach jako materiał do porównania. Uwzględnia integrację kont i agentów.

Stały lewy pasek zawiera **Auto Care, Zmiany, Dysk, Autostart, Konta, Agentów, Plan i Historię**. U dołu są Reguły i Ustawienia. Górna belka zachowuje wolumen lub konto, zakres czasu, stan pomiaru i wyszukiwarkę. Środek służy do porównywania wyników. Po prawej otwiera się inspektor zaznaczonej pozycji. W wąskim oknie szczegół zajmuje miejsce listy, a powrót zachowuje filtr, sortowanie i zaznaczenie. Menu na pasku macOS pokazuje tylko zapas, ostatnią istotną zmianę, stan obserwacji i pauzę.

| Widok | Pytanie użytkownika | Zawartość i następna czynność |
|---|---|---|
| Auto Care | Czy zmieszczę dzisiejsze zadanie? | Wolne miejsce teraz, rezerwa, ostatnia zmiana i trzy główne przyczyny. Pole „Ile potrzebujesz?” prowadzi do symulacji. |
| Zmiany | Co stało się w nocy? | Wykres wolnego miejsca, pod nim zdarzenia z godziną, kierunkiem, procesem i pewnością. Zaznaczenie przedziału filtruje listę. Dostępny odpowiednik tabelaryczny. |
| Dysk | Co zajmuje miejsce? | Drzewo lub lista wg projektu, aplikacji i rodzaju danych. Kolumny rozmiaru, alokacji, przyrostu i możliwego odzysku. Osobna grupa dla niewyjaśnionych różnic. |
| Konta | Gdzie są kopie? | Mac, dostawca, kopia zapasowa, stan synchronizacji i data sprawdzenia. Rozmiar na serwerze ma własną jednostkę rozliczeniową. |
| Agenci | Kto potrzebuje tych danych? | Projekty, wiadomości, aktywne zadania, zgłoszone zależności i czas ostatniej aktualizacji. Link do powiązanej pozycji na dysku. |
| Plan | Co się zmieni, gdy wybiorę kilka pozycji? | Wspólny koszt zależności, skutki dla Maca i konta, czas odtworzenia, blokady, ryzyko oraz lista pozycji pominiętych. Najpierw symulacja, potem [próba lokalna z potwierdzeniem](droga-do-1.0.md). |
| Historia | Czy miejsce wróciło? | Ostatni pomiar przed i po, równoległe zmiany, oczekiwany przedział, różnica i ewentualny nawrót. Link do źródłowego zdarzenia. |
| Reguły | Jak uniknąć powtórki? | Progi, wyciszenia z terminem, ochrona aktywnych projektów i symulacja retencji z listą wyjątków. |
| Ustawienia | Co aplikacja widzi i przechowuje? | Zakresy i powody dostępu, odłączenie konta, częstotliwość, budżet pracy, retencja, model lokalny, eksport i usunięcie danych aplikacji. |

**Inspektor.** Nagłówek podaje obiekt, właściciela i datę ustalenia. Kolejno pokazujemy efekt dla wolumenu, wiarygodność, dowód, używające projekty, koszt odtworzenia i okno odzysku. Akcje „Pokaż w Finderze”, „Obserwuj” i „Wyklucz” są niezależne od decyzji o usunięciu. Gdy plan jest zablokowany, użytkownik widzi przyczynę i warunek ponownej oceny. Liczby otwierają pomiar źródłowy, także z klawiatury. Kolorowi towarzyszą znak, tekst i jednostka.

## Cztery ścieżki do przetestowania

### 1. Nocny spadek o 95,3 GB

Auto Care pokazuje „Od wieczora ubyło 95,3 GB. Umiemy wyjaśnić 64,6 GB”. Kliknięcie pozostałych 30,7 GB otwiera przedział z niepełnymi pomiarami i proponuje włączenie obserwacji wybranych folderów. Brak przypisania zostaje widoczny po odfiltrowaniu znanych zdarzeń. Wykres nie rozkłada brakującej wartości proporcjonalnie między aplikacje.

### 2. Usunąłem plik, ale nadal nie mam miejsca

Historia porównuje dostępność na tym samym wolumenie. Jeśli plik pozostaje otwarty, inspektor wyjaśnia, która aplikacja utrzymuje uchwyt i jak ustalono powiązanie. Prosi o zapisanie pracy i pozwala powtórzyć pomiar po samodzielnym zamknięciu programu. Gdy uchwyt zniknął i wróciło 29,5 GB, raport pokazuje obie obserwacje. Przy równoczesnym wzroście bazy wyświetla osobny wpis. Nie proponuje przymusowego zamykania procesów.

### 3. Potrzebuję 35 GiB na odtworzenie bazy

Przy 41 GiB wolnego i zadanej rezerwie 10 GiB brakuje 4 GiB do zachowania zapasu. Użytkownik filtruje pozycje możliwe do odtworzenia. Obraz Dockera i baza w nim są jednym łańcuchem zależności. Wybór obu nie zwiększa sumy. Kopia bazy z aktywnego eksperymentu pozostaje chroniona nawet przy zerowej liczbie zapytań. Plan pokazuje wynik dla wiarygodnego minimum i oddzielnie potencjalny dodatkowy zysk.

### 4. Chcę zwolnić miejsce tylko na Macu

W Kontach wybór celu „Mac” pokazuje pliki pobrane lokalnie z potwierdzoną kopią zdalną. Dla przykładowego pliku 6 GB chmura pozostaje bez zmian, a lokalnie do odzyskania jest najwyżej potwierdzona alokacja. Jeśli wysyłka trwa, dostępna jest tylko ponowna weryfikacja. Przy celu „konto” interfejs wymienia urządzenia objęte synchronizacją, politykę kosza i ewentualne braki informacji. Usuwanie zdalne pozostaje poza pierwszym wdrożeniem.

## Decyzje wynikające z porównania

| Założenie historyczne | Co zmienia obserwacja | Proponowany test przewagi |
|---|---|---|
| Samo wsparcie iCloud wyróżni produkt | [MacPaw obsługuje cztery chmury](https://macpaw.com/support/cleanmymac/knowledgebase/cloud-cleanup-start). | Czy użytkownik przed wykonaniem poprawnie przewidzi zmianę obu limitów i rozpozna jedyną kopię? |
| Cleaner nie zna danych agentów | [Istnieje przegląd modeli i cache](https://cms-static.macpaw.com/support/cleanmymac/knowledgebase/ai-clutter). | Czy wykryjemy wspólny blob, użycie modelu w projekcie i własny wariant bez recepty odtworzenia? |
| Czas oszczędzony wystarczy jako wyróżnik | W badanym wydaniu aplikacji referencyjnej zakładka „Moja aktywność” pokazuje skumulowany czas. | Zmierzyć rzeczywisty czas do trafnej decyzji na tych samych zadaniach. |
| Wystarczy widok zużycia | [Menu już sygnalizuje niski zapas](https://macpaw.com/support/cleanmymac/knowledgebase/available-disk-space). | Czy alert nazwie przyczynę wzrostu, odróżni skok od trendu i poda wystarczająco wczesny termin? |

**Zakres odłożony poza MVP.** Antywirus, obsługa kart przeglądarki, optymalizacja RAM i aktualizator mają inne kryteria sukcesu. Pierwsza wersja skupia się na rozliczeniu dysku. Docelową listę funkcji, także odłożonych, opisuje [plan rozwoju produktu](platformy.md).
