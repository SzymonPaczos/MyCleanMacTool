# Rejestr tematów MyCleanMacTool

[Uruchomienie i testy](../README.md) · [Zgłoszenia](https://github.com/SzymonPaczos/MyCleanMacTool/issues) · [Scenariusze testowe](plan.md)

**Stan na 12 grudnia 2026 · wersja testowa 0.3.2.** Statusy poniżej opisują aplikację i prace projektowe. Każdy temat ma następny krok, od którego można wznowić pracę.

## Decyzje

- Najpierw macOS. Priorytetem jest wyjaśnianie zmian zajętości dysku podczas pracy nad projektami.
- Monitoring dostępnej części katalogu domowego rusza automatycznie. Sprawdzanie chronionych lokalizacji jest osobnym krokiem. Użytkownik może je pominąć i nadal korzystać z pomiarów dysku.
- Skaner nie przenosi ani nie usuwa plików. Historia zostaje na Macu. W publicznej dokumentacji i testach używamy danych przykładowych.

## Do kontynuacji

| Temat | Co działa i jakie są ograniczenia | Następny krok |
|---|---|---|
| [Dostępy #3](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) | [Wersja 0.3.2](https://github.com/SzymonPaczos/MyCleanMacTool/commit/6acbaab) prowadzi przez 14 zakresów, PhotoKit i dyski zewnętrzne. Utrata dostępu wstrzymuje automatyczne próby odczytu. Przeszły 23 testy Swift i 5 testów notatek. Dwa kolejne skany domyślnego zakresu na Macu zakończyły się bez pytań o zgody. | Na koncie testowym macOS sprawdzić rzeczywiste pytania systemu, odmowę, cofnięcie zgody oraz jej przywrócenie po aktualizacji aplikacji. Dotąd odmowę i powrót z ustawień sprawdzono w testach z symulowanymi zdarzeniami. |
| Interfejs w Claude Design | W projekcie „MyCleanMacTool • dostęp i diagnostyka” jest już ekran Dostępy z podglądem Play. Opus 5.5 opracowuje też przegląd dysku i archiwum. Wcześniejszy plik HTML to osobna koncepcja. | W tym samym projekcie zweryfikować scenariusz Pobranych, pominięcia i wznowienia. Porównać projekt z działającą aplikacją przed przeniesieniem zmian do SwiftUI. |
| [Historia #4](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) i [diagnostyka #5](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) | Wykres dysku i porównania folderów obejmują m.in. Docker, npm i worktree Git. Kategorie mogą się pokrywać. Nie znamy procesu odpowiedzialnego za zapis. | Odtworzyć na danych testowych instalację zależności i kompilację. Sprawdzić [bilans](pomiary.md), również przy niepełnym skanie i zmianie zakresu. |
| Time Machine | Widać daty migawek. Z samych dat nie da się ustalić wcześniejszej zajętości dysku. | Na testowych kopiach porównać rozmiary tego samego folderu. Oznaczyć źródło, wykluczenia i braki. Oddzielić te obserwacje od pomiarów dysku na żywo. |
| [Plan archiwum #1](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) | Działa podgląd grupowania według rozszerzeń i eksport planu JSON. | Sprawdzić [scenariusze archiwum](archiwum.md) przy konflikcie nazw, plikach towarzyszących i odłączeniu dysku. |

## Pomysły do oceny

| Temat | Pierwsza próba |
|---|---|
| [Wykonanie planu #2](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) | Na kopiach testowych sprawdzić weryfikację integralności i wznowienie kopiowania po przerwaniu. Zachować źródło. |
| [Analiza treści #6](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) | Porównać lokalną klasyfikację przykładowych plików z regułami według rozszerzeń. |
| [Opcjonalny asystent #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) | Przetestować rozmowę z wybranym agentem i widoczne nawigowanie po aplikacji. [Prototyp notatek](agenci.md) pozostaje niezależny od sposobu organizacji projektów. |
| Poczta, chmury i [inne platformy](platformy.md) | Rozdzielić dane lokalne i stan konta na przykładzie testowym. Osobno ocenić zakres Windows, iOS, iPadOS i Androida. |

## Aktualizacja rejestru

Przy zmianie wątku zapisz stan i następny krok poprzedniego tematu. Dodaj nowy temat lub uzupełnij istniejący wpis. Po weryfikacji podaj wynik, wersję i odnośnik do zgłoszenia lub zmiany w kodzie. Zachowaj nierozstrzygnięte kwestie.
