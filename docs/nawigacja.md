# Nawigacja w MyCleanMacTool 0.9.0

Jak przejść od skoku zajętości dysku do folderu, który warto sprawdzić? Poniższe mapy opisują [kod okna i menu](../Sources/MyCleanMacTool/App.swift). To analiza kodu. Nie badano czasu wykonania ani tego, czy użytkownicy odnajdują działania bez podpowiedzi.

## Dokąd można przejść od razu

Każdą zakładkę otworzysz z paska bocznego lub z menu **Widok** w aktywnym oknie głównym. **⌃⌘S** pokazuje lub ukrywa pasek. **⌘,** otwiera Ustawienia. Kreator wyboru źródeł ma własną nawigację.

```mermaid
flowchart LR
  N["Pasek boczny lub menu Widok"]
  subgraph Disk["Dysk"]
    direction TB
    A["Auto Care"]
    B["Zajętość dysku"]
    C["Eksplorator folderów"]
    D["Projekty"]
  end
  subgraph Tools["Narzędzia"]
    direction TB
    E["Archiwum"]
    F["Autostart"]
  end
  subgraph System["System"]
    direction TB
    G["Monitoring"]
    H["Diagnostyka"]
    I["Dostępy"]
    J["Ustawienia"]
  end
  N --> A & B & C & D
  N --> E & F
  N --> G & H & I & J
  classDef entry fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
  classDef disk fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
  classDef tools fill:#ffedd5,stroke:#ea580c,color:#7c2d12
  classDef system fill:#cffafe,stroke:#0891b2,color:#164e63
  class N entry
  class A,B,C,D disk
  class E,F tools
  class G,H,I,J system
```

Kolory grupują zakładki tak jak pasek boczny. Przy pierwszym uruchomieniu otwierają się **Dostępy**, a [monitoring](../Sources/MyCleanMacTool/Monitor.swift) obejmuje dostępną część katalogu domowego. Po opuszczeniu Dostępów kolejne uruchomienie prowadzi do **Auto Care**. Aplikacja nie wymaga konta. Użytkownik osobno decyduje o dostępie do chronionych miejsc.

## Przejścia związane z zadaniem

Przerywana strzałka łączy różne grupy zakładek. Etykieta może oznaczać kilka działań. Eksplorator otwiera wskazany folder. Monitoring zachowuje okres z wykresu.

```mermaid
flowchart LR
  subgraph Disk["Dysk"]
    direction TB
    U["Zajętość dysku"]
    U -->|"Zmiany w folderach → wiersz"| X["Eksplorator folderów"]
    U -->|"Docker, npm i Git → Otwórz projekty"| P["Projekty"]
  end
  subgraph System["System"]
    direction TB
    M["Monitoring"]
    D["Diagnostyka"]
    A["Dostępy"]
    A -->|"Zmień foldery"| S["Ustawienia"]
  end
  U -. "Tabela pomiarów" .-> M
  P -. "Diagnostyka zmian i Time Machine" .-> D
  P -. "Sprawdź dostępy" .-> A
  A -. "Przejdź do Auto Care" .-> C["Auto Care"]
  C -. "Sprawdź dostępy" .-> A
  R["Archiwum"] -. "Sprawdź dostęp do dysku" .-> A
  classDef disk fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
  classDef tools fill:#ffedd5,stroke:#ea580c,color:#7c2d12
  classDef system fill:#cffafe,stroke:#0891b2,color:#164e63
  class U,X,P,C disk
  class R tools
  class M,D,A,S system
```

## Macierz dziewięciu tras

Jedno polecenie lub skrót kosztuje **1**, automatyczna reakcja **0**. Liczymy od podanego stanu, przy zwiniętych sekcjach. Pomijamy przewijanie, oczekiwanie i decyzje macOS. Koszt dotyczy opisanej drogi, nawet jeśli samą zakładkę da się otworzyć szybciej.

| Cel i stan początkowy | Kolejne działania | Rezultat | Koszt |
|---|---|---|---:|
| Sprawdzić dane z [wykresu](../Sources/MyCleanMacTool/Dashboard.swift) z próbkami | Tabela pomiarów | Monitoring z tym samym okresem | 1 |
| Zbadać folder z wybranego wahania z dwoma skanami | Zmiany w folderach → wiersz folderu | Eksplorator otwiera ostatni dostępny raport folderu, który może być nowszy niż wahanie | 2 |
| Przejść od wahania z dwoma skanami do bieżących zależności | Docker, npm i Git → Otwórz projekty | Projekty z najnowszego skanu | 2 |
| Porównać wolne miejsce z szacunkiem macOS, gdy jest bieżący pomiar w Zajętości dysku | Narzędzia i ustawienia → Diagnostyka APFS → Miejsce na ważne zapisy i pamięć wymiany | Szacunek albo informacja o jego braku | 3 |
| Sprawdzić migawki z [Projektów](../Sources/MyCleanMacTool/DevScreen.swift) | Diagnostyka zmian i Time Machine → Migawki Time Machine | [Diagnostyka](../Sources/MyCleanMacTool/Screens.swift) rozpoczyna odczyt migawek | 2 |
| Sprawdzić dostęp przy braku kategorii w Projektach | Sprawdź dostępy | Lista zakresów, bez automatycznego testu folderu | 1 |
| Poprawić zakres w [Dostępach](../Sources/MyCleanMacTool/AccessScreen.swift), gdy wybrany folder leży poza skanem | Zmień foldery | Ustawienia z wyborem folderów | 1 |
| Znaleźć test wolumenu w [Archiwum](../Sources/MyCleanMacTool/ArchiveScreen.swift) bez planu | Sprawdź dostęp do dysku → Test wolumenu | Widoczna akcja „Wybierz i sprawdź…” przed wyborem folderu | 2 |
| Otworzyć [wybór źródeł](../Sources/MyCleanMacTool/Setup.swift) z innej zakładki bez trwającego skanu | ⌘, → Wybierz źródła ponownie | Wybór między tym Makiem, dyskiem zewnętrznym lub oboma | 2 |

Podczas skanu do trwającego zadania możesz wrócić z innej zakładki przez **Skan w tle**, **Analiza archiwum** lub **Skan folderu** w pasku tytułowym. **⌘R** w Autostarcie odświeża wpisy, w pozostałych zakładkach odświeża pomiar dysku.

**Próba do przeprowadzenia.** Pokaż na fikcyjnych danych skok zajętości i późniejszy skan. Poproś o znalezienie folderu oraz wskazanie czasu jego pomiaru. Sprawdź, czy użytkownik odróżnia raport otwarty w Eksploratorze od danych historycznych w bilansie.

Szczegółowe mapy opisują [Auto Care od skanu do folderu](przejscia.md) i [Autostart od listy do wyjaśnienia](autostart-przejscia.md). Każda podaje wersję, której dotyczą pomiary.
