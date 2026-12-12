# Autostart · od listy do wyjaśnienia

[Jak czytać wpisy i chronić dane](autostart.md) · [Mapa skanowania dysku](przejscia.md)

Liczymy działania w otwartym oknie z widocznym paskiem bocznym. **1** to wybór elementu, skrót klawiaturowy albo wpisanie całej wartości w aktywnym polu. **0** oznacza reakcję aplikacji. Koszty dotyczą wskazanego stanu początkowego. Pomijamy czas oczekiwania, przewijanie, zdobycie klucza API i odczyt odpowiedzi. To analiza kodu wersji 0.7.0. Nie przeprowadzono badania z użytkownikami.

Szary prostokąt oznacza stan, żółty romb wybór, a przerywana strzałka przejście między sekcjami. W macierzy kropka oznacza brak bezpośredniego przejścia w modelu.

| Scenariusz | MyCleanMacTool 0.7.0 |
| --- | --- |
| Pasek boczny → szczegóły pierwszego wpisu | **1** · A→B→C |
| Pasek boczny → brak dostępnych wpisów | **1** · A→B→D |
| Pusta lista → odświeżenie i znaleziony wpis | **1** · D→B→C |
| Szczegóły → inny widoczny wpis | **1** · C→C |
| Szczegóły → jeden pasujący wpis przez ⌘F | **2** · C→F→G→C |
| Szczegóły → brak trafień → wyczyszczenie filtra | **3** · C→F→G→H→C |
| Szczegóły → wpisanie i zapis własnej nazwy | **3** · C→J→K→L |
| Szczegóły bez aliasu → zapis propozycji | **2** · C→K→L |
| Własna nazwa → przywrócenie propozycji | **1** · L→C |
| Szczegóły → porzucenie wpisanego tekstu | **3** · C→J→K→C |
| Szczegóły → podgląd danych bez wysyłki | **1** · C→P |
| Szczegóły → podgląd → anulowanie | **2** · C→P→C |
| Szczegóły → skopiowanie pytania → anulowanie bez wysyłki | **3** · C→P→Q→C |
| Szczegóły → odpowiedź dostępnego modelu Apple | **2** · C→P→T→R |
| Szczegóły → odpowiedź OpenAI po wprowadzeniu klucza | **5** · C→P→O→I→V→W→R |
| Podgląd → wybór OpenAI i wpisanie klucza → anulowanie bez wysyłki | **4** · P→O→I→V→C |
| Trwa żądanie do OpenAI → przerwanie oczekiwania | **1** · W→C |
| Wpisany klucz → błąd OpenAI → powrót do szczegółów | **2** · V→W→E→C |
| Odpowiedź modelu → powrót do szczegółów | **1** · R→C |

## MyCleanMacTool 0.7.0

Źródłem są [pasek boczny](../Sources/MyCleanMacTool/App.swift), [lista i szczegóły](../Sources/MyCleanMacTool/StartupScreen.swift) oraz [okno zapytania](../Sources/MyCleanMacTool/StartupAskSheet.swift). Mapa obejmuje wybrane drogi jednej osoby. Zakładamy poprawną nazwę i dostępny model na ścieżkach zakończonych odpowiedzią. W przypadku OpenAI tylko przejście V → W może rozpocząć płatne żądanie.

```mermaid
flowchart LR
  subgraph zone0["Wyszukiwanie i wybór"]
    direction TB
    A["A · Pasek boczny"]
    B["B · Odczyt wpisów"]
    C["C · Lista i szczegóły wybranego wpisu"]
    D["D · Brak wpisów"]
    F["F · Aktywne wyszukiwanie"]
    G["G · Filtrowanie"]
    H["H · Brak trafień"]
  end
  subgraph zone1["Nazwa na Macu"]
    direction TB
    J["J · Aktywne pole nazwy"]
    K["K · Nowa nazwa do zapisania"]
    L["L · Własna nazwa zapisana"]
  end
  subgraph zone2["Opcjonalne wyjaśnienie"]
    direction TB
    P{"P · Podgląd danych i wybór modelu"}
    Q["Q · Pytanie w schowku"]
    T["T · Pytanie na Macu"]
    O["O · OpenAI · GPT-5 mini"]
    I["I · Aktywne pole klucza"]
    V{"V · Klucz wpisany, potwierdzić?"}
    W["W · Oczekiwanie na OpenAI"]
    E["E · Błąd OpenAI"]
    R["R · Propozycja modelu"]
  end
  A -->|"1 · Autostart"| B
  B -->|"0 · Są wpisy"| C
  B -->|"0 · Brak wyników"| D
  D -->|"1 · Odśwież · ⌘R"| B
  C -->|"1 · Klik lub strzałka na liście"| C
  C -->|"1 · Szukaj · ⌘F"| F
  F -->|"1 · Wpisz frazę"| G
  G -->|"0 · Dopasowanie"| C
  G -->|"0 · Brak dopasowania"| H
  H -->|"1 · Wyczyść wyszukiwanie"| C
  C -. "1 · Wybierz pole nazwy" .-> J
  J -->|"1 · Wpisz nazwę"| K
  C -. "1 · Użyj propozycji" .-> K
  K -->|"1 · Zapisz lub Return"| L
  K -. "1 · Esc w polu nazwy" .-> C
  L -. "1 · Przywróć" .-> C
  C -. "1 · Zapytaj AI" .-> P
  P -. "1 · Anuluj" .-> C
  P -->|"1 · Kopiuj pytanie"| Q
  Q -. "1 · Anuluj bez czyszczenia schowka" .-> C
  P -->|"1 · Zapytaj na Macu"| T
  T -->|"0 · Odpowiedź lokalna"| R
  T -->|"0 · Błąd modelu Apple"| P
  P -->|"1 · Wybierz OpenAI"| O
  O -->|"1 · Wybierz pole klucza"| I
  I -->|"1 · Wpisz klucz API"| V
  V -->|"1 · Wyślij do OpenAI"| W
  V -. "1 · Anuluj bez wysyłki" .-> C
  W -->|"0 · Odpowiedź OpenAI"| R
  W -->|"0 · Błąd żądania"| E
  W -. "1 · Przerwij oczekiwanie" .-> C
  E -. "1 · Anuluj" .-> C
  R -. "1 · Zamknij" .-> C
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class A,B,C,D,E,F,G,H,I,J,K,L,O,Q,R,T,W state
  class P,V decision
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | F | G | H | J | K | L | P | Q | T | O | I | V | W | E | R |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| B | · | · | 0 | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| C | · | · | 1 | · | 1 | · | · | 1 | 1 | · | 1 | · | · | · | · | · | · | · | · |
| D | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| F | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · |
| G | · | · | 0 | · | · | · | 0 | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| J | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · |
| K | · | · | 1 | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · |
| L | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| P | · | · | 1 | · | · | · | · | · | · | · | · | 1 | 1 | 1 | · | · | · | · | · |
| Q | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| T | · | · | · | · | · | · | · | · | · | · | 0 | · | · | · | · | · | · | · | 0 |
| O | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · |
| I | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · |
| V | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · |
| W | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 0 | 0 |
| E | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| R | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](autostart-przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py --startup
python3 -B scripts/ux_flows.py --startup --check
python3 -B tests/test_ux_flows.py
```
