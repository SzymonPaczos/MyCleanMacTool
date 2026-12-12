# Od skanu do folderu

Tabela porównuje liczbę świadomych działań. Nie mierzono czasu ani łatwości obsługi. Pod każdą mapą widać koszty pojedynczych przejść.

**1** oznacza jedną akcję w aplikacji, np. kliknięcie lub naciśnięcie Return, **0** przejście automatyczne. Zaczynamy od otwartego okna bez poprzedniego wyniku, chyba że podano inny stan. Pomijamy uruchomienie aplikacji, przewijanie i decyzje w oknach macOS.

Litery wskazują kolejne stany na mapie danego produktu. **?** oznacza brak danych, **—** scenariusz bez zastosowania. Kropka w macierzy oznacza brak bezpośredniego przejścia w opisanym grafie. Niektóre drogi są dostępne tylko przy określonym stanie skanu.

| Scenariusz | MyCleanMacTool 0.8.0 · Auto Care | MyCleanMacTool 0.5.0 | CleanMyMac 5.7.5 · Smart Care | MyCleanMacTool 0.6.0 · Auto Care |
| --- | --- | --- | --- | --- |
| Ekran skanu → polecenie skanu | **1** · C→D | **1** · C→D | **1** · A→B | **1** · C→D |
| Bez wyniku, skan ręczny → widoczny wynik | **1** · C→D→E | **1** · C→D→E | **1** · A→B→C | **1** · C→D→E |
| Skan ręczny od zera → szczegóły z folderami | **2** · C→D→E→F | **2** · C→D→E→F | **2** · A→B→C→D | **2** · C→D→E→F |
| Skan ręczny od zera → lokalizacja w Finderze | **3** · C→D→E→F→G | **3** · C→D→E→F→G | ? | **3** · C→D→E→F→G |
| Wynik → szczegóły z folderami | **1** · E→F | **1** · E→F | **1** · C→D | **1** · E→F |
| Szczegóły → powrót do wyniku | **1** · F→E | **1** · F→E | **1** · D→C | **1** · F→E |
| Szczegóły → lokalizacja w Finderze | **1** · F→G | **1** · F→G | ? | **1** · F→G |
| Wynik → wspólna lista folderów według rozmiaru | **1** · E→O | — | ? | **1** · E→O |
| Wspólna lista → lokalizacja w Finderze | **1** · O→G | — | ? | **1** · O→G |
| Wspólna lista → powrót do wyniku | **1** · O→E | — | ? | **1** · O→E |
| Gotowy wynik → uruchomienie ponownego skanu | **1** · E→N | **1** · E→N | **3** · C→G→A→B | **1** · E→N |
| Gotowy wynik → nowy wynik po ponowieniu | **1** · E→N→E | **1** · E→N→E | **3** · C→G→A→B→C | **1** · E→N→E |
| Bez wyniku, skan w tle → widoczny wynik | **0** · B→E | **0** · B→E | ? | **0** · B→E |
| Pierwsze uruchomienie → widoczny wynik skanu w tle | **1** · A→B→E | **1** · A→B→E | ? | **1** · A→B→E |
| Pierwsze uruchomienie → dołączenie do skanu i wynik | **1** · A→D→E | **1** · A→D→E | ? | **1** · A→D→E |
| Skan ręczny od zera → wynik bez trafień | **1** · C→D→J | **1** · C→D→J | ? | **1** · C→D→J |
| Skan ręczny od zera → wynik częściowy | **1** · C→D→P | **1** · C→D→P | ? | **1** · C→D→P |
| Skan ręczny od zera → brak odczytu | **1** · C→D→H | **1** · C→D→H | ? | **1** · C→D→H |
| Brak odczytu → ekran dostępów | **1** · H→K | **1** · H→K | ? | **1** · H→K |
| Trwający skan ręczny → anulowanie | **1** · D→I | **1** · D→I | ? | **1** · D→I |
| Trwający skan w tle → anulowanie | **1** · B→I | **1** · B→I | ? | **1** · B→I |
| Po anulowaniu → nowy wynik | **1** · I→D→E | **1** · I→D→E | ? | **1** · I→D→E |
| Brak folderów → ustawienia skanu | **1** · L→M | **1** · L→M | ? | **1** · L→M |
| Pierwsze uruchomienie → nazwa skanowanego folderu | **1** · A→B→T | ? | ? | ? |
| Wynik ze skanem w tle → pełny podgląd skanu | **1** · R→N | ? | ? | ? |
| Ponowny skan w toku → anulowanie i poprzedni wynik | **1** · N→X | ? | ? | ? |
| Ranking folderów → opis kosztu odtworzenia danych | **1** · O→Q | ? | ? | ? |

## MyCleanMacTool 0.8.0 · Auto Care

**Który folder jest teraz sprawdzany i co zajmuje najwięcej miejsca?** Model z kodu 0.8.0 dotyczy lokalnego odczytu na jednym koncie macOS. Katalogi chronione można pominąć. Zgody pozostają w [Dostępach](../Sources/MyCleanMacTool/AccessScreen.swift).

**Pierwszy start.** Z Dostępów do wyniku prowadzi jedno polecenie, gdy pomiar już trwa. „Przejdź do Auto Care” pokazuje skan w tle. „Pokaż trwający skan” dołącza do tego samego pomiaru. Gdy skan już się skończył, samo przejście do Auto Care odsłania wynik. Gdy żaden skan nie trwa, w [Auto Care](../Sources/MyCleanMacTool/RecoveryScreen.swift) można wybrać „Skanuj Maca”.

**W trakcie.** [Pełny podgląd](../Sources/MyCleanMacTool/AutoCareGraphic.swift) pokazuje ostatnią nazwę folderu otrzymaną od [skanera](../Sources/MyCleanMacTool/Scan.swift). Nazwa aktualizuje się automatycznie. Bardzo krótki odczyt może zakończyć się wcześniej. Animacja sygnalizuje pracę bez podawania procentów. Przy włączonym ograniczeniu ruchu nazwa pozostaje dostępna. „Anuluj” i Esc przerywają skan.

**Kolejny pomiar.** Podczas automatycznego skanu [pasek okna](../Sources/MyCleanMacTool/App.swift) pokazuje folder. Dotychczasowy wynik i szczegóły pozostają dostępne. „Pokaż skan” otwiera pełny podgląd z poprzednim szacunkiem. Anulowanie ponowienia przywraca listę z ostatniego udanego pomiaru. [Brak odczytu](../Sources/MyCleanMacTool/Monitor.swift) nie oznacza 0 B.

**Co zajmuje miejsce.** Kategorie są uporządkowane według rozmiaru. [Największe foldery](../Sources/MyCleanMacTool/AutoCareInspector.swift) łączą zapisane pozycje ze wszystkich kategorii. Rozwinięcie nazwy kategorii przy folderze wyjaśnia, co trzeba będzie pobrać lub zbudować ponownie. Przejście do Findera zakłada co najmniej jedno trafienie.

### Co sprawdzić w próbie z użytkownikiem

W syntetycznym wyniku 0.6.0 w jasnym i ciemnym motywie widać od razu przycisk skanu oraz 8,2 GB w trzech kategoriach. Zachowujemy tę hierarchię. Etykieta „Pokaż wszystkie” nie precyzowała, czy otwiera kategorie, czy foldery. To drobna przeszkoda w odnalezieniu funkcji (2/4, Nielsen nr 6). W 0.8.0 sprawdzamy etykietę „Największe foldery”. W kodzie 0.7.0 komunikat „Skanuję foldery…” nie wskazywał bieżącego folderu.

W oknie 1050 × 660 pkt poproś o wskazanie bieżącego folderu podczas skanu. Po ukończeniu poproś o podanie szacunku, największego folderu i skutku odtworzenia jego danych. Nie wymieniaj nazw przycisków. Powtórz z zapisanym wynikiem i ograniczeniem ruchu. Sprawdź anulowanie, powrót klawiszem Esc i możliwość ponowienia. Zapisz pierwszą akcję i poprawność odpowiedzi. Ocena animacji, klawiatury i VoiceOver wymaga uruchomienia aplikacji.

### Mapa skanu

Każda z czterech map pokazuje przejścia wychodzące z jednej sekcji. Ta sama litera zawsze wskazuje ten sam stan w wersji 0.8.0. Szary prostokąt oznacza stan, żółty romb wybór, a przerywana strzałka przejście między sekcjami. Koszt podano na każdej strzałce. W wierszach dotyczących anulowania pierwszego skanu nie ma wcześniejszego wyniku.

### Wejście i zakres

```mermaid
flowchart LR
  subgraph zone0["Wejście i zakres"]
    direction TB
    A{"A · Pierwszy start w Dostępach"}
    C["C · Auto Care bez skanu i wyniku"]
    L["L · Nie wybrano folderów"]
    M["M · Ustawienia skanu"]
  end
  subgraph zone1["Skan bez poprzedniego wyniku"]
    direction TB
    B["B · Skan w tle bez wcześniejszego wyniku"]
    D["D · Skan na żądanie"]
  end
  subgraph zone2["Wynik i foldery"]
    direction TB
    E{"E · Szacunek i kategorie"}
  end
  A -. "1 · Przejdź do Auto Care" .-> B
  A -. "1 · Pokaż trwający skan" .-> D
  A -. "1 · Przejdź do Auto Care po zakończeniu" .-> E
  C -. "1 · Skanuj Maca" .-> D
  L -->|"1 · Wybierz foldery"| M
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class B,C,D,L,M state
  class A,E decision
```

### Skan bez poprzedniego wyniku

```mermaid
flowchart LR
  subgraph zone0["Wejście i zakres"]
    direction TB
    K["K · Dostępy"]
    M["M · Ustawienia skanu"]
  end
  subgraph zone1["Skan bez poprzedniego wyniku"]
    direction TB
    B["B · Skan w tle bez wcześniejszego wyniku"]
    D["D · Skan na żądanie"]
    T["T · Widoczna nazwa bieżącego folderu"]
    I["I · Anulowano bez wyniku"]
    J["J · Brak trafień"]
    H["H · Brak odczytu"]
    P["P · Wynik częściowy"]
  end
  subgraph zone2["Wynik i foldery"]
    direction TB
    E{"E · Szacunek i kategorie"}
  end
  B -->|"0 · Skaner podał folder"| T
  B -. "0 · Są trafienia" .-> E
  B -->|"1 · Anuluj"| I
  B -->|"0 · Brak odczytu"| H
  B -->|"0 · Brak trafień"| J
  B -->|"0 · Niepełny odczyt"| P
  D -->|"0 · Skaner podał folder"| T
  D -. "0 · Są trafienia" .-> E
  D -->|"0 · Brak odczytu"| H
  D -->|"1 · Anuluj"| I
  D -->|"0 · Brak trafień"| J
  D -->|"0 · Niepełny odczyt"| P
  T -. "0 · Są trafienia" .-> E
  T -->|"1 · Anuluj lub Esc"| I
  H -. "1 · Sprawdź dostępy" .-> K
  I -->|"1 · Skanuj Maca"| D
  J -->|"1 · Skanuj Maca"| D
  P -. "1 · Sprawdź dostępy przy odmowie" .-> K
  P -. "1 · Zmień nakładające się foldery" .-> M
  P -. "0 · Jeśli są trafienia, widać też kategorie" .-> E
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class B,D,H,I,J,K,M,P,T state
  class E decision
```

### Wynik i foldery

```mermaid
flowchart LR
  subgraph zone2["Wynik i foldery"]
    direction TB
    E{"E · Szacunek i kategorie"}
    F["F · Foldery kategorii"]
    O{"O · Ranking folderów"}
    Q["Q · Skutek odtworzenia danych"]
    G["G · Lokalizacja w Finderze"]
  end
  subgraph zone3["Kolejny skan"]
    direction TB
    R{"R · Wynik i skan w tle na pasku"}
    N["N · Pełny podgląd z poprzednim szacunkiem"]
  end
  E -->|"1 · Wybierz kategorię"| F
  E -->|"1 · Największe foldery"| O
  E -. "1 · Skanuj Maca" .-> N
  E -. "0 · Monitoring rozpoczyna pomiar" .-> R
  F -->|"1 · Zamknij podgląd"| E
  F -->|"1 · Pokaż w Finderze"| G
  O -->|"1 · Zamknij podgląd"| E
  O -->|"1 · Pokaż w Finderze"| G
  O -->|"1 · Rozwiń nazwę kategorii"| Q
  Q -->|"1 · Zwiń opis"| O
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class F,G,N,Q state
  class E,O,R decision
```

### Kolejny skan

```mermaid
flowchart LR
  subgraph zone2["Wynik i foldery"]
    direction TB
    E{"E · Szacunek i kategorie"}
    O{"O · Ranking folderów"}
  end
  subgraph zone3["Kolejny skan"]
    direction TB
    R{"R · Wynik i skan w tle na pasku"}
    N["N · Pełny podgląd z poprzednim szacunkiem"]
    X["X · Anulowano, poprzedni wynik z listą"]
  end
  N -. "0 · Nowy wynik" .-> E
  N -->|"1 · Anuluj lub Esc"| X
  R -->|"1 · Pokaż skan"| N
  R -. "0 · Pomiar zakończony" .-> E
  R -. "1 · Największe foldery" .-> O
  R -->|"1 · Anuluj na pasku"| X
  X -. "1 · Największe foldery" .-> O
  X -->|"1 · Skanuj Maca"| N
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class N,X state
  class E,O,R decision
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | T | E | F | G | H | I | J | K | L | M | N | O | P | Q | R | X |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| B | · | · | · | · | 0 | 0 | · | · | 0 | 1 | 0 | · | · | · | · | · | 0 | · | · | · |
| C | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | 0 | · | · | 0 | 1 | 0 | · | · | · | · | · | 0 | · | · | · |
| T | · | · | · | · | · | 0 | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · |
| E | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | 1 | 1 | · | · | 0 | · |
| F | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · |
| I | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| J | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| K | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| L | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · |
| M | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| N | · | · | · | · | · | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 |
| O | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | 1 | · | · |
| P | · | · | · | · | · | 0 | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · |
| Q | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · |
| R | · | · | · | · | · | 0 | · | · | · | · | · | · | · | · | 1 | 1 | · | · | · | 1 |
| X | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | 1 | · | · | · | · |

## MyCleanMacTool 0.5.0

Model z [kodu wersji 0.5.0](https://github.com/SzymonPaczos/MyCleanMacTool/tree/033acf04bd7aa7cbe4844ebb3e34db5d63be0e59/Sources/MyCleanMacTool) i [testów skanu](https://github.com/SzymonPaczos/MyCleanMacTool/blob/033acf04bd7aa7cbe4844ebb3e34db5d63be0e59/tests/MyCleanMacToolTests/RecoveryScanTests.swift). Przy pierwszym uruchomieniu widać Dostępy. Skan działa już w tle. „Skanuj Maca” przechodzi do Przeglądu i dołącza do zadania. Przy kolejnym uruchomieniu po opuszczeniu przewodnika okno może od razu pokazać Przegląd.

Wynik dotyczy rozpoznanych pamięci podręcznych i plików kompilacji. Częściowy odczyt wystarcza do wyświetlenia szacunku. Gdy nie da się odczytać żadnego folderu, pojawia się ostrzeżenie. Ścieżka do Findera zakłada przynajmniej jedno trafienie z widoczną ścieżką. Ponowienie zostawia poprzedni szacunek na ekranie. Anulowanie w tabeli dotyczy skanu bez wcześniejszego wyniku. Wersja 0.5.0 pozwala rozwijać poszczególne kategorie. Brakuje w niej wspólnego rankingu folderów.

```mermaid
flowchart TD
  A["A · Pierwszy start w Dostępach"]
  B["B · Przegląd ze skanem w tle"]
  C["C · Przegląd bez wyniku i bez skanu"]
  D["D · Skan na żądanie"]
  E["E · Wynik z kategoriami"]
  F["F · Szczegóły kategorii"]
  G["G · Lokalizacja w Finderze"]
  H["H · Brak odczytu"]
  I["I · Anulowano"]
  J["J · Brak trafień"]
  K["K · Dostępy"]
  L["L · Nie wybrano folderów"]
  M["M · Ustawienia skanu"]
  N["N · Ponowny skan z poprzednim wynikiem"]
  P["P · Wynik częściowy"]
  A -->|"1 · Przejdź do przeglądu"| B
  A -->|"1 · Skanuj Maca"| D
  B -->|"1 · Dołącz przez Skanuj Maca"| D
  B -.->|"0 · Są trafienia"| E
  B -->|"1 · Anuluj na pasku stanu"| I
  B -.->|"0 · Brak trafień"| J
  C -->|"1 · Skanuj Maca"| D
  D -.->|"0 · Są trafienia"| E
  D -.->|"0 · Brak dostępu"| H
  D -->|"1 · Anuluj"| I
  D -.->|"0 · Brak trafień"| J
  D -.->|"0 · Odczyt części folderów"| P
  E -->|"1 · Rozwiń kategorię"| F
  E -->|"1 · Skanuj Maca"| N
  F -->|"1 · Zwiń kategorię"| E
  F -->|"1 · Pokaż w Finderze"| G
  H -->|"1 · Dostępy na pasku bocznym"| K
  I -->|"1 · Skanuj Maca"| D
  L -->|"1 · Wybierz foldery"| M
  N -.->|"0 · Nowy wynik"| E
  P -->|"1 · Dostępy na pasku bocznym"| K
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I | J | K | L | M | N | P |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · |
| B | · | · | · | 1 | 0 | · | · | · | 1 | 0 | · | · | · | · | · |
| C | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | · | · | 0 | 1 | 0 | · | · | · | · | 0 |
| E | · | · | · | · | · | 1 | · | · | · | · | · | · | · | 1 | · |
| F | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · |
| I | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · |
| J | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| K | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| L | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · |
| M | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| N | · | · | · | · | 0 | · | · | · | · | · | · | · | · | · | · |
| P | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · |

## CleanMyMac 5.7.5 · Smart Care

Obserwacja polskiej wersji 5.7.5 z Mac App Store. Na ekranie Smart Care klawisz Return wywołał „Skanuj”. Podczas skanu pojawił się przycisk „Zatrzymaj”. Po ponowieniu skanu wynik pięciu obszarów pojawił się automatycznie. Obserwacja dotyczy tej sesji z istniejącą konfiguracją. Nie wywołano „Zatrzymaj” ani „Uruchom”, więc nie znamy przebiegu anulowania ani wykonania zaleceń.

W wyniku przyciski „Przejrzyj” otwierają osobne moduły. W Czyszczeniu od razu widać kategorie, rozmiary, foldery i sumę zaznaczenia. Ten moduł odpowiada w tabeli szczegółom z folderami. W każdym z trzech sprawdzonych modułów „Wstecz” przywraca wynik. Przejście z gotowego wyniku do osobnej zakładki Czyszczenie i próba skanu wywołały pytanie o przerwanie pracy w innym module. Po anulowaniu i powrocie do Smart Care wynik pozostał dostępny. Nie sprawdzono przejścia do Findera ani wspólnego rankingu folderów. Aby ponowić skan, trzeba wybrać „Zacznij od nowa”, potwierdzić „Nowe skanowanie” i na ekranie początkowym wybrać „Skanuj”.

```mermaid
flowchart TD
  A["A · Ekran Smart Care"]
  B["B · Skan w toku z opcją Zatrzymaj"]
  C["C · Wynik pięciu obszarów"]
  D["D · Czyszczenie"]
  E["E · Wydajność"]
  F["F · Mój rozgardiasz"]
  G["G · Potwierdzenie ponowienia"]
  A -->|"1 · Skanuj przez Return"| B
  B -.->|"0 · Po zakończeniu bez pytań"| C
  C -->|"1 · Przejrzyj czyszczenie"| D
  C -->|"1 · Przejrzyj wydajność"| E
  C -->|"1 · Przejrzyj rozgardiasz"| F
  C -->|"1 · Zacznij od nowa"| G
  D -->|"1 · Wstecz"| C
  E -->|"1 · Wstecz"| C
  F -->|"1 · Wstecz"| C
  G -->|"1 · Nowe skanowanie"| A
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · |
| B | · | · | 0 | · | · | · | · |
| C | · | · | · | 1 | 1 | 1 | 1 |
| D | · | · | 1 | · | · | · | · |
| E | · | · | 1 | · | · | · | · |
| F | · | · | 1 | · | · | · | · |
| G | 1 | · | · | · | · | · | · |

## MyCleanMacTool 0.6.0 · Auto Care

Model z kodu wersji 0.6.0. W uruchomionej aplikacji zweryfikowano też otwarcie wspólnej listy, malejącą kolejność rozmiarów, szczegóły npm, powrót klawiszem Esc i ponowienie skanu z zachowaniem wcześniejszego wyniku. Przejście do Findera wynika z kodu. [Ekran wyniku](../Sources/MyCleanMacTool/RecoveryScreen.swift) otwiera [panel folderów](../Sources/MyCleanMacTool/AutoCareInspector.swift) dla jednej kategorii albo wszystkich kategorii razem. „Pokaż wszystkie” porządkuje zapisane foldery malejąco według rozmiaru. Skan zachowuje największe pozycje w każdej kategorii. Jeśli lista jest krótsza od pełnego zestawu, panel podaje obie liczby.

Zamknięcie panelu przywraca widok wyniku. Kolejny skan pozostawia poprzedni szacunek na ekranie. [Zasady skanowania](../Sources/MyCleanMacTool/Monitor.swift) pozwalają dołączyć do trwającego zadania tak samo jak w wersji 0.5.0. Zestawienie dotyczy podglądu, bez usuwania plików.

```mermaid
flowchart TD
  A["A · Pierwszy start w Dostępach"]
  B["B · Auto Care ze skanem w tle"]
  C["C · Auto Care bez wyniku i bez skanu"]
  D["D · Skan na żądanie"]
  E["E · Wynik z kategoriami"]
  F["F · Panel kategorii"]
  G["G · Lokalizacja w Finderze"]
  H["H · Brak odczytu"]
  I["I · Anulowano"]
  J["J · Brak trafień"]
  K["K · Dostępy"]
  L["L · Nie wybrano folderów"]
  M["M · Ustawienia skanu"]
  N["N · Ponowny skan z poprzednim wynikiem"]
  O["O · Wspólna lista folderów"]
  P["P · Wynik częściowy"]
  A -->|"1 · Przejdź do Auto Care"| B
  A -->|"1 · Skanuj Maca"| D
  B -->|"1 · Dołącz przez Skanuj Maca"| D
  B -.->|"0 · Są trafienia"| E
  B -->|"1 · Anuluj na górnym pasku"| I
  B -.->|"0 · Brak trafień"| J
  C -->|"1 · Skanuj Maca"| D
  D -.->|"0 · Są trafienia"| E
  D -.->|"0 · Brak dostępu"| H
  D -->|"1 · Anuluj"| I
  D -.->|"0 · Brak trafień"| J
  D -.->|"0 · Odczyt części folderów"| P
  E -->|"1 · Wybierz kategorię"| F
  E -->|"1 · Skanuj Maca"| N
  E -->|"1 · Pokaż wszystkie"| O
  F -->|"1 · Zamknij podgląd"| E
  F -->|"1 · Pokaż w Finderze"| G
  H -->|"1 · Dostępy przy ostrzeżeniu"| K
  I -->|"1 · Skanuj Maca"| D
  L -->|"1 · Wybierz foldery"| M
  N -.->|"0 · Nowy wynik"| E
  O -->|"1 · Zamknij podgląd"| E
  O -->|"1 · Pokaż w Finderze"| G
  P -->|"1 · Dostępy przy ostrzeżeniu"| K
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · |
| B | · | · | · | 1 | 0 | · | · | · | 1 | 0 | · | · | · | · | · | · |
| C | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | · | · | 0 | 1 | 0 | · | · | · | · | · | 0 |
| E | · | · | · | · | · | 1 | · | · | · | · | · | · | · | 1 | 1 | · |
| F | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · |
| I | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · |
| J | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| K | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| L | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · |
| M | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| N | · | · | · | · | 0 | · | · | · | · | · | · | · | · | · | · | · |
| O | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · |
| P | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py
python3 -B scripts/ux_flows.py --check
python3 -B tests/test_ux_flows.py
```
