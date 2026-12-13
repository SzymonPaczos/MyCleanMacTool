# Co powinno być gotowe na 1.0

**Propozycja zakresu dla macOS, punkt wyjścia 0.9.0.** Użytkownik zauważa ubytek wolnego miejsca, odnajduje przyczynę lub granicę pomiaru, wybiera odtwarzalne pliki i po porządkach widzi rzeczywistą zmianę na dysku. Można przejść całą drogę bez konta i bez modelu AI.

Dziś [Auto Care](../Sources/MyCleanMacTool/RecoveryScreen.swift) szacuje potencjalny odzysk i otwiera foldery w Finderze. [Archiwum](archiwum.md) pozwala zaznaczyć elementy i wyeksportować plan dla nośnika. Żaden z tych widoków nie wykonuje porządków na plikach. Proponujemy najpierw ukończyć plan w Auto Care, a dopiero później dodać osobno potwierdzane działanie lokalne.

## Kolejność prac

| Etap | Co jeszcze trzeba zrobić | Po czym poznamy, że działa |
|---|---|---|
| 1. Odnalezienie miejsca | Porównać [wariant z miejscami](nawigacja.md#nawigacja-według-miejsc) z obecnym paskiem. Sprawdzić drogę do Projektów, Autostartu i konkretnego nośnika. | Bez podpowiedzi użytkownik znajduje skan, odróżnia kopię na Macu od konta i wraca do wybranego okresu. Powtórzyć klawiaturą i z VoiceOver. |
| 2. Wiarygodny bilans | Domknąć próby [dostępów #3](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3), [historii #4](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) i [projektów #5](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5). | Na danych testowych odtworzyć wzrost i spadek między skanami, odmowę dostępu, uśpienie i zmianę zakresu. Widać luki i niewyjaśnioną różnicę. Worktree i jego zależności nie zwiększają dwukrotnie sumy. |
| 3. Wybór w Auto Care | Przygotować pełną listę operacji dla zaznaczonych pozycji. [Ranking](../Sources/MyCleanMacTool/Recovery.swift) przechowuje tylko 30 największych folderów na kategorię. Pokazać osobno „Znaleziono”, „Wybrano” i koszt ponownego zbudowania lub pobrania. | Kategoria z 31 folderami nie obejmuje niewidocznego folderu bez wyraźnego wyboru. Po odznaczeniu pozycja znika z planu. Anulowanie niczego nie zmienia na dysku. |
| 4. Pierwsze porządki | Zacząć od jednej wąskiej kategorii, np. rozpoznanych wyników kompilacji Swift. Po potwierdzeniu ponownie zweryfikować każdy obiekt i umożliwić przeniesienie do Kosza. Zapisać wynik każdej pozycji i umożliwić przywrócenie, dopóki plik jest dostępny. | Wyłącznie na danych jednorazowych sprawdzić podmianę pliku, aktywną kompilację, przerwanie, utratę dostępu i konflikt przy przywracaniu. Nie nadpisywać zmian. Przy niepewności pozostawić plik i podać powód. |
| 5. Wynik po operacji | Ponownie zmierzyć ten sam wolumen i pokazać oddzielnie przeniesione bajty oraz zmianę wolnego miejsca. | Dla 2 GB przeniesionych do Kosza i braku zmiany wolnego miejsca pokazać obie wartości. Jeśli brakuje pomiaru, pokazać „Nie ustalono”. Przy równoczesnych zapisach nie przypisywać całego salda aplikacji. |
| 6. Wydanie dla innych | Sprawdzić instalację na innym Macu, aktualizację z zachowaniem historii, ponowne uruchomienie, zużycie zasobów i wpływ długiego monitorowania. Przygotować podpisany, notaryzowany pakiet dla dystrybucji poza sklepem. | Zainstalować pakiet na czystym koncie, sprawdzić start i działanie po odmowie zgód. Udokumentować wyniki prób na minimalnej i bieżącej wersji macOS, pomiary obciążenia oraz znane ograniczenia. Dzisiejszy [skrypt](../scripts/build.sh) stosuje podpis ad hoc. |

**Warunek zatrzymania wydania.** Jeśli nie potrafimy bezpiecznie odróżnić odtwarzalnego pliku od danych użytkownika albo odtworzyć przebiegu przerwanej operacji, dana kategoria pozostaje w raporcie. Do wydania z funkcją porządkowania potrzebna jest co najmniej jedna sprawdzona kategoria. Aplikacja nie opróżnia Kosza automatycznie. [Reguły weryfikacji](pomiary.md) i [próby akceptacyjne](plan.md) obejmują również scenariusze na późniejsze wersje.

## Co może poczekać

[Porównanie z CleanMyMac](porownanie-cleanmymac.md) pomaga wybierać funkcje. Pełna obsługa kont iCloud i poczty, wykrywanie duplikatów, dezinstalator, automatyzacja agentów i porty nie są warunkami tej propozycji. W [archiwum zewnętrznym](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) pozostaje analiza i eksport. [Wykonanie planu kopii #2](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) wymaga własnej weryfikacji integralności.

Kolejność etapów nie przydziela numerów wydań. Stosujemy [zasady wersjonowania](wersjonowanie.md). Zmianę zakresu 1.0 zapisujemy w [rejestrze projektu](tematy.md).
