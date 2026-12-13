# Klasyczny pasek i Miejsca · MyCleanMacTool 0.10.0

[Zadania i plan próby](nawigacja.md) · [Kod paska](../Sources/MyCleanMacTool/App.swift)

Każde zadanie zaczyna się w Auto Care z widocznym paskiem i bez trwającego skanu. Liczbę kliknięć ustaliliśmy na podstawie kodu. Pomijamy skróty i przewijanie. Nie mierzyliśmy czasu ani nie prowadziliśmy prób z użytkownikami. Zakładamy gotowy wykres za 24 godziny, wynik npm, ostatnią odmowę odczytu iCloud Drive oraz dwa podłączone nośniki bez planu. W zadaniu z archiwum kończymy na otwarciu okna wyboru folderu. Kropka w macierzy oznacza brak bezpośredniej krawędzi w modelu.

| Scenariusz | Klasyczny pasek | Miejsca |
| --- | --- | --- |
| Zobaczyć wykres zajętości z 24 godzin | **1** · A→B | **1** · A→B |
| Otworzyć listę wpisów autostartu | **1** · A→C | **2** · A→B→C |
| Sprawdzić rozmiar zależności npm po skanie | **1** · A→D | **1** · A→D |
| Otworzyć stan dostępu do lokalnych kopii iCloud Drive | **2** · A→E→F | **1** · A→F |
| Rozpocząć wybór folderu do uporządkowania | **2** · A→G→H | **2** · A→G→H |
| Otworzyć ustawienia częstotliwości pomiarów | **1** · A→I | **1** · A→I |

## Klasyczny pasek

Pasek zawiera dziesięć dawnych zakładek. W [Dostępach](../Sources/MyCleanMacTool/AccessScreen.swift) początkowo wybrano Pobrane. Z [Archiwum](../Sources/MyCleanMacTool/ArchiveScreen.swift) otwieramy ogólne okno wyboru folderu. Dopiero w tym oknie wskażemy nośnik.

```mermaid
flowchart TD
  A["A · Auto Care"]
  B["B · Wykres"]
  C["C · Lista wpisów"]
  D["D · Rozmiary zależności"]
  E["E · Dostępy"]
  F["F · Stan iCloud Drive"]
  G["G · Archiwum"]
  H["H · Wybór folderu"]
  I["I · Harmonogram"]
  A -->|"1 · Zajętość dysku"| B
  A -->|"1 · Autostart"| C
  A -->|"1 · Projekty"| D
  A -->|"1 · Dostępy"| E
  E -->|"1 · iCloud Drive"| F
  A -->|"1 · Archiwum"| G
  G -->|"1 · Zaproponuj porządek…"| H
  A -->|"1 · Ustawienia"| I
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | 1 | 1 | 1 | · | 1 | · | 1 |
| B | · | · | · | · | · | · | · | · | · |
| C | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | · | · | · | · | · |
| E | · | · | · | · | · | 1 | · | · | · |
| F | · | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | · | 1 | · |
| H | · | · | · | · | · | · | · | · | · |
| I | · | · | · | · | · | · | · | · | · |

## Miejsca

[Projekty są domyślnie przypięte](../Sources/MyCleanMacTool/Places.swift). Po odpięciu można je otworzyć przez Maca w dwóch krokach (A→B→D). Na notebooku zamiast „Ten Mac” widać „MacBook”. [iCloud Drive](../Sources/MyCleanMacTool/CloudSpace.swift) pokazuje stan lokalny. [Wybór dysku](../Sources/MyCleanMacTool/ExternalSpace.swift) poprzedza otwarcie okna wyboru folderu na tym nośniku.

```mermaid
flowchart TD
  A["A · Auto Care"]
  B["B · Wykres"]
  C["C · Lista wpisów"]
  D["D · Rozmiary zależności"]
  F["F · Stan iCloud Drive"]
  G["G · Wybrany dysk"]
  H["H · Wybór folderu"]
  I["I · Harmonogram"]
  A -->|"1 · Ten Mac"| B
  B -->|"1 · Autostart"| C
  A -->|"1 · Projekty w Ulubionych"| D
  B -->|"1 · Projekty"| D
  A -->|"1 · iCloud Drive"| F
  A -->|"1 · Nazwa dysku"| G
  G -->|"1 · Zaproponuj porządek…"| H
  A -->|"1 · Ustawienia"| I
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | F | G | H | I |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | 1 | 1 | 1 | · | 1 |
| B | · | · | 1 | 1 | · | · | · | · |
| C | · | · | · | · | · | · | · | · |
| D | · | · | · | · | · | · | · | · |
| F | · | · | · | · | · | · | · | · |
| G | · | · | · | · | · | · | 1 | · |
| H | · | · | · | · | · | · | · | · |
| I | · | · | · | · | · | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](miejsca-przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py --places
python3 -B scripts/ux_flows.py --places --check
python3 -B tests/test_ux_flows.py
```
