# Archiwum cyfrowe na dysku zewnętrznym

[Plan jednym kliknięciem](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) · [Wykonanie](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) · [Późniejsza analiza treści](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6)

## Obecny podgląd

**Zaproponuj porządek** uruchamia jednorazowy odczyt wybranego folderu. Skaner proponuje kategorię według rozszerzenia i zachowuje względną ścieżkę. Podsumowanie pokazuje przydzielone bloki zaznaczonych pozycji. Twarde dowiązania wymagają ręcznej oceny. Zdjęcia oraz XMP i AAE o tym samym rdzeniu nazwy w tym samym folderze wybierane są wspólnie.

W eksporcie JSON każda pozycja zachowuje źródło. Odznaczone pliki mają pusty cel i powód pominięcia. Raport zawiera prywatne nazwy, więc należy zachować go lokalnie. Podgląd nie analizuje treści, nie potwierdza duplikatów i nie wykonuje operacji na plikach.

## Docelowy zakres analizy

Wybieram dysk albo folder i klikam **Zaproponuj porządek**. Dostaję mapę zbioru i podgląd nowej struktury. Mogę wybrać porządek według wydarzeń, dat, rodzajów materiałów lub istniejących folderów. Wykluczam całe gałęzie, poprawiam nazwy i sprawdzam wątpliwe przypadki. Pierwsze wydanie kończy pracę na tym etapie.

| Zastany układ | Propozycja | Uzasadnienie |
|---|---|---|
| `Od Taty 2014/IMG_0412.CR2` i `IMG_0412.XMP` | `Zdjęcia/Od Taty 2014/` z obiema pozycjami | Nazwa przechowuje kontekst. Rok w nazwie nie przesądza daty zdjęcia. Plik edycji podróżuje z oryginałem. |
| `Laptop/DCIM/IMG_7.HEIC` i `IMG_7.MOV` | Zachowaj parę po potwierdzeniu powiązania | Wspólny rdzeń nazwy to wskazówka. Przy niepewności pozostaw grupę do decyzji. |
| `Kopia/Projekt/.git` i zdjęcia wewnątrz projektu | Zostaw cały projekt | Zmiana układu może zerwać odwołania. |
| Dwa różne pliki o nazwie `skan.pdf` | Konflikt do sprawdzenia | Brak cichego nadpisania lub rozstrzygania na podstawie daty modyfikacji. |
| `Różne/luźny.xmp` bez oryginału | Do sprawdzenia | Brak powiązania nie oznacza zbędności. |

## Zasady analizy

1. **Najpierw tanie metadane.** Zliczyć obiekty i rozmiary, typy i zakresy dat. Wskazać podstawę klasyfikacji. Nie odczytywać automatycznie całej zawartości starego nośnika do liczenia sum kontrolnych. Przy błędach wejścia i wyjścia wstrzymać analizę i wyjaśnić ryzyko.
2. **Granice zbioru.** Nie wychodzić przez dowiązania i punkty montowania. Biblioteki zdjęć, pakiety aplikacji, repozytoria, obrazy maszyn i kopie zapasowe zachować jako całość albo pominąć z uzasadnieniem. Chronić też pliki towarzyszące, np. napisy do filmów.
3. **Kompletność.** Dla każdego odczytanego obiektu zapisać pierwotną ścieżkę, identyfikator grupy, proponowany cel, stan i powód decyzji. Pominięte katalogi rejestrować oddzielnie. Brak dostępu nie oznacza pustego folderu.
4. **Podgląd.** Pokazać liczbę proponowanych zmian, pozostawionych elementów i wyjątków oraz wymagane miejsce. Dwa identyczne wejścia i te same ustawienia dają taki sam plan, niezależnie od kolejności odczytu. Eksport na Maca jest opcjonalny i może zawierać prywatne nazwy.
5. **Treść dopiero po wyborze.** W przyszłości włączyć lokalną klasyfikację dokumentów i obrazów dla zaznaczonego zakresu. Podobieństwo treści daje sugestię grupowania. Weryfikacja identyczności i decyzja o usunięciu pozostają odrębnymi krokami.

## Późniejsze wykonanie zatwierdzonego planu

Pierwszy tryb zapisu ma tworzyć uporządkowaną kopię w nowej lokalizacji. Przed zapisem ponownie sprawdzić tożsamość obu wolumenów, zmiany od czasu skanu, dostępne miejsce i możliwości celu. Porównać nazwy z uwzględnieniem wielkości liter i normalizacji Unicode. Zablokować operacje, przy których nie można zachować wymaganych metadanych, np. tagów lub atrybutów rozszerzonych.

W dzienniku utrwalić zamiar przed każdą operacją. Kopię zapisywać pod tymczasową nazwą, odczytać ją ponownie, sprawdzić rozmiar, SHA-256 i wymagane metadane. Przed nadaniem docelowej nazwy sprawdzić, czy źródło się nie zmieniło. Wykluczyć zastępowanie istniejących obiektów. Utrwalić wynik. Przed wznowieniem po awarii porównać dziennik z rzeczywistym stanem obu nośników. Oryginał pozostaje na miejscu.

Zmiana układu na oryginalnym dysku wymaga osobnego zakresu prac i sprawdzonej kopii zapasowej. Cofnięcie wolno zaoferować tylko dla obiektów nadal zgodnych z dziennikiem. Gdy ktoś zmienił plik lub zajął dawną ścieżkę, przedstawić konflikt. Dziennik nie zastępuje kopii zapasowej.

## Próby przed dopuszczeniem zapisu

- Źródło tylko do odczytu. Sprawdzić, czy aplikacja nie utworzyła na nim plików pomocniczych i czy nie zmieniły się zawartość ani czasy modyfikacji.
- Fotografie różniące się wielkością liter lub zapisem NFC/NFD w nazwie trafiają do wspólnego katalogu. Zgłosić konflikt zgodnie z zachowaniem celu.
- Dysk zapełniony w 99%, dowiązanie poza wolumen, data z 1970 roku i wyjęcie kabla. Oznaczyć przerwany skan, nie dopisywać brakujących wyników jako zer.
- Przerwać proces na każdym etapie kopiowania, podmienić cel na nośnik o takiej samej nazwie i zmodyfikować źródło. Każdy wariant ma zatrzymać automatyczne wznowienie do czasu ponownej weryfikacji.
