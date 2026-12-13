# Projekt nawigacji MyCleanMacTool na Macu

**Pierwsze zadanie do sprawdzenia** — „Znajdź największy folder z danymi, które można odtworzyć. Powiedz, co trzeba będzie pobrać lub zbudować od nowa”.

Punktem odniesienia jest kod 0.7.0 z rewizji `bae4a0b`, [porównanie ścieżek skanu](przejscia.md), [mapa Autostartu](autostart-przejscia.md) i [porównanie narzędzi](konkurencja.md). W [wersji 0.8.0](https://github.com/SzymonPaczos/MyCleanMacTool/commit/326d951) wdrożono pierwszą część projektu. Wnioski opierają się na przeglądzie kodu, testach i widokach SwiftUI z fikcyjnymi danymi. Pozostaje sprawdzić je z użytkownikami.

## Wdrożenie 0.9.0

Dziewięć pozostałych zakładek i wybór źródeł korzystają z układu i stylu Auto Care. Zachowaliśmy dziesięć miejsc w pasku bocznym. Każde ma też polecenie w menu Widok. Zadania mają własne przyciski, a pasek u góry pozwala przejść do trwającej pracy lub ją anulować. Ustawienia są dostępne przez ⌘, w głównym oknie. [Mapa nawigacji](nawigacja.md) pokazuje dostępne dziś przejścia.

## Wariant do porównania z obecną nawigacją

[Pasek boczny](../Sources/MyCleanMacTool/App.swift) grupuje zakładki w sekcje Dysk, Narzędzia i System. Zajętość w stopce prowadzi do historii. Pytanie „Dlaczego dysk znowu jest zajęty niemal w całości?” prowadzi do trzech miejsc z pokrewnymi danymi. Przed ich połączeniem warto przetestować wariant z siedmioma miejscami w pasku i osobnym oknem ustawień.

| Stała sekcja | Kolejność i przeznaczenie |
|---|---|
| Dysk | **Auto Care** — ile można odzyskać. **Zajętość dysku** — co się zmieniło. **Foldery** — co zajmuje miejsce w wybranym katalogu. **Projekty** — ile ważą zależności i narzędzia. |
| Narzędzia | **Archiwum** — przygotowanie planu porządkowania. **Autostart** — rozpoznanie wpisów w tle. |
| Dostęp do danych | **Dostępy** — sprawdzenie uprawnień, włączenie lub pominięcie zakresu. |

W **Zajętości dysku** przełączaj **Zmiany**, **Historię** i **Diagnostykę** przy wspólnym wyborze okresu. Powrót zachowuje zakres i wybrane wahanie. **Ustawienia** otwieraj z menu aplikacji przez **⌘,** i bezpośrednio z komunikatu o źródłach. Zachowaj **⌃⌘S** do zwijania paska. W menu Widok udostępnij te same miejsca, również przy zwiniętym pasku.

W obu wariantach nazwa działania powinna dotyczyć bieżącego zadania. Sprawdź, czy przy trwającym skanie widać jego nazwę i jedno „Anuluj”, także po zmianie widoku.

## Etap 1 · Auto Care

[Auto Care](../Sources/MyCleanMacTool/RecoveryScreen.swift) pokazuje przed skanem jedno główne polecenie. [Podgląd](../Sources/MyCleanMacTool/AutoCareGraphic.swift) wskazuje bieżący katalog. Na wyniku widać szacunek i kategorie według rozmiaru z kosztem odtworzenia danych. Pełne ścieżki pozostają w [inspektorze](../Sources/MyCleanMacTool/AutoCareInspector.swift). Akcja „Największe foldery” zastąpiła „Pokaż wszystkie”, ponieważ [skaner](../Sources/MyCleanMacTool/Recovery.swift) zapisuje do 30 największych folderów na kategorię. Suma dotyczy całego wyniku.

**Ruch i dostępność.** Animacja sygnalizuje trwający odczyt. Liczba pozostałych plików jest nieznana. Ustawienie systemowe „Ogranicz ruch” zatrzymuje animację bez ukrywania nazwy folderu. Skaner przekazuje ostatnią nazwę najwyżej raz na 400 ms. Nie tworzy z tych komunikatów dodatkowej historii. [Wskaźniki postępu Apple](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) · [Ruch](https://developer.apple.com/design/human-interface-guidelines/motion)

| Stan | Co widzi użytkownik i co może zrobić |
|---|---|
| Pierwszy start | W Dostępach krótka informacja o trwającym pomiarze dostępnej części katalogu domowego. „Pokaż trwający skan” prowadzi do Auto Care bez drugiego zadania. Można pominąć chronione foldery. |
| Brak pomiaru | „Skanuj Maca” bez pustej wartości liczbowej. Jeśli brak źródeł, „Wybierz foldery” prowadzi do ustawień. |
| Trwa odczyt | W pełnym podglądzie „Przeglądany katalog” i „Anuluj” na dole okna. Esc także przerywa skan. Przy ponowieniu poprzedni wynik zachowuje datę i oznaczenie. |
| Wynik pełny lub częściowy | Od największej kategorii do szczegółów i Findera. Przy brakach podaj przyczynę. Odmowa prowadzi do Dostępów, konflikt folderów do Ustawień. Nieznaną przyczynę oznacz jako nieustaloną. |
| Zero lub brak odczytu | „0 B” tylko po skutecznym pomiarze bez trafień w sprawdzonym zakresie. Przy braku odczytu pokaż błąd oraz możliwy następny krok. |
| Anulowanie lub błąd | Zachowaj ostatni poprawny szacunek z datą, jeśli jest dostępny. „Skanuj Maca” uruchamia jedną próbę. |

**Próba odbiorowa.** W oknie 1050 × 660 pkt przed przewinięciem powinny być dostępne wynik lub status, właściwa akcja i przy gotowym wyniku wejście do rankingu. Zachowaj koszt z mapy odniesienia. Od ręcznego skanu do szczegółów wystarczą dwa polecenia, do Findera trzy. Od gotowego wyniku do rankingu jedno. Przy skanie w tle widocznym w Auto Care wynik pojawia się bez dodatkowej akcji. Sprawdź również 31 folderów w jednej kategorii, Esc i powrót fokusu do wybranego wiersza. Jeśli po odświeżeniu wiersz zniknął, przenieś fokus na nagłówek wyniku.

## Scenariusze do weryfikacji

Numery etapów i proponowane nazwy pochodzą z pierwotnego projektu. Tabela zawiera również pomysły do sprawdzenia po wersji 0.9.0.

| Etap i obecny widok | Hierarchia i działania | Próba na danych testowych |
|---|---|---|
| 2 · [Dostępy](../Sources/MyCleanMacTool/AccessScreen.swift) | Najpierw dostępne, pominięte i wymagające decyzji zakresy. Po wyborze folderu pokaż cel, stan i „Sprawdź i włącz” lub „Ponów test”. Zwiń historię zdarzeń. PhotoKit, pełny dostęp i wolumen pozostają osobnymi decyzjami. | Pomiń Pobrane, odmów dostępu do Biurka, wróć z ustawień systemu. Sprawdź jeden ponowny test i działanie pozostałych pomiarów. |
| 2 · [Wybór źródeł i Ustawienia](../Sources/MyCleanMacTool/Setup.swift) | Połącz ponowny wybór źródeł z ustawieniami folderów i harmonogramu. Wyjaśnij utratę porównywalności przed zmianą zakresu. Ukryj nieaktywne opcje chmury i poczty. Czyszczenie historii oddziel i zachowaj potwierdzenie. | Dodaj podfolder wybranego katalogu. Sprawdź wyjaśnienie konfliktu, odwołanie zmiany i zachowanie historii dysku. |
| 3 · [Zajętość dysku → Zmiany](../Sources/MyCleanMacTool/Dashboard.swift) | Bieżąca zajętość, zakres zmian, wykres i wybór wahania. Poniżej bilans i zmiany folderów. Przenieś tabelę do Historii. Z wybranej zmiany przejdź do folderu lub projektu. | Odtwórz wzrost i spadek między skanami. Jeśli brakuje choć jednego z dwóch odczytów folderów, pokaż tylko zmianę dysku. |
| 3 · [Monitoring → Historia](../Sources/MyCleanMacTool/Screens.swift) | Stan rejestrowania, „Wstrzymaj” lub „Wznów”, „Zmierz teraz”, następnie tabela próbek. Usuń drugi wykres. Szczegóły pamięci wymiany pokazuj na żądanie. | Wstrzymaj pomiar i wznów po przerwie. Sprawdź lukę zamiast wyliczonego skoku oraz stan pustej historii. |
| 3 · [Diagnostyka](../Sources/MyCleanMacTool/Screens.swift) | Najpierw niewyjaśniona różnica i pominięcia dla wybranego przedziału. Oddziel bieżące miary macOS od danych historycznych. Zwiń szczegóły APFS i [daty migawek](pomiary.md). | Zmień zakres między odczytami. Bez wspólnego zakresu nie podawaj reszty bilansu. Dat migawek nie przeliczaj na bajty. |
| 4 · [Eksplorator folderów → Foldery](../Sources/MyCleanMacTool/Screens.swift) | Ścieżka, „Wstecz”, rozmiar i 100 największych pozycji. Filtr dotyczy tej listy. Szczegóły pominięć rozwiń na żądanie. Plik otwieraj w Finderze, folder w eksploratorze. | Wejdź dwa poziomy głębiej i wróć do poprzedniego zaznaczenia. Rozróżnij pusty folder, filtr bez trafień i odmowę. |
| 4 · [Projekty](../Sources/MyCleanMacTool/DevScreen.swift) | Zmiana od poprzedniego skanu i rozmiar według narzędzia. Rozwiń ścieżki i przejdź do Findera. Statystyki silnika Docker oddziel od obrazu maszyny. | Worktree zawiera node_modules. Sprawdź, czy nie pojawia się łączna suma. Niedostępny Docker pozostawia widoczne dane z dysku. |
| 5 · [Archiwum](../Sources/MyCleanMacTool/ArchiveScreen.swift) | Źródło i czas odczytu, proponowane ścieżki, wyjątki, zakres zaznaczenia i eksport JSON. Zwiń pojemność wolumenu. Nazwij wybór całego planu również przy aktywnym filtrze. | Sprawdź parę zdjęcie i XMP, konflikt nazw oraz odłączenie dysku. Odróżnij eksport [planu](archiwum.md) od kopiowania. |
| 5 · [Autostart](autostart.md) | Zachowaj wyszukiwanie i szczegóły obok listy. Najpierw oryginalny identyfikator, źródło i harmonogram, dalej lokalna nazwa. Opcje modelu pozostają w podglądzie po „Zapytaj AI”. | Sprawdź pustą listę i brak trafień. Skopiuj pytanie, anuluj, sprawdź zachowany filtr i zero żądań do modelu. |
| 5 · [Pasek menu](../Sources/MyCleanMacTool/App.swift) | Zajętość, czas ostatniej próbki, stan monitorowania i polecenia pomiaru. Szczegóły otwieraj na żądanie w głównym oknie. Rozróżnij zamknięcie okna, pauzę i zakończenie aplikacji. | Zamknij okno podczas skanu i odczekaj do końca pomiaru. Sprawdź brak przejęcia fokusu i wznowienie z menu. |

## Jak ocenić nawigację

Przed zmianą nazw porównaj obecną i proponowaną listę nazw bez widoku zawartości. Poproś o znalezienie przyczyny wczorajszego skoku, ustawienie częstotliwości skanów oraz sprawdzenie rozmiaru zależności projektu. Zapisz pierwszy wybór, cofnięcia i poprawność odpowiedzi. Jeśli badani nie znajdują Historii, sprawdź wariant z bezpośrednim odnośnikiem z paska.

Po każdym etapie powtórz zadanie z początku dokumentu myszą, samą klawiaturą i z VoiceOver. Sprawdź Tab, strzałki, Return, Esc i przywrócenie fokusu. Zachowaj historyczne mapy jako punkt odniesienia, dopisz nowe ścieżki po wdrożeniu. [Testy układu](../tests/MyCleanMacToolTests/LayoutTests.swift) oraz [testy generatora](../tests/test_ux_flows.py) uzupełniają próby z ludźmi.
