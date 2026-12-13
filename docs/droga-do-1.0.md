# Plan produktu i prac na macOS

[Stan prac](tematy.md) · [Porównanie z CleanMyMac](porownanie-cleanmymac.md) · [Kryteria i próby](plan.md) · [Zgłoszenia](https://github.com/SzymonPaczos/MyCleanMacTool/issues)

**Cel 1.0.** Wyjaśnić zmianę zajętości na Macu programisty, pozwolić odłożyć do Kosza sprawdzone produkty kompilacji i zmierzyć efekt. Użytkownik może je przywrócić, dopóki są dostępne. Nie obiecujemy natychmiastowego odzysku miejsca. Główny przebieg działa lokalnie, bez konta i bez AI.

**Punkt wyjścia.** W 0.9.0 działają skan, szacunek, historia, diagnostyka projektów, podgląd autostartu i eksport planu archiwum. Aplikacja nie zmienia skanowanych plików. Przyjęty wygląd Auto Care i pozostałych ekranów zachowujemy. Poniższe prace są planem. Wariant menu i pierwsza kategoria do porządkowania wymagają sprawdzenia.

**Postęp po 0.9.0.** W wersji 0.10.0 testujemy [oba układy nawigacji](nawigacja.md) w aplikacji. Etap 1A czeka na porównanie z użytkownikami. Część techniczną 1B udostępniliśmy wcześniej, żeby można było sprawdzić przejścia bezpośrednio w SwiftUI. Decyzja o docelowym układzie pozostaje otwarta.

**Pierwsza operacja w 0.13.0.** [Pamięć npm](porzadki-npm.md) pozwala sprawdzić zawartość każdego pliku na podstawie SHA-512. Pilotaż obejmuje ręczny wybór, potwierdzenie, przeniesienie do Kosza, bilans i cofnięcie. SwiftPM pozostaje w podglądzie po próbie, w której reguła oparta na nazwie zakwalifikowała też ręcznie dodane pliki. Kryteria wydania 1.0 pozostają otwarte.

**Od czego zaczynamy.** Na izolowanym koncie porównać wolne miejsce przed operacją, po przeniesieniu i po późniejszej zmianie zawartości Kosza poza aplikacją. Równolegle sprawdzić, czy da się bezpiecznie rozpoznać choć jeden katalog produktów. Jeżeli któryś eksperyment podważy założenia, zmienić zakres przed rozwijaniem interfejsu operacji.

## Jak powinien wyglądać jeden pełny przebieg

1. **Start.** Przy pierwszym uruchomieniu Dostępy pokazują zakres. Monitor już mierzy dostępne foldery. Można pominąć chronione miejsca. Kolejne uruchomienia prowadzą do Auto Care. Jeden przycisk rozpoczyna skan lub pokazuje już trwający pomiar. Widać aktualny folder, postęp i anulowanie.
2. **Wyjaśnienie.** Na przykładowym dysku od wczoraj ubyło 12 GB. Porównywalne skany pokazują wzrost folderów o 8 GB. Użytkownik widzi też 4 GB niewyjaśnionej różnicy. Jeśli zmienił się zakres, zamiast różnicy widzi powód braku porównania. Projekty pomagają rozpoznać zależności, kompilacje i obrazy maszyn.
3. **Wybór.** Z szacowanych 5 GB użytkownik wybiera dwa katalogi produktów kompilacji o łącznej alokacji 2 GB. Widzi konkretną listę, lokalizacje, koszt ponownej kompilacji i wykluczenia. Może przejść do Findera, chronić projekt, zmienić wybór lub zrezygnować. Sam szacunek niczego nie zaznacza.
4. **Działanie.** Po osobnym potwierdzeniu aplikacja ponownie sprawdza zaznaczone katalogi i wszystkie ich pliki. Przenosi wyłącznie zatwierdzone pozycje, pokazuje pominięcia i oferuje przywrócenie, dopóki pliki znajdują się w Koszu. Nie opróżnia go.
5. **Wynik.** Jeżeli do Kosza trafiły 2 GB, a wolne miejsce się nie zmieniło, wynik podaje „Przeniesiono 2 GB” oraz „Zmiana wolnego miejsca 0 B”. Trzecią informacją jest rozmiar wciąż rozpoznanych pozycji w Koszu i możliwość ich przywrócenia. Po zmianie ich stanu można zmierzyć ponownie. Zniknięcie pozycji nie dowodzi zwolnienia bloków. Saldo obejmuje również inne zapisy.

## Zakres funkcji

| Miejsce lub zadanie | Funkcje docelowe i zachowane z 0.9.0 | Granica zakresu |
|---|---|---|
| Auto Care | Skan, ranking, pełny plan wybranej kategorii, wyjątki, potwierdzenie, historia działania i wynik | 11 rozpoznawanych kategorii służy do oszacowania. Do działania dopuszczamy osobno sprawdzone reguły. |
| Ten Mac · Zajętość | Wykres, wahania, tabela, pauza, bilans i pominięcia przy wybranym okresie | Nie przypisujemy wzrostu procesowi bez dowodu. Migawki Time Machine pokazują daty. |
| Ten Mac · Foldery i Projekty | Największe pozycje, przejście do Findera, zmiany npm, Git worktree, Xcode, Swift i Dockera | Całe repozytoria, obrazy maszyn, modele, bazy i zależności pozostają poza działaniem. |
| Ten Mac · Autostart | Wyszukiwanie, źródło, harmonogram, lokalna nazwa i obecne opcjonalne pytanie do modelu o jeden wpis po podglądzie i świadomym wysłaniu | Bez wyłączania usług. Deklaracja harmonogramu nie dowodzi wykonania zadania. |
| iCloud Drive · na tym Macu | Stan dostępu i odczyt lokalnych kopii. Oddzielny opis danych niedostępnych lokalnie | Bez pobierania na żądanie skanera, operacji na koncie i sumowania tych samych bajtów drugi raz. |
| Każdy dysk zewnętrzny | Wybór folderu, analiza, podgląd układu, grupowanie powiązanych plików i eksport planu | Bez przenoszenia oryginałów. Po odłączeniu wynik historyczny z datą. |
| Dostępy i Ustawienia | Zakres, odmowy i ponowna próba, częstotliwość, wybór źródeł, oddzielne zarządzanie historią | Wybór miejsca nie zmienia zgód. Usunięcie historii pomiarów nie może zniszczyć informacji potrzebnych do przywrócenia. |

**Zakres konieczny.** Warunkiem 1.0 są Auto Care, lokalny bilans, ochrona danych i czytelna obsługa dostępów. W pozostałych funkcjach sprawdzamy brak regresji. Rozbudowa iCloud, archiwum i asystenta ma niezależne terminy. Wysyłka do modelu wymaga pytania użytkownika albo jego zgody na stałą analizę wybranego zakresu.

**Wariant paska.** U góry Auto Care, niżej miejsca, opcjonalny skrót do Projektów, u dołu Dostępy i Ustawienia. Wewnątrz Maca Zajętość, Foldery, Projekty i Autostart. Monitoring i Diagnostyka są przy wykresie. Zachowujemy polecenia menu Widok i skróty. [Porównanie sześciu tras](nawigacja.md#nawigacja-według-miejsc) uwzględnia koszt dodatkowego kliknięcia. Jeżeli próba wypadnie gorzej, zostaje obecny pasek z bezpośrednimi wejściami. Zakres funkcji pozostaje ten sam.

## Kolejka prac i zależności

Każdy wiersz to osobny wynik do sprawdzenia. Większe zmiany dzielimy na przeglądy modelu danych, interfejsu i integracji. Litery oznaczają zadania w tym dokumencie, numery z # odsyłają do GitHuba. Określenie „gotowe” wymaga dowodu z testu lub próby opisanej w ostatniej kolumnie.

| Etap i zadanie | Po czym zacząć | Co powstaje i jak to odbieramy |
|---|---|---|
| 0A · [Sprawdzenie efektu #8](https://github.com/SzymonPaczos/MyCleanMacTool/issues/8) | Od razu | Na jednorazowych danych porównać trzy pomiary z prób 38 i 40, niezależnie od interfejsu aplikacji. Udokumentować wyniki oraz warunki niedostępności odczytu. |
| 1A · [Próba menu #9](https://github.com/SzymonPaczos/MyCleanMacTool/issues/9) | Od razu | Pięć osób, dwa klikalne warianty na danych przykładowych, ta sama powierzchnia okna. [Sześć zadań i reguła wyboru](nawigacja.md#jak-sprawdzić-wariant-przed-wdrożeniem). Zachować wynik także przy odrzuceniu propozycji. |
| 1B · Przejścia | 1A | Na podstawie wyników zachować obecny układ albo wdrożyć nowy w [oknie i menu](../Sources/MyCleanMacTool/App.swift). Przy zmianie widoku zachować filtr, okres, wybrane wahanie i trwający skan. Powrót nie uruchamia drugiej pracy. Sprawdzić 1050 × 660, oba motywy, pusty wynik, klawiaturę, VoiceOver i ograniczenie ruchu. Uaktualnić grafy UX. |
| 2A · Zakres i nośniki | Od razu | [Dostępy #3](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) i odczyt z [archiwum #1](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1). Sprawdzić pominięcie, cofnięcie zgody, plik tylko w chmurze, odłączenie i inny dysk o tej samej nazwie. Próby 05, 07, 08, 25, 29–31. |
| 2B · Historia i koszt pracy | Od razu | [Monitoring #4](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4). Zacząć pomiar obciążenia wcześnie, uwzględnić uśpienie, kompilację i przerwy. Przygotować pary próbek i skanów dla 2C. Osobno zmierzyć koszt minutowych próbek pojemności i rzadszych skanów katalogów. Zapisać CPU, odczyty, rozrost historii i utracone skoki. |
| 2C · Zgodność bilansu | zakres z 2A i próbki z początku 2B | [Diagnostyka #5](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5). Uzgodnić kryteria w [Storage](../Sources/MyCleanMacTool/Storage.swift) i [DiskChanges](../Sources/MyCleanMacTool/DiskChanges.swift). To samo wejście daje ten sam wynik w historii i szczegółach. Przetestować zmianę zakresu, nakładające się korzenie, worktree i dwa przeciwne zdarzenia. |
| 3A · [Lista kandydatów #10](https://github.com/SzymonPaczos/MyCleanMacTool/issues/10) | Od razu na danych testowych | Sprawdzić jedną regułę dla odtwarzalnych produktów SwiftPM. Na żądanie przygotować pełny spis plików. [Ranking](../Sources/MyCleanMacTool/Recovery.swift) zachowuje tylko 30 folderów na grupę i częściowe rozmiary katalogów. Na 75 projektach sprawdzić zgodność z regułą i ochronę innych plików w tym samym katalogu. |
| 3B · Plan bez zmian plików | spis z 3A i lokalny zakres z 2A | Pusty wybór, „Znaleziono” i „Wybrano”, rozwijana lista ścieżek, wykluczenie projektu i koszt odtworzenia. Plan wiąże regułę, zakres, wolumen, czas i tożsamość obiektów. Próba 32. Odświeżenie nie poszerza zaznaczenia. |
| 4A · [Symulacja i dziennik #11](https://github.com/SzymonPaczos/MyCleanMacTool/issues/11) | plan z 3B | Przed każdą pozycją sprawdzić tożsamość, zawartość, zgodę i aktywność. Symulator przechodzi przez zamiar, wynik, pominięcie i przerwanie. Zasymulować awarię po każdym kroku. Przegląd przypadków 12, 20, 33–37, 39, 41–42 przed dopuszczeniem zapisu. |
| 5A · Pomiar działania | odczyty 0A, symulator 4A i plan 3B | Na wynikach wstępnego eksperymentu przygotować pomiar tego samego wolumenu i uruchomić symulację. Obsłużyć zero, ujemne saldo, brak pomiaru, równoległy zapis i ponowne sprawdzenie. Próby 15, 38 i 40. |
| 4B · Kosz i przywracanie | dziennik 4A i pomiar 5A | Po przejściu symulacji na izolowanym koncie przenieść pojedynczy zatwierdzony katalog. Potem sprawdzić serię, przerwanie, odtworzenie i konflikt. Odtworzenie nie nadpisuje nowszej pracy. Do końca prób 33–37, 39 i 41–42 blokować działanie w wydaniach dla użytkowników. |
| 5B · Pełny przebieg | wykonanie 4B i bilans 5A | Na pasku 0.9.0 od pierwszego skanu do przywrócenia po restarcie na testowym Macu. Sprawdzić, że aktywna praca i dane unikalne pozostały na miejscu. Dziennik wyjaśnia każdy wynik także po częściowym błędzie. |
| 6 · Kandydat do wydania | wynik 5B, decyzja 1B, raport 2B i bilans 2C | Powtórzyć 5B na wybranym układzie. Przejść warunki wydania poniżej. Opublikować opis ograniczeń, instrukcję instalacji, aktualizacji i powrotu do wcześniejszej wersji. |

**Pierwszy cykl prac.** Równolegle ruszają 0A, 1A, 2A, 2B i 3A. Najpierw demonstracja na fikcyjnych danych i porównanie wyniku skanera z listą. Kolejna demonstracja kończy się na sprawdzalnym planie 3B. Następnie testujemy ciąg 4A → 5A → 4B → 5B. Analiza historyczna 2C i decyzja o menu biegną niezależnie. Każdy etap zachowuje poprzednią działającą ścieżkę, dopóki nowa nie przejdzie prób.

## Granice pierwszego działania

**3A · Jednostka.** Jeden mały katalog wygenerowanych produktów konkretnego celu SwiftPM na lokalnym wolumenie domowym. Wyłącznie gdy zgadzają się manifest projektu, znana struktura wyjścia oraz kompletna lista odtwarzalnych plików. Sam wpis w regułach ignorowania Git nie wystarcza. Nie kwalifikować całego drzewa `.build` do przeniesienia. W pilotażu wymagać potwierdzenia ignorowania przez Git. Wykluczyć źródła, pobrane zależności, dane śledzone, zmienione ręcznie, nieznane elementy i dowiązania. Gdy nie da się potwierdzić pochodzenia każdego elementu, pozostawić katalog w raporcie.

**4A–4B · Ponowne sprawdzenie.** Utrwalić identyfikator wolumenu, katalogu i rodzica, względne ścieżki, tożsamość plików i skróty ich treści w spisie wybranej jednostki. Bezpośrednio przed działaniem potwierdzić zgodność i wyłączność dostępu względem kompilacji. Brak widocznego procesu nie wystarcza. Próba 41 ma sprawdzić podmianę między kontrolą i zmianą. Jeśli nie potrafimy wykluczyć wyścigu, zablokować zapis. Brak Kosza również blokuje operację. Przed każdym ruchem utrwalić zamiar, po nim rzeczywistą lokalizację i tożsamość w Koszu. Przy rozbieżności lub anulowaniu zatrzymać kolejne pozycje i rozliczyć wykonane.

**5A · Metryka.** Użyć [Sample.free](../Sources/MyCleanMacTool/Storage.swift) z `volumeAvailableCapacity`, z czasem i tym samym identyfikatorem wolumenu. Pokazać różnicę w bajtach względem stanu przed operacją, osobno bezpośrednio po niej i przy ponownym pomiarze. Nie podstawiać systemowego szacunku dla ważnych zapisów. Jeśli brak odczytu początkowego, nie rozpoczynać operacji. Po utracie końcowego odczytu zachować informację o przeniesieniu bez deklaracji odzysku.

## Warunki wydania

- **Bezpieczeństwo danych.** [Próby 32–42](plan.md#pierwsze-porządki-w-auto-care) najpierw w symulacji, potem na danych jednorazowych. Nigdy nie przenosić całego katalogu tylko na podstawie nazwy. Zmiana od skanu, niepewne pochodzenie, aktywna kompilacja, dowiązanie lub ryzyko synchronizacji blokują daną pozycję. Po awarii najpierw uzgodnić dziennik ze stanem plików. Nie ponawiać automatycznie.
- **Decyzja o funkcji.** Co najmniej jedna reguła musi przejść pełny cykl łącznie z przywracaniem. Jeśli nie potrafimy wykazać bezpieczeństwa, pozostajemy przy wydaniu testowym z podglądem i wracamy do 3A. Nie rozszerzamy wyboru, aby uzyskać większy wynik.
- **Użyteczność.** Próba na pięciu osobach. Uzyskać co najmniej cztery samodzielne poprawne decyzje na pięć dla każdego z zadań diagnozy, ochrony aktywnego projektu i odczytania skutku. Zero wskazań zagrażających danym. Pełny przebieg musi działać klawiaturą i z VoiceOver.
- **Niezawodność.** [Testy automatyczne i próby ręczne](plan.md) odnotować przy konkretnej kompilacji. Brak otwartych błędów utraty danych lub blokujących główną ścieżkę. Bilans na danych z kontrolowanym wynikiem musi zgadzać się co do bajtu. Na żywym dysku pokazujemy pełną niewyjaśnioną różnicę, bez progu ukrywającego braki.
- **Koszt pracy.** Proponowane progi do sprawdzenia na 0.9.0 przed zamrożeniem kryteriów. Przez 14 dni na identycznym zbiorze i harmonogramie mierzyć średnie CPU w bezczynności poza skanem (do 1% jednego rdzenia), bajty odczytane na skan i przyrost bazy na dobę (każde do 110% wyniku bazowego, przy zerowej bazie ustalić limit bezwzględny przed próbą). Wykryć 10 z 10 kontrolowanych skoków co najmniej 2 GiB utrzymanych przez dwie próbki podczas aktywnego monitorowania. Wymagać widocznych przerw po uśpieniu. Przekroczenie wstrzymuje wydanie do poprawki i ponownej próby.
- **Dystrybucja.** Dzisiejszy [skrypt](../scripts/build.sh) stosuje podpis ad hoc. Dla wydania poza sklepem przygotować podpisany, notaryzowany pakiet. Sprawdzić czystą instalację i aktualizację z zachowaniem historii na macOS 14 i bieżącej wersji macOS.
- **Wycofanie funkcji.** Działanie domyślnie wyłączone. Lokalny przełącznik i wydanie poprawkowe mogą zatrzymać nowe operacje bez utraty przywracania. Dziennik wersjonować i przechowywać osobno od historii pomiarów. 0.9.0 go nie obsługuje. Przed powrotem do niej zakończyć otwarte operacje. Po ponownej aktualizacji sprawdzić odczyt i przywracanie. Przy nieobsługiwanej wersji dziennika zachować oryginał i zablokować zapis.

[Numery wersji i kompilacji](wersjonowanie.md) są niezależne od etapów. W zgłoszeniu zapisać kompilację, środowisko testowe, oczekiwany i faktyczny wynik, odnośnik do testu lub anonimowy opis próby. Ścieżki prywatne, zrzuty, eksporty i pomiary pozostają lokalnie.

## Wnioski z recenzji planu

Claude Fable 5.2 ocenił pierwszy szkic, propozycję menu i próby 32–38. Zakwestionował gotowość planu z powodu obietnicy odzysku miejsca. Recenzja dotyczyła dokumentów. Poniższe decyzje są odpowiedzią zespołu. Poprawiona wersja czeka na weryfikację w praktyce.

| Uwaga | Decyzja |
|---|---|
| Przeniesienie do Kosza może dać 0 B wolnego miejsca. | Dodajemy 0A i ponowny pomiar w 5A. Pokazujemy rozmiar rozpoznanych pozycji w Koszu. Nie prognozujemy liczby zwolnionych bloków na podstawie samej alokacji. |
| Jednostka działania i ochrona przed podmianą były nieokreślone. | Testujemy jeden kompletnie opisany katalog produktów. Jeżeli nie da się potwierdzić jego bezpieczeństwa, operacja pozostaje wyłączona. Próby 39–42 obejmują także brak Kosza i powrót do starszej wersji. |
| Testy menu i bilansu historycznego blokowały próbę porządków. | Obie ścieżki biegną równolegle. Do pomiaru operacji wystarczą wyniki 0A, plan i symulator. |
| Kryteria premiery nie miały progów i sposobu wyłączenia działania. | Dodaliśmy robocze limity, minimalną wersję macOS, wersjonowany dziennik i lokalną blokadę zapisu. Limity nie są wynikami pomiarów. |
| Zakres wykraczał poza główny cel. | Zachowujemy istniejący eksport archiwum i opcjonalne pytanie do modelu. Pełne integracje kont i asystenta są osobnymi pracami. Decyzję o zmianie paska podejmiemy po próbie zamiast przypisywać ją z góry do wydania. |

## Kolejne funkcje po domknięciu lokalnego przebiegu

| Kierunek | Pierwszy użyteczny wynik i zależność |
|---|---|
| [Archiwum](archiwum.md) | Rozszerzyć #1 o układy według dat i grupy Live Photos. Następnie [#2](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) tworzy zweryfikowaną kopię na drugim nośniku bez naruszania źródła. [#6](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) dodaje dobrowolną lokalną klasyfikację dokumentów i zdjęć. |
| Pliki i aplikacje | Po sprawdzeniu identyfikacji obiektów dodać duże i stare pliki, pobrania, duplikaty potwierdzane treścią i raport resztek aplikacji. Osobno ocenić podobne zdjęcia i mapę dysku. |
| Historia i Time Machine | Po 2C porównać ten sam folder na kopiach testowych. Oznaczyć źródło i pominięcia. Zbadać alerty o nawracającym przyroście i prognozy. |
| Konta i poczta | Po 2A osobno zbadać odczyt limitu konta, stan synchronizacji i załączniki. Pokazać osobne konsekwencje dla Maca i serwera. |
| [Asystent #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) | Od 0.12.0 działa [stała analiza skanów](agenci.md#asystent-skanu) przez Codex z lokalną historią, osobnym czatem i propozycjami widoków. Następnie [porównać małe modele lokalne](ocena-modeli.md), dodać wybór dostawcy i historię zaakceptowanych akcji. [Notatki](agenci.md) pozostają opcją. Bez narzucania struktury projektów ani uprawnień do porządków. |
| [Pozostałe platformy](platformy.md) | Po walidacji na Macu sprawdzić przenośność obliczeń na Windows, potem pracę na wybranych folderach i raportach w iOS, iPadOS i Androidzie. |

Antywirus, automatyczna konserwacja, aktualizowanie innych aplikacji i rozbudowany dezinstalator pozostają poza pierwszym stabilnym wydaniem. [Zestawienie różnic](porownanie-cleanmymac.md) służy do ustalania kolejności według rzeczywistych zadań.
