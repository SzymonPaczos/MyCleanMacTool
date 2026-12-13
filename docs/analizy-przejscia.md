# Od skanu do zapisanej oceny

[Zakres danych i zgoda](agenci.md#asystent-skanu)

Model z kodu SwiftUI i testów sesji. Liczymy polecenia w aplikacji (1) i przejścia automatyczne (0). W obu wersjach zakładamy dostępnego Codexa i działający monitoring folderów. Brak funkcji oznaczamy kreską. Nie mierzymy czasu ani zrozumienia treści.

| Scenariusz | 0.11.0 | 0.12.0 |
| --- | --- | --- |
| Główne okno → zgoda na kolejne analizy | **3** · A→B→C→D | **3** · A→B→C→D |
| Główne okno → rezygnacja przed wysyłką | **3** · A→B→C→B | **3** · A→B→C→B |
| Nowy skan w czasie obserwacji → gotowa ocena | **0** · E→F | **0** · E→F |
| Skan podczas innej oceny → gotowa ocena tego skanu | — | **0** · H→I→F |
| Po restarcie → poprzednia ocena w panelu | — | **1** · J→B |
| Główne okno → zatrzymanie | **1** · D→G | **1** · D→G |
| Błąd w panelu → ponowna ocena | — | **1** · K→L→F |

## 0.11.0

Wersja [z obserwacją czasową](https://github.com/SzymonPaczos/MyCleanMacTool/tree/20c1dd5) wymagała otwartego okna. Czwarty skan lub upływ 30 minut wymagał kolejnego włączenia. Skan podczas odpowiedzi był pomijany.

```mermaid
flowchart TD
  A["A · Okno"]
  B["B · Asystent"]
  C["C · Pytanie o zgodę"]
  D["D · Obserwacja"]
  E["E · Skan"]
  F["F · Ocena w pamięci"]
  G["G · Wyłączona"]
  A -->|"1 · Asystent"| B
  B -->|"1 · Obserwuj skany"| C
  C -->|"1 · Włącz na 30 minut"| D
  C -->|"1 · Anuluj"| B
  D -.->|"0 · Pomiar"| E
  E -.->|"0 · Odpowiedź"| F
  D -->|"1 · Zatrzymaj"| G
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · |
| B | · | · | 1 | · | · | · | · |
| C | · | 1 | · | 1 | · | · | · |
| D | · | · | · | · | 0 | · | 1 |
| E | · | · | · | · | · | 0 | · |
| F | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · |

## 0.12.0

Po pierwszej zgodzie [monitor](../Sources/MyCleanMacTool/Monitor.swift) przekazuje każdy udany skan. [Sesja](../Sources/MyCleanMacTool/AdvisorSession.swift) zachowuje kolejność i pilnuje zakresu. W [panelu](../Sources/MyCleanMacTool/AdvisorPanel.swift) najnowsza analiza otwiera listę. Dostępy, brak odczytu i przerwanie skanu opisuje [mapa skanowania](przejscia.md). Próba z użytkownikiem powinna sprawdzić, czy potrafi znaleźć starszy raport i zatrzymać wysyłkę bez kasowania ocen.

```mermaid
flowchart TD
  A["A · Okno"]
  B["B · Analizy"]
  C["C · Pytanie o zgodę"]
  D["D · Stałe analizy"]
  E["E · Skan"]
  F["F · Ocena w historii"]
  G["G · Wyłączone"]
  H["H · Skan podczas analizy"]
  I["I · Kolejka"]
  J["J · Po restarcie"]
  K["K · Błąd"]
  L["L · Ponowienie"]
  A -->|"1 · Asystent"| B
  B -->|"1 · Analizuj każdy skan"| C
  C -->|"1 · Włącz analizy"| D
  C -->|"1 · Anuluj"| B
  D -.->|"0 · Pomiar"| E
  E -.->|"0 · Odpowiedź"| F
  H -.->|"0 · Zapisz w kolejce"| I
  I -.->|"0 · Analiza po poprzedniej"| F
  D -->|"1 · Zatrzymaj"| G
  J -->|"1 · Asystent"| B
  E -.->|"0 · Brak odpowiedzi"| K
  K -->|"1 · Ponów analizę"| L
  L -.->|"0 · Odpowiedź"| F
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I | J | K | L |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · | · | · | · | · | · |
| B | · | · | 1 | · | · | · | · | · | · | · | · | · |
| C | · | 1 | · | 1 | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | · | 1 | · | · | · | · | · |
| E | · | · | · | · | · | 0 | · | · | · | · | 0 | · |
| F | · | · | · | · | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | · | · | · | · | · | 0 | · | · | · |
| I | · | · | · | · | · | 0 | · | · | · | · | · | · |
| J | · | 1 | · | · | · | · | · | · | · | · | · | · |
| K | · | · | · | · | · | · | · | · | · | · | · | 1 |
| L | · | · | · | · | · | 0 | · | · | · | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](analizy-przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py --advisor
python3 -B scripts/ux_flows.py --advisor --check
python3 -B tests/test_ux_flows.py
```
