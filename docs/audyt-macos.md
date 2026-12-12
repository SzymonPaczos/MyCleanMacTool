# Od pierwszego uruchomienia do wyniku na Macu

**Zadanie użytkownika** — „Znajdź największy folder z danymi, które można odtworzyć. Powiedz, co trzeba będzie pobrać lub zbudować od nowa”.

Audyt kodu MyCleanMacTool 0.6.0 z rewizji `723badc` i [mapy przejść](przejscia.md) z 12 grudnia 2026 r. Bez uruchamiania interfejsu. W modelu wystarcza jedno polecenie od pierwszego startu do wyniku trwającego skanu i kolejne do rankingu folderów. Przy gotowym wyniku zostaje tylko drugie. Poniżej oddzielamy obserwacje z kodu od proponowanych zmian. Wytyczne Apple są punktem odniesienia dla projektu.

## Priorytety Auto Care

| Priorytet | Co wynika z kodu 0.6.0 | Proponowana zmiana i punkt odniesienia w Apple HIG |
|---|---|---|
| 1. Trwający skan | W [Dostępach](../Sources/MyCleanMacTool/AccessScreen.swift) można przejść do Auto Care albo kliknąć „Skanuj Maca”. Przy aktywnym skanie drugie polecenie [dołącza do tego samego zadania](../Sources/MyCleanMacTool/Monitor.swift). „Anuluj” wędruje z dołu okna do górnego paska, a po dołączeniu do głównego przycisku. | Gdy skan już trwa, wyróżnić „Pokaż trwający skan”. Utrzymać anulowanie w stałym miejscu obok stanu zadania. Przy nieznanej liczbie plików zostawić wskaźnik bez procentów. [Postęp](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) · [Przyciski](https://developer.apple.com/design/human-interface-guidelines/buttons) |
| 2. Wiarygodność wyniku | [Wynik częściowy](../Sources/MyCleanMacTool/Recovery.swift) może wynikać z braku dostępu, innego wolumenu lub nakładania się folderów. [Ekran wyniku](../Sources/MyCleanMacTool/RecoveryScreen.swift) proponuje w każdym przypadku „Sprawdź dostępy”. | Przy liczbie pokazać zakres oraz znany powód pominięcia. Dla odmowy zaoferować „Sprawdź dostępy”, dla zagnieżdżonych folderów „Zmień foldery”. Przy nieznanej przyczynie pozostać przy „Wynik częściowy”. [Przyciski](https://developer.apple.com/design/human-interface-guidelines/buttons) |
| 3. Decyzja o folderze | [Panel](../Sources/MyCleanMacTool/AutoCareInspector.swift) wyjaśnia koszt odtworzenia danych tylko po otwarciu jednej kategorii. Z rankingu trzeba wrócić i otworzyć kategorię osobno. | Dodać przy pozycji rankingu rozwijane „Co trzeba będzie odtworzyć?” z istniejącym opisem kategorii. Zachować widoczny skrót do Findera. [Przyciski](https://developer.apple.com/design/human-interface-guidelines/buttons) |
| 4. Powrót klawiaturą | [Okno](../Sources/MyCleanMacTool/App.swift) ukrywa treść pod panelem przed VoiceOver. Esc zamyka podgląd, ale kod nie wskazuje, dokąd ma wrócić fokus. To wymaga próby na Macu. | Po otwarciu klawiaturą sprawdzić dostęp do zamknięcia i wierszy. Po Esc przywracać fokus na przycisku wywołującym, jeśli nadal istnieje. Odświeżenie w tle powinno zachować miejsce użytkownika. [Fokus i zaznaczenie](https://developer.apple.com/design/human-interface-guidelines/focus-and-selection) |
| 5. Mniejsze okno | [Układ](../Sources/MyCleanMacTool/App.swift) ma minimum 1050 × 660 pkt, stały panel boczny 236 pkt i własny górny pasek. Lista zakładek nie przewija się. Kolejna zakładka zmniejszy zapas wysokości. | Umożliwić przewijanie lub zwijanie panelu bocznego. Sprawdzić systemowy pasek narzędzi z tytułem widoku i stałym miejscem dla stanu skanu. [Okna](https://developer.apple.com/design/human-interface-guidelines/windows) · [Paski narzędzi](https://developer.apple.com/design/human-interface-guidelines/toolbars) · [Panele boczne](https://developer.apple.com/design/human-interface-guidelines/sidebars) |

## Zmiany w 0.7.0

W [wersji 0.7.0](https://github.com/SzymonPaczos/MyCleanMacTool/commit/72b4c65) przewodnik proponuje pokazanie trwającego skanu. Auto Care pokazuje znane powody częściowego wyniku i skutki usunięcia przy pozycjach rankingu. Po zamknięciu panelu kod przywraca fokus na dostępnej akcji źródłowej. Pasek boczny można zwinąć przez ⌃⌘S. [Testy](../tests/MyCleanMacToolTests/AutoCareUXTests.swift) obejmują część tych zachowań. Do sprawdzenia z użytkownikami pozostają rozpoznawalność akcji, stałe położenie anulowania i przejście całej ścieżki z VoiceOver.

## Autostart w 0.7.0

**Zapytaj AI** pokazuje identyfikator, nazwę programu i typ wyzwalacza jednego zadania. Użytkownik może zamknąć okno przed wysyłką. [Opis działania](autostart.md) rozdziela lokalną propozycję, własną nazwę i odpowiedź modelu. Żadna z tych opcji nie zmienia zadania systemowego. [Apple HIG o generatywnej AI](https://developer.apple.com/design/human-interface-guidelines/generative-ai)

**Ryzyko błędnej interpretacji.** Nazwa programu może wskazywać tylko narzędzie pośredniczące w uruchomieniu zadania. Podgląd obejmuje trzy pola wpisu, bez treści skryptu i potwierdzonego wydawcy. Model może się pomylić. W teście zadaj pytanie „Skąd wiadomo, do kogo należy ten wpis?”. Sprawdź, czy osoba testująca potrafi wskazać granicę między informacją z pliku i przypuszczeniem modelu.

## Jak sprawdzić poprawki

1. Na danych testowych otworzyć okno 1050 × 660 pkt. Podać zadanie z początku audytu bez nazw przycisków. Powtórzyć przy pierwszym starcie, z gotowym wynikiem i podczas skanu w tle. Zapisać pierwszą akcję, liczbę powrotów i odpowiedź o koszcie odtworzenia.
2. Przerwać skan i ponowić go. Sprawdzić osobno pusty wynik, odmowę odczytu, pokrywające się foldery oraz błąd po udanym pomiarze. Użytkownik powinien rozpoznać poprzedni szacunek i odróżnić brak danych od 0 B.
3. Przejść od skanu przez ranking i z powrotem klawiaturą oraz z VoiceOver. Sprawdzić miejsce fokusu po Esc i po odświeżeniu. Przy minimalnym rozmiarze wszystkie zakładki muszą pozostać osiągalne.
4. W Autostarcie użyć dwóch fikcyjnych wpisów i zastępczego modelu rejestrującego żądania. Sprawdzić zachowanie aliasu po restarcie i powrót do oryginału. Po anulowaniu liczba żądań ma wynosić zero. Po potwierdzeniu jedno żądanie musi zawierać tylko te dane wpisu, które pokazano w podglądzie.
