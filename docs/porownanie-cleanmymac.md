# Od skanu do odzyskania miejsca na Macu

**W MyCleanMacTool 0.9.0 programista może sprawdzić, co urosło po kompilacji, ocenić koszt odtworzenia danych i [pokazać folder w Finderze](../Sources/MyCleanMacTool/AutoCareInspector.swift).** W 1.0 proponujemy dodać wybór plików do uprzątnięcia, bezpieczne wykonanie tej decyzji i pomiar skutku.

## Co sprawdziliśmy

12 grudnia 2026 r. obejrzeliśmy polski interfejs **CleanMyMac 5.7.5 z Mac App Store** z ofertą odblokowania pełnej wersji. W osobnej [próbie Smart Care](przejscia.md) sprawdziliśmy skan, przegląd wyników i ponowienie. Nie uruchamialiśmy czyszczenia. Widoczność opcji nie potwierdza jej dostępności w danym planie. [Przegląd instrukcji producentów](konkurencja.md) stanowi osobne źródło.

W obu aplikacjach od otwartego ekranu skanu do wyniku wystarczy **jedno polecenie**, do szczegółów z folderami **dwa**. Ponowienie z wyniku wymagało **trzech poleceń** w Smart Care. W [Auto Care](../Sources/MyCleanMacTool/RecoveryScreen.swift) wystarczy **jedno**. Porównujemy obserwację Smart Care z kodem Auto Care. Mapa opisuje wersję 0.8.0, a w 0.9.0 zachowano te przejścia. Nie mierzyliśmy czasu ani skuteczności odzysku.

## Co obejmuje dziesięć modułów pierwowzoru

| Moduł w badanej wersji | Odpowiednik lub luka w 0.9.0 |
|---|---|
| Smart Care | Auto Care skanuje dysk. Brakuje wyboru i wykonania operacji. |
| Czyszczenie | Szacunek dla wybranych pamięci podręcznych i wyników kompilacji. Brakuje porządkowania Koszy, załączników i modeli AI. |
| Ochrona | Kontrola dostępów dotyczy naszej aplikacji. Brak skanera zagrożeń. |
| Wydajność | Autostart pokazuje deklaracje zadań. Nie wyłącza usług i nie wykonuje konserwacji. |
| Aplikacje | Brak dezinstalatora, aktualizatora i wyszukiwania pozostałości. |
| Mój rozgardiasz | Eksplorator pomaga znaleźć duże pliki. Brak identyfikacji duplikatów i podobnych zdjęć. |
| Plikoskop | Lista największych plików i folderów, bez graficznej mapy dysku. |
| Czyszczenie chmury | [Zakresy odczytu](../Sources/MyCleanMacTool/Access.swift) dotyczą lokalnych kopii. Brak przeglądu konta i operacji w chmurze. |
| Moje narzędzia | Polecenia w menu Widok. Brak katalogu z wyszukiwaniem i ulubionymi. |
| Moja aktywność | Wykres zajętości i historia pomiarów. Brak historii porządków i potwierdzonych efektów. |

[Szerszy plan rozwoju](platformy.md) zawiera pomysły dla każdego modułu. [Droga do 1.0](droga-do-1.0.md) proponuje węższy zakres pierwszego stabilnego wydania.

## Co warto przejąć

| Zadanie | CleanMyMac 5.7.5 · widoczne w badaniu | MyCleanMacTool 0.9.0 · stan kodu | Propozycja na 1.0 |
|---|---|---|---|
| Wybrać, co uprzątnąć | Smart Care pokazał pięć obszarów. „Przejrzyj” w Czyszczeniu otwierało kategorie, foldery i sumę zaznaczenia. | [Auto Care](../Sources/MyCleanMacTool/Recovery.swift) szacuje potencjał 11 kategorii. Pokazuje do 30 największych ścieżek z każdej. | Zachować szybki przegląd. Dodać wybór pojedynczych pozycji, osobne sumy znalezionych i wybranych danych oraz potwierdzenie. |
| Chronić pracę w projekcie | Ustawienia rozróżniały dane Xcode, pliki pomocnicze AI i modele. Nie ustaliliśmy pokrycia npm, Dockera ani Git worktree. | [Projekty](../Sources/MyCleanMacTool/DevScreen.swift) pokazują rozmiar i zmianę według narzędzia. Statystyki silnika Docker są osobne. | Zacząć od sprawdzonych plików kompilacji. Wyłączyć z wyboru całe repozytoria, zależności, obrazy maszyn i modele. |
| Ograniczyć zakres | Drzewa kategorii skanu i lista ignorowania w ustawieniach. | [Dostępy](../Sources/MyCleanMacTool/AccessScreen.swift) pozwalają pominąć chronione foldery. Wynik może być częściowy. | Dodać wykluczenie konkretnego projektu z porządków bez utraty pomiarów jego rozmiaru. |
| Znaleźć duży folder | Plikoskop oferował wybór dysku i mapę zajętości. | [Eksplorator](../Sources/MyCleanMacTool/Screens.swift) pokazuje do 100 największych pozycji w folderze. | Zachować listę i przejście do Findera. Mapę graficzną odłożyć. |
| Zweryfikować efekt | Moja aktywność pokazywała odzysk według kategorii i statystyki za wybrany okres. | [Historia dysku](pomiary.md) pokazuje wahania zajętości. Daty migawek Time Machine nie odtwarzają dawnych pomiarów. | Porównać wolne miejsce przed operacją i po niej. Pokazać osobno szacunek, zmianę na wolumenie i możliwe równoległe zapisy. |

**Próba odbiorowa 1.0.** Na [projekcie testowym](plan.md) wybierz jeden odtwarzalny folder kompilacji. Po zmianie zawartości od czasu skanu aplikacja powinna zatrzymać operację. Dla niezmienionego folderu sprawdź potwierdzenie, przeniesienie do Kosza i przywrócenie bez nadpisania plików. Samo przeniesienie do Kosza nie wystarcza do wykazania odzysku.

**Poza warunkami wydania.** Duplikaty, podobne zdjęcia, poczta, chmury, dezinstalacja i ochrona przed malware to osobne zadania widoczne w CleanMyMac. [Autostart](autostart.md) i [plan archiwum](archiwum.md) już działają jako narzędzia pomocnicze. Rozbudowę o [agentów](agenci.md) i [inne platformy](platformy.md) można ocenić osobno.
