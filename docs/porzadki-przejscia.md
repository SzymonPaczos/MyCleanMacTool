# Od wyniku Auto Care do Kosza i z powrotem

[Mapa skanowania](przejscia.md) · [Próby porządków](plan.md#pierwsze-porządki-w-auto-care)

**Zadanie.** Wybierz jeden plik pamięci podręcznej npm, sprawdź jego rozmiar oraz wpływ na instalację bez internetu. Po przeniesieniu sprawdź zmianę wolnego miejsca. Odnajdź wpis po ponownym uruchomieniu aplikacji i przywróć plik.

**Metoda.** Model z kodu SwiftUI i testów na danych tymczasowych. Liczymy polecenia w aplikacji (1) i przejścia automatyczne (0). Pomijamy czas, przewijanie, uruchomienie aplikacji, decyzje w oknach macOS i czynności w Finderze. Punktem startowym jest ukończony skan z kategorią npm, chyba że podano inny stan. Jedno polecenie pozwala zaznaczyć jeden plik albo wszystkie zweryfikowane pliki. Pierwsze uruchomienie i dostęp do wyniku opisuje osobna mapa skanowania.

**Porównanie.** Wersja 0.13.0 pokazuje zwykły przebieg. W wariancie 0.14.0 zakładamy włączoną ocenę przed rozpoczęciem zadania, poza scenariuszami konfiguracji. Liczby wynikają z modelu przejść. Nie mierzono czasu pracy ani skuteczności decyzji. Wybór dostawcy liczymy oddzielnie. Kreska oznacza, że dany wariant nie oferuje tej funkcji.

| Scenariusz | MyCleanMacTool 0.13.0 · npm | MyCleanMacTool 0.14.0 · npm z oceną |
| --- | --- | --- |
| Wynik → lista zweryfikowanych plików | **1** · C→D→E | **1** · C→D→E |
| Wynik → jeden plik przeniesiony do Kosza | **4** · C→D→E→H→I→J→L | **5** · C→D→E→H→I→I1→I2→J→L |
| Auto Care bez wyniku → ręczny skan → przeniesienie | **5** · A→B→C→D→E→H→I→J→L | **6** · A→B→C→D→E→H→I→I1→I2→J→L |
| Trwa skan w tle → po zakończeniu lista plików | **1** · B→C→D→E | **1** · B→C→D→E |
| Wynik → brak kwalifikujących się plików | **1** · C→D→F | **1** · C→D→F |
| Wynik → niedostępna lista | **1** · C→D→G | **1** · C→D→G |
| Sprawdzanie plików → anulowanie | **1** · D→S | **1** · D→S |
| Błąd odczytu → ponowienie → dostępna lista | **1** · G→D→E | **1** · G→D→E |
| Zaznaczenie → odświeżenie z pustym wyborem | **1** · H→D→E | **1** · H→D→E |
| Wynik → rezygnacja na ekranie potwierdzenia | **4** · C→D→E→H→I→H | **4** · C→D→E→H→I→H |
| Przenoszenie w toku → zatrzymanie przed przekazaniem do Kosza | **1** · J→R→K | **1** · J→R→K |
| Wynik → błąd podczas przenoszenia | **4** · C→D→E→H→I→J→K | **5** · C→D→E→H→I→I1→I2→J→K |
| Auto Care po restarcie → wpis w historii | **1** · A→L | **1** · A→L |
| Historia → przywrócenie | **2** · L→M→N→P | **3** · L→M→M1→M2→N→P |
| Auto Care po restarcie → przywrócenie | **3** · A→L→M→N→P | **4** · A→L→M→M1→M2→N→P |
| Historia → rezygnacja przed przywróceniem | **2** · L→M→L | **2** · L→M→L |
| Historia → konflikt przy przywracaniu | **2** · L→M→N→O | **3** · L→M→M1→M2→N→O |
| Odmowa dostępu do Kosza → nazwa folderu i pomoc | **1** · O→Q | **1** · O→Q |
| Po przywróceniu → zamknięcie i start skanu | **1** · P→B | **1** · P→B |
| Auto Care → wybór Codex lub Claude | — | **2** · A→T→U |
| Auto Care → wyłączenie ocen operacji | — | **2** · A→T→V |
| Podgląd przeniesienia → odmowa → powrót do wyboru | — | **2** · I→I1→I3→H |
| Podgląd przywracania → odmowa → powrót do historii | — | **2** · M→M1→M3→L |
| Podgląd przeniesienia → błąd oceny → ponowienie → zgoda | — | **2** · I→I1→I4→I1→I2 |
| Podgląd przywracania → błąd oceny → ponowienie → zgoda | — | **2** · M→M1→M4→M1→M2 |
| Anulowanie trwającej oceny przeniesienia | — | **1** · I1→H |
| Anulowanie trwającej oceny przywracania | — | **1** · M1→L |
| Podgląd przeniesienia → zgoda → rezygnacja | — | **2** · I→I1→I2→H |
| Podgląd przywracania → zgoda → rezygnacja | — | **2** · M→M1→M2→L |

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

## MyCleanMacTool 0.14.0 · npm z oceną

**Przed zmianą plików.** W [Ustawieniach](../Sources/MyCleanMacTool/Setup.swift) w sekcji „Tryb deweloperski” wybierz Codex lub Claude. Na [podglądzie operacji](../Sources/MyCleanMacTool/NPMCleanupPanel.swift) przeczytaj, kto oceni plan i jakie dane otrzyma. Wybierz „Poproś o ocenę”. Obie operacje wymagają osobnych ocen.

**Decyzja.** Po pozytywnej ocenie użytkownik nadal może anulować albo osobno wybrać „Przenieś do Kosza” lub „Przywróć”. [Lokalne kontrole](../Sources/MyCleanMacTool/NPMCleanup.swift) pozostają aktywne. Odmowa i brak poprawnej odpowiedzi blokują wykonanie. Po błędzie można ponowić prośbę.

**Próba z użytkownikiem.** Każda operacja wymaga jednego dodatkowego polecenia. Sprawdź na danych tymczasowych, czy po pozytywnej ocenie użytkownik wie, że pliki są nadal na miejscu, i potrafi zrezygnować. Poproś go też o odróżnienie odmowy od błędu połączenia.

### Konfiguracja ocen

```mermaid
flowchart LR
  subgraph zone0["Konfiguracja ocen"]
    direction TB
    T{"T · Ustawienia · tryb deweloperski"}
    U["U · Wybrano dostawcę"]
    V["V · Oceny operacji wyłączone"]
  end
  T -->|"1 · Codex lub Claude"| U
  T -->|"1 · Wyłączona"| V
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class U,V state
  class T decision
```

### Skan i sprawdzenie zawartości

```mermaid
flowchart LR
  subgraph zone0["Konfiguracja ocen"]
    direction TB
    T{"T · Ustawienia · tryb deweloperski"}
  end
  subgraph zone1["Skan i sprawdzenie zawartości"]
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
  subgraph zone2["Wybór i przeniesienie"]
    direction TB
    H{"H · Wybrane pliki"}
  end
  subgraph zone3["Historia i przywracanie"]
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
  A -. "1 · Ustawienia" .-> T
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class A,B,C,D,F,G,S state
  class E,H,L,T decision
```

### Wybór i przeniesienie

```mermaid
flowchart LR
  subgraph zone1["Skan i sprawdzenie zawartości"]
    direction TB
    D["D · Weryfikacja plików"]
    E{"E · Lista z pustym wyborem"}
  end
  subgraph zone2["Wybór i przeniesienie"]
    direction TB
    H{"H · Wybrane pliki"}
    I{"I · Podgląd przeniesienia"}
    J["J · Przenoszenie"]
    K["K · Błąd lub przerwanie"]
    R["R · Zatrzymywanie przenoszenia"]
  end
  subgraph zone3["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
  end
  subgraph zone4["Ocena przeniesienia"]
    direction TB
    I1["I1 · Ocena przeniesienia"]
  end
  H -. "1 · Odznacz wszystkie" .-> E
  H -. "1 · Odśwież listę" .-> D
  H -->|"1 · Przenieś do Kosza…"| I
  I -->|"1 · Anuluj lub Esc"| H
  J -. "0 · Wynik i saldo" .-> L
  J -->|"0 · Operacja nie powiodła się"| K
  J -->|"1 · Anuluj"| R
  R -->|"0 · Przerwano"| K
  R -. "0 · Pliki trafiły już do Kosza" .-> L
  K -. "1 · Pliki" .-> D
  I -. "1 · Poproś o ocenę" .-> I1
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class D,I1,J,K,R state
  class E,H,I,L decision
```

### Historia i przywracanie

```mermaid
flowchart LR
  subgraph zone1["Skan i sprawdzenie zawartości"]
    direction TB
    B["B · Skan Maca"]
  end
  subgraph zone3["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
    M{"M · Podgląd przywracania"}
    N["N · Przywracanie"]
    O["O · Konflikt lub brak dostępu"]
    P["P · Przywrócono pliki"]
    Q["Q · Nazwa folderu i pomoc"]
  end
  subgraph zone5["Ocena przywracania"]
    direction TB
    M1["M1 · Ocena przywracania"]
  end
  L -->|"1 · Przywróć…"| M
  M -->|"1 · Anuluj lub Esc"| L
  N -->|"0 · Wynik i saldo"| P
  N -->|"0 · Odmowa lub zajęta nazwa"| O
  O -->|"1 · Jak znaleźć w Koszu"| Q
  Q -->|"1 · Przywróć…"| M
  P -. "1 · Zamknij" .-> B
  M -. "1 · Poproś o ocenę" .-> M1
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class B,M1,N,O,P,Q state
  class L,M decision
```

### Ocena przeniesienia

```mermaid
flowchart LR
  subgraph zone2["Wybór i przeniesienie"]
    direction TB
    H{"H · Wybrane pliki"}
    J["J · Przenoszenie"]
  end
  subgraph zone4["Ocena przeniesienia"]
    direction TB
    I1["I1 · Ocena przeniesienia"]
    I2{"I2 · Można potwierdzić przeniesienie"}
    I3["I3 · Odmowa przeniesienia"]
    I4{"I4 · Błąd oceny przeniesienia"}
  end
  I2 -. "1 · Przenieś do Kosza" .-> J
  I1 -->|"0 · Pozytywna ocena"| I2
  I1 -->|"0 · Odmowa"| I3
  I1 -->|"0 · Brak poprawnej odpowiedzi"| I4
  I4 -->|"1 · Spróbuj ponownie"| I1
  I1 -. "1 · Anuluj" .-> H
  I3 -. "1 · Anuluj" .-> H
  I4 -. "1 · Anuluj" .-> H
  I2 -. "1 · Anuluj" .-> H
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class I1,I3,J state
  class H,I2,I4 decision
```

### Ocena przywracania

```mermaid
flowchart LR
  subgraph zone3["Historia i przywracanie"]
    direction TB
    L{"L · Historia z wpisem do przywrócenia"}
    N["N · Przywracanie"]
  end
  subgraph zone5["Ocena przywracania"]
    direction TB
    M1["M1 · Ocena przywracania"]
    M2{"M2 · Można potwierdzić przywrócenie"}
    M3["M3 · Odmowa przywracania"]
    M4{"M4 · Błąd oceny przywracania"}
  end
  M2 -. "1 · Przywróć" .-> N
  M1 -->|"0 · Pozytywna ocena"| M2
  M1 -->|"0 · Odmowa"| M3
  M1 -->|"0 · Brak poprawnej odpowiedzi"| M4
  M4 -->|"1 · Spróbuj ponownie"| M1
  M1 -. "1 · Anuluj" .-> L
  M3 -. "1 · Anuluj" .-> L
  M4 -. "1 · Anuluj" .-> L
  M2 -. "1 · Anuluj" .-> L
  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a
  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f
  class M1,M3,N state
  class L,M2,M4 decision
```

### Macierz przejść bezpośrednich

| Z ↓ / Do → | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P | Q | R | S | T | U | V | I1 | I2 | I3 | I4 | M1 | M2 | M3 | M4 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | · | 1 | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · |
| B | · | · | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| C | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| D | · | · | · | · | 0 | 0 | 0 | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · |
| E | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| F | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| G | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| H | · | · | · | 1 | 1 | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| I | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · |
| J | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · |
| K | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| L | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| M | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · |
| N | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| O | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · |
| P | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| Q | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| R | · | · | · | · | · | · | · | · | · | · | 0 | 0 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| S | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| T | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | 1 | · | · | · | · | · | · | · | · |
| U | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| V | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| I1 | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 0 | 0 | 0 | · | · | · | · |
| I2 | · | · | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| I3 | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| I4 | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · |
| M1 | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 0 | 0 | 0 |
| M2 | · | · | · | · | · | · | · | · | · | · | · | 1 | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| M3 | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · | · |
| M4 | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · | · | · | · | · | · | · | · | · | · | · | · | 1 | · | · | · |

## Aktualizacja

Edytuj [graf i scenariusze](porzadki-przejscia.json). Każde przejście zawiera stan początkowy, stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.

```sh
python3 -B scripts/ux_flows.py --cleanup
python3 -B scripts/ux_flows.py --cleanup --check
python3 -B tests/test_ux_flows.py
```
