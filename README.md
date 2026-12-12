# MyCleanMacTool

**Co zajęło miejsce na Macu od wczoraj?** MyCleanMacTool pokazuje historię zajętości dysku, zmiany rozmiarów wybranych folderów i niewyjaśnioną część bilansu.

**0.3.2 · wersja testowa na macOS.** Natywna aplikacja SwiftUI. Skaner odczytuje metadane i krótkie wskaźniki Git. Nie przenosi i nie usuwa plików. Podgląd archiwum działa lokalnie. Integracje kont poczty i chmur oraz sterowanie przez asystenta są w planach.

[Postęp prac](https://github.com/SzymonPaczos/MyCleanMacTool/issues) · [Plan wersji 0.1.0](https://github.com/SzymonPaczos/MyCleanMacTool/milestone/1) · [Zgłoś pomysł lub problem](https://github.com/SzymonPaczos/MyCleanMacTool/issues/new/choose)

## Jak uruchomić

Potrzebujesz macOS 14 lub nowszego, narzędzi Xcode ze Swift 5.10 lub nowszym oraz sklonowanego repozytorium. W katalogu projektu uruchom

```sh
./scripts/build.sh
open .build/MyCleanMacTool.app
```

Skrypt buduje pakiet dla bieżącego Maca i podpisuje go lokalnie. Możesz skopiować gotową aplikację do `~/Applications`. Pakiet nie ma notaryzacji Apple. Wariant `./scripts/build.sh debug` tworzy osobny `MyCleanPreview.app` z historią w katalogu tymczasowym.

1. Przy pierwszym uruchomieniu zobaczysz **Dostępy**. Pomiary dysku i dostępnych folderów w `~` ruszają w tle, również dla ukrytych projektów. Po aktualizacji sprawdź zakres w **Dostępach**. W **Ustawieniach skanu** możesz zmienić foldery lub wyłączyć monitoring.
2. W **Przeglądzie dysku** poczekaj na pierwszy skan. Po czynności, której wpływ chcesz zmierzyć, kliknij **Zmierz ponownie**. W **Diagnostyce zmian** rozwiń przedział między skanami.
3. Próbki dysku są zbierane co minutę, foldery domyślnie co 15 minut. Harmonogram zmienisz w **Ustawieniach skanu**. Zamknięcie okna pozostawia aplikację na pasku menu. Zakończenie aplikacji przerywa pomiary.
4. W **Zewnętrznym archiwum** wybierz folder. Sprawdź propozycje podziału według rozszerzeń. Opcjonalny eksport JSON zawiera ścieżki plików. Zapisz go poza źródłem, na dysku domowym. Pojedynczy plan mieści do 100 000 pozycji.

## Dostępy

Przewodnik zaczyna od Pobranych. Wybierz dowolny krok albo **Wstrzymaj i pokaż listę**, żeby zobaczyć wszystkie wyniki. Możesz wznowić przewodnik od zapamiętanego kroku. Podsumowanie obejmuje 14 zakresów monitorowania. Biblioteka Zdjęć oraz test dysku zewnętrznego mają osobne kroki.

- **Sprawdź i włącz** odczytuje listę plików we wskazanym katalogu. macOS może wówczas poprosić o zgodę. Po udanym teście ten zakres zostanie uwzględniony w kolejnych skanach obserwowanych folderów. Data oznacza wynik ostatniej próby. Podfoldery mogą mieć inne ograniczenia.
- **Pomiń** lub **Wyłącz** wyklucza zakres z monitoringu. Zgodami systemowymi zarządzasz w Ustawieniach systemowych → Prywatność i ochrona. Po odmowie możesz wybrać **Ustawienia i ponowny test**. Gdy wrócisz bezpośrednio do tej samej pozycji, aplikacja ponowi tylko ten test, jeden raz. Zmiana zakresu zaczyna nową serię porównań folderów i zachowuje wykres dysku.
- **Brak folderu** oznacza, że pod wskazaną ścieżką nie znaleziono katalogu. **Brak dostępu** oznacza odmowę odczytu. W obu przypadkach aplikacja wstrzymuje automatyczne próby odczytu tego zakresu. W przewodniku wybierz **Ponów test**. Dla własnego folderu spoza listy wybierz **Zmierz ponownie** w przeglądzie. Brakujący pomiar nie jest liczony jako zwolnione miejsce.
- Po zmianie podpisu aplikacji, np. po zainstalowaniu nowej lokalnej kompilacji, włączone zakresy wymagają ponownego potwierdzenia. Aplikacja zachowuje informacje o pominięciach i odmowach. System macOS może wyświetlić własne pytanie przy odczycie dodatkowych podfolderów.
- Monitoring domyślnie pomija Biurko, Dokumenty, Pobrane, Obrazy, Muzykę, Filmy, Kosz i katalog Biblioteki. Katalogi Developer, Caches i Logs można włączyć niezależnie. Docker Desktop, lokalne katalogi chmur oraz pozostałe dane aplikacji mają oddzielne opcje. Test danych aplikacji sprawdza katalog Mail, nie potwierdza pełnego dostępu do całego dysku.
- **Zdjęcia** pokazują stan uprawnień PhotoKit. Na życzenie można policzyć widoczne zdjęcia. Ta opcja jest niezależna od folderu Obrazy. Monitoring pomija pakiety `.photoslibrary`.
- Ręczny wybór folderu w eksploratorze lub archiwum to osobna operacja. Może wywołać systemowe pytanie o dostęp. Żaden pomiar nie wymaga nagrywania ekranu.

## Projekty i narzędzia

Rozwiń kategorię, żeby przejść do konkretnego projektu w Finderze. Wielkości pochodzą z jednego skanu. Aplikacja porównuje dostępne dane z poprzednim skanem. Jeżeli zmieniły się uprawnienia, część różnicy może wynikać z innego zakresu.

- **Node i kompilacje** obejmują m.in. `node_modules`, `.npm`, `.pnpm-store`, `.next`, `.build`, `DerivedData` oraz `.gradle`. Klasyfikacja wykorzystuje nazwy katalogów. Zagnieżdżone zależności liczone są w katalogu nadrzędnym.
- **Git worktree** wykrywa typowe wskaźniki `gitdir: …/worktrees/…` w zwykłych plikach `.git` do 4 KiB. Skaner nie przechodzi do wskazanego celu. Rozmiar worktree obejmuje zależności w jego katalogu, więc kategorii nie należy sumować.
- **Docker Desktop** pokazuje alokację pliku `Docker.raw` lub `Docker.qcow2`. Po otwarciu widoku aplikacja odczytuje też bieżące statystyki przez `docker system df` z lokalnego gniazda Docker Desktop. Wewnętrzne wielkości silnika mogą obejmować wspólne warstwy. Szacunek odzysku Dockera nie gwarantuje zwolnienia tylu bajtów na Macu.

## Time Machine

W **Diagnostyce zmian** rozwiń migawki lokalne lub podłączony dysk kopii APFS. Aplikacja odczytuje daty z nazw migawek za pomocą `tmutil` i `diskutil`. Nie montuje kopii ani nie wczytuje ich zawartości. Daty pozostają oddzielone od wykresu zajętości. W przyszłości można porównać rozmiary folderów obecnych w różnych kopiach. Zakres backupu zależy od wykluczeń.

## Co oznaczają pomiary

**Dlaczego dysk ciągle pokazuje 79%?** Główny procent wynika z bieżącego wolnego miejsca. Drugi uwzględnia pojemność, którą macOS może udostępnić na ważne zapisy. Wykres pokazuje zmiany pierwszej miary. Tabela zawiera też rozmiar pamięci wymiany. Zdarzenia między próbkami mogą umknąć. Aplikacja nie identyfikuje procesu odpowiedzialnego za zapis.

**Skąd różnica w bilansie?** Skaner sumuje przydzielone bloki zwykłych plików. Współdzielone bloki APFS, migawki i zmiany poza obserwowanymi folderami mogą wpływać na wynik. Bilans wymaga dwóch pełnych skanów tych samych folderów. Przy niepełnym odczycie rozwiń listę pominiętych pozycji w diagnostyce.

**Co zostaje na Macu?** Preferencje zawierają wybrane foldery. Lokalna baza `~/Library/Application Support/MyCleanMacTool/measurements.sqlite` zawiera pomiary dysku z ostatnich 90 dni oraz skany folderów z 8 dni. Każdy skan zachowuje ścieżki do 100 największych pozycji na folder, do 30 na kategorię narzędzi oraz przykłady błędów odczytu. Widok wczytuje do 200 ostatnich skanów. Historię wyczyścisz w ustawieniach.

## Kolejność prac

[Rejestr tematów](docs/tematy.md) pokazuje bieżący stan prac i następne kroki.

### Pierwotny plan prac z wersji 0.1.0

| Etap | Zakres | Zadania |
|---|---|---|
| 0.1.0 · macOS | Pierwsze uruchomienie, historia pomiarów, wyjaśnianie zmian i plan archiwum | [Konfiguracja](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) · [Wykres](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) · [Diagnoza](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) · [Archiwum](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) |
| Następny etap | Uporządkowana kopia plików, kontrola integralności i wznowienie | [Wykonanie planu](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) |
| Do zbadania | Lokalna analiza treści i opcjonalne sterowanie aplikacją przez asystenta | [Treść plików](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) · [Asystent](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) |

## Testy i prototyp notatek

```sh
swift test
```

Testy aplikacji sprawdzają m.in. odczyt wolumenu, bilans, trwałość historii, dowiązania i reguły [planu archiwum](docs/archiwum.md). W pakiecie znajduje się krój Inter na [licencji OFL](Resources/OFL.txt).

Niezależny [prototyp wymiany notatek](docs/agenci.md) pozwala lokalnym narzędziom przekazać informację, że konkretny zasób jest potrzebny do trwającego zadania. To opcjonalny eksperyment. Nie skanuje dysku i nie usuwa plików.

Do uruchomienia testów prototypu notatek wystarczy Python 3.9 lub nowszy.

```sh
python3 -B tests/test_notes.py
```

## Dokumentacja

- [Zasady współpracy w repozytorium](AGENTS.md)
- [Jak będzie wyglądała praca z aplikacją](docs/produkt.md)
- [Jak rozliczyć zajęte miejsce i uniknąć podwójnego liczenia](docs/pomiary.md)
- [Etapy i scenariusze testowe](docs/plan.md)
- [Dalsze funkcje i porty](docs/platformy.md)

Jeśli masz przykład nietypowego zachowania dysku, opisz go w Issues. Zastąp nazwy prywatnych plików i kont przykładowymi. Nie załączaj pełnych spisów dysków ani zawartości prywatnych dokumentów.
