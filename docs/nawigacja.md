# Nawigacja w MyCleanMacTool 0.10.0

**Wersja testowa.** Układ według miejsc jest już dostępny i domyślnie włączony. Wybierz **MacBook** lub **Ten Mac**, aby otworzyć wykres zajętości. Obok znajdziesz Foldery, Projekty i Autostart. **Projekty** są też domyślnie przypięte do Ulubionych. W [menu Widok](../Sources/MyCleanMacTool/App.swift) służy do tego opcja **Przypnij Projekty**.

Aby przywrócić pasek z dziesięcioma zakładkami, wyłącz **Widok › Grupuj według miejsc**. Obie opcje są też w menu „Opcje paska bocznego”. W obu układach menu Widok zawiera wszystkie zakładki, w tym iCloud Drive i Dyski zewnętrzne.

## Miejsca i powiązane działania

```mermaid
flowchart LR
  P["Pasek boczny"] --> A["Auto Care"]
  P --> M["MacBook lub Ten Mac"]
  subgraph Mac["Widoki Maca"]
    direction TB
    U["Zajętość"]
    F["Foldery"]
    D["Projekty"]
    S["Autostart"]
    U -->|"Tabela pomiarów"| T["Monitoring"]
    U --> H["Diagnostyka"]
  end
  M -->|"Domyślnie"| U
  M --> F & D & S
  P -. "Ulubione" .-> D
  P --> C["iCloud Drive · Na tym Macu"]
  C -->|"Po włączeniu dostępu"| R["Zmierz lokalne kopie"]
  C -. "Przejdź do Dostępów" .-> X["Dostępy"]
  P --> E["Nazwa podłączonego dysku"]
  E --> B["Przejrzyj foldery…"]
  E --> K["Zaproponuj porządek…"]
  P --> X
  P --> Y["Ustawienia"]
  classDef entry fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
  classDef local fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
  classDef source fill:#ffedd5,stroke:#ea580c,color:#7c2d12
  class P,A,X,Y entry
  class M,U,F,D,S,T,H local
  class C,R,E,B,K source
```

Przerywane strzałki pokazują skróty. [iCloud Drive](../Sources/MyCleanMacTool/CloudSpace.swift) mierzy lokalne kopie na żądanie. Są już częścią zajętości Maca. Po wybraniu [dysku zewnętrznego](../Sources/MyCleanMacTool/ExternalSpace.swift) wskazujesz folder do odczytu lub przygotowania planu. Sam wybór miejsca nie uruchamia skanu.

## Sześć zadań w wersji testowej

Liczby wynikają z [kodu paska i zakładek](../Sources/MyCleanMacTool/Places.swift). Zaczynamy w Auto Care z widocznym paskiem, bez aktywnego skanu. Przyjmujemy te same przykładowe dane w obu układach, okres 24 godzin, przypięte Projekty i początkowo wybrane Pobrane w Dostępach. Liczymy kliknięcia do celu bez przewijania i decyzji macOS.

| Cel | Według miejsc | Poprzedni pasek |
|---|---|---|
| Znaleźć skok zajętości na wykresie | **1** · MacBook lub Ten Mac | **1** · Zajętość dysku |
| Otworzyć listę usług w tle | **2** · MacBook lub Ten Mac → Autostart | **1** · Autostart |
| Sprawdzić rozmiar zależności npm po skanie | **1** · Projekty | **1** · Projekty |
| Rozpoznać wcześniejszą odmowę dostępu do lokalnych kopii, bez wyniku skanu | **1** · iCloud Drive | **2** · Dostępy → iCloud Drive |
| Otworzyć wybór folderu do uporządkowania na jednym z dwóch dysków, bez planu | **2** · nazwa dysku → Zaproponuj porządek… | **2** · Archiwum → Zaproponuj porządek… |
| Znaleźć harmonogram pomiarów | **1** · Ustawienia | **1** · Ustawienia |

Po odpięciu Projektów droga z Auto Care wydłuża się do dwóch kliknięć przez Maca. W przypadku iCloud pierwszy ekran pokazuje stan odmowy. Szczegóły testu otwiera drugie kliknięcie w „Przejdź do Dostępów”.

**Pilotaż z pięcioma osobami pozostaje przed nami.** W obu układach tej samej wersji sprawdzimy [zadania bez podpowiedzi i kryteria decyzji](#jak-sprawdzić-wariant-przed-wdrożeniem). Poniżej zachowujemy opis 0.9.0 i pierwotny projekt porównania. Różnica względem projektu dotyczy m.in. domyślnego przypięcia Projektów.

---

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

---

## Nawigacja według miejsc

**Wariant po 0.9.0, bez wdrożenia.** W [projekcie macOS](projekt-macos.md) rozważaliśmy skrócenie listy funkcji do siedmiu pozycji. Poniższy wariant zaczyna się od pytania „Gdzie są moje dane?”. Zachowuje Auto Care jako szybki start i przenosi wybór zadania do konkretnego miejsca.

| Proponowany pasek boczny | Dokąd trafią obecne zakładki |
|---|---|
| **Auto Care** | **Auto Care** z dotychczasowym skanem Maca i rankingiem folderów. |
| **Ten Mac** · np. MacBook | Domyślnie „Zajętość” (obecna **Zajętość dysku**). Z wykresu przejdziesz do tabeli pomiarów (**Monitoring**) i szczegółów bilansu (**Diagnostyka**). Obok „Zajętości” znajdą się „Foldery” (obecny **Eksplorator folderów**), **Projekty** i **Autostart**. |
| **iCloud Drive · na tym Macu** | Nowe wejście do lokalnych kopii. Pokaż stan odczytu z [Dostępów](../Sources/MyCleanMacTool/Access.swift) i przejście do „Folderów”. Wielkość lokalnych kopii nie określa wykorzystania konta. |
| **Każdy dysk osobno** · nazwa wolumenu | „Foldery” dla tego dysku i **Archiwum** z akcją „Zaproponuj porządek…” od razu przy nazwie dysku. Po odłączeniu pokaż czas ostatniego odczytu i zablokuj nowy skan do ponownego podłączenia. |
| **Narzędzia** · stała sekcja u dołu | **Dostępy** i **Ustawienia** jako dwa widoczne odnośniki. Zachowaj ⌘, oraz bezpośrednie polecenia w menu Widok. |

Wybór miejsca nie powinien sam uruchamiać skanu ani prośby o zgodę. Zachowaj przy powrocie wybrany dysk, okres i wahanie. Po przejściu z bilansu do folderu pokaż czas obu odczytów, jeśli raport jest nowszy niż badane zdarzenie. Lokalnych danych iCloud nie dodawaj ponownie do zajętości Maca.

### Koszt dojścia z innej zakładki

Liczymy kliknięcia od widocznego paska do wskazanego celu, bez skrótów. W Dostępach początkowo wybrano Pobrane. Po prawej są przewidywania dla projektu. W próbie z nośnikiem zaczynamy bez planu i kończymy przed wyborem folderu w macOS.

| Cel | Kod 0.9.0 | Propozycja |
|---|---|---|
| Zobaczyć wykres zajętości | **1** · Zajętość dysku | **1** · Ten Mac |
| Otworzyć listę usług w tle | **1** · Autostart | **2** · Ten Mac → Autostart |
| Zobaczyć rozmiary zależności po skanie | **1** · Projekty | **2** · Ten Mac → Projekty |
| Sprawdzić ostatni stan dostępu do lokalnych kopii iCloud Drive | **2** · Dostępy → iCloud Drive | **1** · iCloud Drive · na tym Macu |
| Rozpocząć wybór folderu do uporządkowania | **2** · Archiwum → Zaproponuj porządek… | **2** · nazwa dysku → Zaproponuj porządek… |
| Otworzyć harmonogram | **1** · Ustawienia | **1** · Ustawienia |

Osoby często sprawdzające zależności mogłyby przypiąć **Projekty** do paska. Po przypięciu otwarcie widoku kosztowałoby **1** kliknięcie. Tabela zakłada układ domyślny.

### Jak sprawdzić wariant przed wdrożeniem

Poproś pięć osób o wykonanie sześciu zadań w kolejności z tabeli, bez podpowiedzi i nazw przycisków. To pilotaż. Przy remisie zachowaj obecny pasek i powtórz próbę po dopracowaniu nazw.

1. Pokaż, kiedy w ostatnich 24 godzinach gwałtownie ubyło miejsca na komputerze.
2. Znajdź listę programów uruchamianych w tle.
3. Sprawdź, ile miejsca po ostatnim skanie zajmują zależności npm.
4. Ustal, czy ostatnia próba odczytu plików z chmury zapisanych na komputerze się udała.
5. Rozpocznij porządkowanie zdjęć na wskazanym z dwóch nośników. Zatrzymaj się przy wyborze folderu.
6. Znajdź miejsce, gdzie zmienisz częstotliwość pomiarów.

Porównaj makiety 0.9.0 i wariantu z miejscami na tych samych fikcyjnych danych. Zmieniaj kolejność makiet między osobami. Zapisuj pierwszy wybór, cofnięcia, kliknięcia i ukończenie bez pomocy. Osobno porównaj „Ten Mac” z nazwą komputera oraz „iCloud” z „iCloud Drive · na tym Macu”.

**Próby dodatkowe.** Podczas skanu zmień miejsce. Sprawdź widoczność postępu, powrót i anulowanie bez uruchomienia drugiego skanu. Zasymuluj odłączenie dysku i niedostępność iCloud. Użytkownik powinien rozpoznać brak bieżącego odczytu, odróżnić go od zera i wskazać następny krok bez udzielania zgody.

**Decyzja.** Wybierz nowy układ, jeśli dla każdego zadania co najmniej tyle samo osób osiąga cel bez pomocy, a łącznie jest mniej błędnych pierwszych wyborów. Pomylenie nośnika lub lokalnych kopii z całym kontem wymaga poprawki. Przy gorszym wyniku zachowaj obecny układ, popraw nazwy lub skróty i powtórz próbę.
