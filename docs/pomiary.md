# Jak ustalamy, co zajęło miejsce

[Produkt](produkt.md) · [Testy](plan.md) · [Archiwum](archiwum.md)

## Szacowanie miejsca do odzyskania

Przycisk **Skanuj Maca** uruchamia odczyt wybranych folderów lub dołącza do trwającego pomiaru. [Klasyfikator](../Sources/MyCleanMacTool/Recovery.swift) korzysta z tego samego przejścia po drzewie. Wynik oblicza na podstawie przydzielonych bloków plików. Nie otwiera dodatkowych katalogów ani nie sprawdza ponownie odrzuconych uprawnień.

- **Pakiety i aplikacje.** Rozpoznawane są m.in. magazyn `~/.npm/_cacache`, pamięci pip, Yarn, Gradle i wybrane pamięci aplikacji. Chronione lokalizacje wymagają włączenia odpowiedniego zakresu.
- **Narzędzia programistyczne.** Po włączeniu zakresu „Pamięć podręczna” skan rozpoznaje wybrane [archiwa Homebrew](https://github.com/Homebrew/brew/blob/main/docs/Tips-and-Tricks.md), pliki [pip-tools](https://github.com/pypa/pip-tools/blob/main/piptools/cache.py) oraz wybrane składniki oznaczonych instalacji [Playwright](https://github.com/microsoft/playwright/blob/main/packages/playwright-core/src/server/registry/index.ts). Wyklucza katalogi profili MCP, które mogą zachować [stan logowania i dane witryn](https://github.com/microsoft/playwright.dev/blob/main/mcp/configuration/user-profile.mdx). Nie dolicza całych pamięci Safari, Chrome ani Firefox.
- **Kompilacje.** Skan rozpoznaje wybrane produkty SwiftPM i Xcode oraz pamięć Next.js. Przy ścieżkach do `.build` i `DerivedData` pokazuje rozmiar rozpoznanej części katalogu. Projekty Swift i Next.js muszą mieć widoczny odpowiedni plik manifestu.
- **Ograniczenia.** Pomijamy m.in. dowiązania twarde i symboliczne, repozytoria Git jako całość, obrazy maszyn Docker i katalogi `node_modules`. Rozmiary narzędzi mogą się pokrywać, dlatego nie dodajemy do wyniku sum z widoku projektów ani systemowego szacunku dla ważnych zapisów.
- **Braki.** Wynik częściowy obejmuje tylko odczytane pozycje. Po anulowaniu skanu można nadal zobaczyć poprzedni wynik z datą. Zmiana zakresu wymaga nowego skanu. Próbki starszych wersji bez informacji o potencjalnym odzysku nie są interpretowane jako zero bajtów.

## Zajętość dysku i historia

Zmiana zajętości to liczba zajętych bajtów na końcu przedziału pomniejszona o stan początkowy. Dodatni znak oznacza przyrost. Przykładowo wzrost z 78% do 79% na dysku 1 TB to 1 punkt procentowy, czyli 10 GB. Jeżeli obserwowane katalogi urosły o 6 GB, pozostałe 4 GB wymagają wyjaśnienia.

[Algorytm](../Sources/MyCleanMacTool/DiskChanges.swift) porządkuje przedziały według bezwzględnej zmiany. Porównuje kolejne skany folderów, gdy odpowiadają im próbki dysku. Gdy brakuje skanów lub chwilowy skok przekracza zmianę netto, uwzględnia też różnice między sąsiednimi próbkami bez przypisywania ich katalogom. Przerwa powyżej 105 sekund, inny wolumen lub zmiana pojemności przerywają serię. Tylko pełne, zgodne skany pozwalają obliczyć resztę bilansu.

## Założenia do dalszych eksperymentów

Poniższe scenariusze obejmują także hipotezy do sprawdzenia. W przykładach liczonych od strony **wolnego miejsca** znak jest przeciwny do zmiany zajętości w aplikacji.

## Pięć niezależnych odpowiedzi

| Pytanie | Dane | Jak je czytać |
|---|---|---|
| Ile jest wolne teraz? | Identyfikator wolumenu i kontenera, źródło, czas, wolne bajty | Stosujemy tę samą definicję przed i po. Osobno wyświetlamy systemowy szacunek dostępności dla ważnego zapisu. |
| Jak duży jest plik? | Długość logiczna i alokacja na dysku | Pierwsza opisuje treść, druga bieżący koszt przypisany plikowi. Obie mogą przeszacować odzysk. |
| Ile można odzyskać? | Przedział dla całego wyboru, zależności i warunki | Dolna granica może wynosić zero. Jeżeli nie da się ustalić górnej, wyświetlamy „nieustalone”. |
| Co zmieniło się od ostatniego pomiaru? | Wolne po minus wolne przed, w tym samym zakresie | Dodatni wynik oznacza więcej wolnego. Zdarzenia współbieżne utrudniają przypisanie skutku. |
| Co zmieni się na koncie? | Limit, zajętość wg dostawcy i stan synchronizacji | Nie dodajemy do wolnego miejsca na Macu. Nie zakładamy wspólnej retencji kosza wszystkich usług. |

Zapisujemy bajty całkowite i czas UTC, prezentujemy lokalną godzinę i wybraną jednostkę. GB to 10⁹ bajtów, GiB to 2³⁰. Oryginalny zapis historyczny zachowuje własną jednostkę i precyzję. [Apple opisuje kilka miar pojemności](https://developer.apple.com/documentation/foundation/checking-volume-storage-capacity) oraz [klucze rozmiarów plików](https://developer.apple.com/documentation/foundation/urlresourcekey). W prototypie porównamy pojemność wolumenu z próbką systemową dla tej samej ścieżki. Różnicy między drzewem katalogów a zajętością kontenera nie przypisujemy automatycznie migawkom.

## Jak odtworzyć zdarzenie

1. **Próbka bazowa.** Swift odczytuje pojemność, stan uprawnień, dostępne metadane i identyfikatory plików. Zapisuje wersję metody. Nie przechodzi przez symlinki poza zakres i nie pobiera zawartości chmur. Brak uprawnień, nieobsługiwane pole, odłączony wolumen i zero to cztery osobne wyniki.
2. **Tani sygnał.** Na początek próbka pojemności co minutę podczas pracy komputera. Zdarzenia [FSEvents](https://developer.apple.com/library/archive/documentation/Darwin/Conceptual/FSEvents_ProgGuide/UsingtheFSEventsFramework/UsingtheFSEventsFramework.html) oznaczają katalogi wymagające odświeżenia. Po utracie zdarzeń ponawiamy inwentaryzację objętego zakresu. Nie wyprowadzamy nazwy procesu z samej zmiany ścieżki.
3. **Droższa diagnoza.** Przykładowy wyzwalacz do testu to spadek o 2 GiB w pięć minut albo ręczne „Wyjaśnij”. Porównujemy zmienione katalogi, otwarte usunięte pliki, stan migawek oraz dostępne metadane Dockera. Każdy odczyt ma limit czasu, anulowanie, datę i informację o brakach. Po uśpieniu pokazujemy lukę.
4. **Bilans.** Grupujemy obiekty po wolumenie, tożsamości i zależności. Wybieramy jedną warstwę do sumowania. Obraz VM, wolumen gościa i jego baza nie są trzema niezależnymi przyrostami. Wolne po minus wolne przed minus suma podpisanych, rozłącznych zmian daje resztę. Gdy zgodność zakresów jest niepewna, pokazujemy obok siebie obserwacje bez pozornego uzgodnienia.
5. **Siła dowodu.** „Zmierzono” ma źródło i godzinę. „Prawdopodobne” wymaga przesłanki i podaje alternatywę. „Nieustalone” zawiera brakujący pomiar. Korelacja w czasie sama nie dowodzi sprawcy. Wynik może zostać skorygowany przez kolejną próbkę z zachowaniem historii.

## Dwanaście przyczyn trudnych do rozliczenia

| Nr | Zjawisko | Jak sprawdzić | Wynik bezpieczny przy niepewności |
|---|---|---|---|
| 1 | Migawki APFS | Lista i czasy migawek, zakres wolumenu, wcześniejszy pomiar | Pokazać obecność, pozostawić rozmiar nieprzypisany. Bez usuwania. |
| 2 | Plik rzadki | Długość, alokacja, oznaki przerwanego transferu | Dla 90 GB i 253 MB alokacji raportować mały koszt bieżący i potencjalny przyszły zapis. |
| 3 | Plik tylko w chmurze | Stan pobrania dostawcy, alokacja, synchronizacja | Nie czytać treści dla sumy kontrolnej. Samo zero bloków nie ustala lokalizacji. |
| 4 | Obraz VM | Zmiana alokacji obrazu, osobno dane gościa i wolne hosta | Wskazać warstwę, na której nastąpił spadek. [Docker opisuje różnice rozmiaru i odzysku](https://docs.docker.com/desktop/troubleshoot-and-support/faqs/macfaqs/). |
| 5 | Ukryte katalogi | Enumeracja nazw z kropką, odnotowanie odmów | Pokazać pokrycie skanu i brakujące katalogi. |
| 6 | Kosz | Osobno każdy nośnik, wiek umieszczenia jeśli znany, największy wpis | Zaoferować przegląd. Data modyfikacji pliku nie ustala daty wyrzucenia. |
| 7 | Usunięty plik utrzymywany przez proces | Uchwyt, tożsamość procesu i obiektu, zmiana po zamknięciu | Podać znanego właściciela lub „proces nieustalony”. |
| 8 | Kopie, klony i dowiązania | Identyfikator pliku, liczba dowiązań, opcjonalne porównanie dostępnych treści | Nie liczyć ponownie tego samego obiektu. Nie obiecywać uwolnienia współdzielonych bloków APFS. |
| 9 | Nawracający zapis | Kilka cykli, harmonogram, manifest lub dziennik zadania | Podać przewidywany powrót z przesłanką. Nie wyłączać usługi. |
| 10 | Dane agentów | Projekt, sesja, właściciel, ostatnia aktywność i manifest retencji | Zachować ostatni przebieg, aktywne sesje i nieznane materiały. Nie indeksować treści rozmów. |
| 11 | VM po aplikacji | Identyfikator aplikacji, obraz w danych wsparcia, potwierdzona kopia | Raportować kandydata do sprawdzenia. Brak programu nie oznacza zbędności danych. |
| 12 | Wspólne modele AI | Manifesty modeli → identyfikatory blobów → odwołania z projektów | Blob 22 GB używany przez A i B daje 0 GB po usunięciu A. Po wyborze obu liczyć go najwyżej raz. |

## Reguły dla projektów i kont

- **Rust, Node, Xcode.** Powiązać katalog wynikowy z projektem i konfiguracją. Sprawdzić współdzielony katalog docelowy, plik blokady wersji, dostępność zależności i trwający build. Brak aktywności przez 90 dni jest filtrem. Nie stanowi zgody na kasowanie. Archiwa dystrybucyjne i dane symulatorów wymagają oddzielnej oceny.
- **Docker.** Rozdzielić cache budowania, obrazy, kontenery i wolumeny. Brak bieżących odwołań lub zapytań do bazy nie wyklucza zaplanowanego użycia. Nie uruchamiać hurtowych porządków. Dla usługi zdalnej nie przypisywać jej zasobów dyskowi Maca.
- **AI.** Przy własnym wariancie sprawdzić receptę, bazę i możliwość ponownego pobrania. Jeśli manifest jest niedostępny, model może być jedyną kopią. Dane wygenerowane w sesji dziedziczą ochronę aktywnego zadania.
- **iCloud i Proton.** Zacząć od jawnie dostępnych lokalnych metadanych. [Usunięcie pobranej kopii w Finderze](https://support.apple.com/en-gb/guide/mac-help/mchl1a02d711/27/mac/27) i [skasowanie zsynchronizowanego pliku](https://support.apple.com/en-gb/109344) mają odmienne skutki. Lokalny folder synchronizacji może nie przedstawiać całego konta. Dla Proton osobno sprawdzić widok lokalny Drive i możliwość odczytu nagłówków przez skonfigurowany most pocztowy. Brak dostępu oznacza lukę. Nie deklarować pełnego pokrycia.
- **Rozmowa.** Kod ustala wartości i blokady. Model otrzymuje minimalny zestaw faktów bez treści plików i danych logowania. Każde zdanie liczbowe musi wskazywać pomiar. Przy sprzeczności, braku modelu lub przekroczeniu czasu zwracamy opis szablonowy. Model nie ma operacji zapisu.

## Od reguły do ewentualnego wykonania

W MVP kończymy na planie. W kolejnej wersji każda klasa przechodzi próbę raportową, a użytkownik włącza ją osobno. Reguła ma właściciela, zakres, termin, limit, wyjątki i udokumentowaną metodę odtworzenia. Przed działaniem powtórnie sprawdzamy tożsamość, stan synchronizacji, ostatni zapis, aktywność i dostępność odtworzenia. Zmiana anuluje zgodę dla tej pozycji. Nieznana własność, jedyna kopia i aktywne zadanie blokują automat.

Kosz starszy niż 30 dni pozostaje w raporcie, ponieważ nie ma gwarancji odtworzenia danych. To samo dotyczy migawek, zdalnych oryginałów i wolumenów z danymi. Przeniesienie do Kosza może umożliwiać cofnięcie, lecz samo w sobie nie potwierdza odzysku miejsca. Po operacji mierzymy ten sam wolumen ponownie i podajemy wynik częściowy, opóźniony lub niejednoznaczny, jeśli wymaga tego materiał.
