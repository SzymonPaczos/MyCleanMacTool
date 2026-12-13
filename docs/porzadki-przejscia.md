# Od wyniku Auto Care do Kosza i z powrotem

[Mapa skanowania](przejscia.md) · [Próby porządków](plan.md#pierwsze-porządki-w-auto-care)

**Zadanie.** Wybierz jeden plik pamięci podręcznej npm, sprawdź jego rozmiar oraz wpływ na instalację bez internetu. Po przeniesieniu sprawdź zmianę wolnego miejsca. Odnajdź wpis po ponownym uruchomieniu aplikacji i przywróć plik.

**Metoda.** Model z kodu SwiftUI i testów na danych tymczasowych. Liczymy polecenia w aplikacji (1) i przejścia automatyczne (0). Pomijamy czas, przewijanie, uruchomienie aplikacji, decyzje w oknach macOS i czynności w Finderze. Punktem startowym jest ukończony skan z kategorią npm, chyba że podano inny stan. Jedno polecenie pozwala zaznaczyć jeden plik albo wszystkie zweryfikowane pliki. Pierwsze uruchomienie i dostęp do wyniku opisuje osobna mapa skanowania.

| Scenariusz | MyCleanMacTool 0.13.0 · npm |
| --- | --- |
| Wynik → lista zweryfikowanych plików | **1** · C→D→E |
| Wynik → jeden plik przeniesiony do Kosza | **4** · C→D→E→H→I→J→L |
| Auto Care bez wyniku → ręczny skan → przeniesienie | **5** · A→B→C→D→E→H→I→J→L |
| Trwa skan w tle → po zakończeniu lista plików | **1** · B→C→D→E |
| Wynik → brak kwalifikujących się plików | **1** · C→D→F |
| Wynik → niedostępna lista | **1** · C→D→G |
| Sprawdzanie plików → anulowanie | **1** · D→S |
| Błąd odczytu → ponowienie → dostępna lista | **1** · G→D→E |
| Zaznaczenie → odświeżenie z pustym wyborem | **1** · H→D→E |
| Wynik → rezygnacja na ekranie potwierdzenia | **4** · C→D→E→H→I→H |
| Przenoszenie w toku → zatrzymanie przed przekazaniem do Kosza | **1** · J→R→K |
| Wynik → błąd podczas przenoszenia | **4** · C→D→E→H→I→J→K |
| Auto Care po restarcie → wpis w historii | **1** · A→L |
| Historia → przywrócenie | **2** · L→M→N→P |
| Auto Care po restarcie → przywrócenie | **3** · A→L→M→N→P |
| Historia → rezygnacja przed przywróceniem | **2** · L→M→L |
| Historia → konflikt przy przywracaniu | **2** · L→M→N→O |
| Odmowa dostępu do Kosza → nazwa folderu i pomoc | **1** · O→Q |
| Po przywróceniu → zamknięcie i start skanu | **1** · P→B |

## MyCleanMacTool 0.13.0 · npm

**Kiedy wolno wybrać pliki.** [Auto Care](../Sources/MyCleanMacTool/RecoveryScreen.swift) udostępnia „Posprzątaj npm…” po zakończeniu skanu. Przycisk otwiera [nowe sprawdzenie plików](../Sources/MyCleanMacTool/NPMCache.swift). Szacunek dla całej pamięci npm może być większy od sumy kwalifikujących się plików. [Panel](../Sources/MyCleanMacTool/NPMCleanupPanel.swift) zaczyna z pustym wyborem. Anulowanie potwierdzenia wraca do zaznaczenia. Odświeżenie je zeruje. Przy potwierdzeniu przeniesienia czerwony przycisk znajduje się po przeciwnej stronie niż polecenie otwierające podgląd.

**Jak odczytać wynik.** [Model operacji](../Sources/MyCleanMacTool/NPMCleanup.swift) oddziela rozmiar przeniesionych plików od zmiany wolnego miejsca na dysku. Przerwanie w trakcie pracy jest prośbą o zatrzymanie. Jeżeli pliki trafiły już do Kosza, sprawdź historię. [Historia porządków](../Sources/MyCleanMacTool/App.swift) pokazuje zapisany stan. Dopiero przywracanie sprawdza aktualne położenie i zawartość. W scenariuszach po restarcie zakładamy dostępny wpis oraz brak trwającego skanu.

**Co sprawdzić w próbie z użytkownikiem.** Najważniejsza przeszkoda to różnica między sumą zaznaczenia a odzyskanym miejscem. [Test bilansu](../tests/MyCleanMacToolTests/NPMCleanupTests.swift) obejmuje brak zmiany wolnego miejsca. Na danych testowych sprawdź, czy użytkownik potrafi wskazać obie wielkości i odnaleźć przywracanie bez podpowiedzi. [Próby przywracania](../tests/MyCleanMacToolTests/NPMTrashTests.swift) używają zastępczego Kosza.

Żółte romby oznaczają wybory. Przerywane strzałki prowadzą do innych sekcji. Każda mapa pokazuje przejścia wychodzące z jednej sekcji. W macierzy kropka oznacza brak bezpośredniego przejścia w modelu.

### Skan i sprawdzenie zawartości

```mermaid
flowchart LR
  subgraph zone0["Skan i sprawdzenie zawartości"]
    direction TB
    A["A · Auto Care bez trwającego skanu"]
    B["B · Skan Maca"]
    C["C · Wynik z kategorią npm"]
    D["D · Weryfikacja plików"]
    E{"E · Lista z pustym wyborem"}
    F["F · Brak kwalifikujących się plików"]
    G["G · Lista niedostępna"]
    S["S · Anulowano weryfikację"]
  end
  subgraph zone1["Wybór i przeniesienie"]
    direction TB
    H{"H · Wybrane pliki"}
  end
  subgraph zone2["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
  end
  A -->|"1 · Skanuj Maca"| B
  A -. "1 · Historia porządków" .-> L
  B -->|"0 · Wynik zawiera npm"| C
  C -->|"1 · Posprzątaj npm…"| D
  D -->|"0 · Znaleziono pliki"| E
  D -->|"0 · Brak plików"| F
  D -->|"0 · Błąd odczytu lub zakresu"| G
  D -->|"1 · Anuluj"| S
  G -->|"1 · Sprawdź ponownie"| D
  S -->|"1 · Sprawdź ponownie"| D
  F -->|"1 · Sprawdź ponownie"| D
  E -. "1 · Zaznacz plik lub wszystkie" .-> H
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class A,B,C,D,F,G,S state
  class E,H,L decision
```

### Wybór i przeniesienie

```mermaid
flowchart LR
  subgraph zone0["Skan i sprawdzenie zawartości"]
    direction TB
    D["D · Weryfikacja plików"]
    E{"E · Lista z pustym wyborem"}
  end
  subgraph zone1["Wybór i przeniesienie"]
    direction TB
    H{"H · Wybrane pliki"}
    I{"I · Potwierdzenie przeniesienia"}
    J["J · Przenoszenie"]
    K["K · Błąd lub przerwanie"]
    R["R · Zatrzymywanie przenoszenia"]
  end
  subgraph zone2["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
  end
  H -. "1 · Odznacz wszystkie" .-> E
  H -. "1 · Odśwież listę" .-> D
  H -->|"1 · Przenieś do Kosza…"| I
  I -->|"1 · Anuluj lub Esc"| H
  I -->|"1 · Przenieś do Kosza"| J
  J -. "0 · Wynik i saldo" .-> L
  J -->|"0 · Operacja nie powiodła się"| K
  J -->|"1 · Anuluj"| R
  R -->|"0 · Przerwano"| K
  R -. "0 · Pliki trafiły już do Kosza" .-> L
  K -. "1 · Pliki" .-> D
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class D,J,K,R state
  class E,H,I,L decision
```

### Historia i przywracanie

```mermaid
flowchart LR
  subgraph zone0["Skan i sprawdzenie zawartości"]
    direction TB
    B["B · Skan Maca"]
  end
  subgraph zone2["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
    M{"M · Potwierdzenie przywrócenia"}
    N["N · Przywracanie"]
    O["O · Konflikt lub brak dostępu"]
    P["P · Przywrócono pliki"]
    Q["Q · Nazwa folderu i pomoc"]
  end
  L -->|"1 · Przywróć…"| M
  M -->|"1 · Anuluj lub Esc"| L
  M -->|"1 · Przywróć"| N
  N -->|"0 · Wynik i saldo"| P
  N -->|"0 · Odmowa lub zajęta nazwa"| O
  O -->|"1 · Jak znaleźć w Koszu"| Q
  Q -->|"1 · Przywróć…"| M
  P -. "1 · Zamknij" .-> B
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class B,N,O,P,Q state
  class L,M decision
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P | Q | R | S |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · |
| B | · | · | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| C | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | 0 | 0 | · | · | · | · | · | · | · | · | · | · | · | 1 |
| E | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · |
| F | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| G | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | 1 | 1 | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · |
| I | · | · | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · |
| J | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · | · | · | 1 | · |
| K | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| L | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · |
| M | · | · | · | · | · | · | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · |
| N | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · |
| O | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · |
| P | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| Q | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · |
| R | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · | · | · | · | · |
| S | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](porzadki-przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py --cleanup
python3 -B scripts/ux_flows.py --cleanup --check
python3 -B tests/test_ux_flows.py
```
