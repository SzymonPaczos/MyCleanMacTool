# Zakres docelowy i kolejność portów

[Start](../README.md) · [Archiwum](archiwum.md) · [Plan pierwszego wydania](droga-do-1.0.md)

## Po co rozwijać pełny zestaw

Projekt służy do codziennej pracy na Macu i nauki budowy natywnych aplikacji. Priorytetem są diagnostyka zajętości i uporządkowanie archiwów. Integracje rozwijamy oddzielnie.

Poniższa tabela porządkuje pomysły według zadań znanych z CleanMyMac. Własny układ planujemy wokół historii zmian i oceny skutków operacji. Poza zakresem pierwszego wydania są m.in. skanowanie zagrożeń, deinstalacja i automatyczne usuwanie danych.

| Zadanie z aplikacji referencyjnej | Odpowiednik docelowy | Jak sprawdzić użyteczność |
|---|---|---|
| Smart Care | Raport wybranych źródeł i konkretne zalecenia | Mac kończy pomiar mimo niedostępnej chmury. |
| Czyszczenie | Cache, logi, pobrane kopie, AI, Xcode, Kosze | Wynik rozdziela dane odtwarzalne i unikalne, pokazuje efekt po operacji. |
| Ochrona | Audyt dostępu i prywatności. Ewentualny skaner zagrożeń jako osobny projekt lub integracja | Jawnie opisać zakres i niezależnie zweryfikować skuteczność przed deklarowaniem ochrony. |
| Wydajność | Obciążenie, autostart, tło, zadania okresowe, migawki | Wskazać powtarzalną przyczynę i zmierzyć efekt zaleconego działania. |
| Aplikacje | Inwentarz, pozostałości, później deinstalacja i obsługiwane aktualizacje | Odróżnić dane użytkownika i współdzielone zasoby od plików programu. |
| Mój rozgardiasz | Duże i stare pliki, pobrania, duplikaty, podobne zdjęcia | Użytkownik potrafi wskazać zachowany oryginał. |
| Plikoskop | Drzewo, porównanie okresów i opcjonalna mapa | Od różnicy na wolumenie można przejść do obiektu albo poznać granicę pomiaru. |
| Czyszczenie chmury | Konta, kopie lokalne, limity, poczta i załączniki | Rozróżnienie zwolnienia dysku i zmiany na serwerze. |
| Moje narzędzia | Wyszukiwanie, ulubione, skróty i skille. Później narzędzia kart przeglądarki oraz tryb czyszczenia ekranu | Skrót daje ten sam zakres i wyniki co główny widok. |
| Moja aktywność | Oś zmian, raporty przed i po, wiadomości i zależności agentów | Da się odtworzyć, dlaczego dane zachowano i kiedy problem wrócił. |

Co tydzień warto zapisać jedną czynność, dla której nadal trzeba otworzyć CleanMyMac. W pierwszej kolejności realizować najczęstsze i najbardziej czasochłonne przypadki. Dla operacji zapisu obowiązują [reguły ponownej weryfikacji](pomiary.md).

## Rekomendowana kolejność

| Platforma | Proponowana rola | Pierwsza próba i kryterium kontynuacji |
|---|---|---|
| macOS | Główna aplikacja i punkt odniesienia | Własny Mac, próby E1–E3 i skrzynka agentów. Użytkownik potrafi wskazać źródło spadku i bezpieczną decyzję. |
| Windows na komputerach i tabletach z pełnym Windowsem | Drugi pełny klient | Pomiary wybranego folderu na NTFS. Potem WSL, obrazy VHDX, Docker, projekty i OneDrive. Porównać odzysk w systemie gościa i na hoście. |
| iPhone | Szybki podgląd | Raport ostatniego stanu Maca, krytyczne zmiany, skrzynka agentów i wybrane pliki. Najpierw otwieranie wyeksportowanego raportu bez konta w nowej usłudze. |
| iPad | Ta sama rodzina aplikacji co iPhone, widok do pracy przy biurku | Lista projektów obok wykresu i inspektora. Warto rozwijać, jeśli na większym ekranie użytkownik faktycznie analizuje raporty. |
| Android na telefonach i tabletach | Lokalne porządki w udostępnionych plikach oraz podgląd komputerów | Wskazany folder i duże multimedia. Porównać możliwości na zwykłych uprawnieniach przed inwestycją w szerszy dostęp. |

**Windows.** [Microsoft opisuje dziennik USN w NTFS](https://learn.microsoft.com/en-us/windows/win32/fileio/change-journal-records). To kandydat do wykrywania zmian. Trzeba przewidzieć brak dostępu, luki dziennika i inne systemy plików. Prototyp powinien działać także przez ponowny spis dostępnych folderów. Dziennik sam nie podaje pełnego wpływu na wolne miejsce.

**iOS i iPadOS.** [Izolacja aplikacji Apple](https://support.apple.com/en-sg/guide/security/sec15bfe098e/web) ogranicza dostęp do prywatnych danych innych programów. System pozwala [wskazać dostępny katalog przez wybór dokumentów](https://developer.apple.com/documentation/uikit/providing-access-to-directories). To daje sensowny zakres dla plików, raportów i kont z osobną autoryzacją. Nie zakładamy czyszczenia cache wszystkich aplikacji. Przesłany raport jest stanem historycznym, opatrzonym czasem i źródłem. Bez działającego połączenia z komputerem nie ma aktualnych alertów.

**Android.** [Ograniczenia dostępu do pamięci](https://developer.android.com/about/versions/11/privacy/storage) obejmują prywatne katalogi innych aplikacji. [Google Play ogranicza szeroki dostęp do plików](https://support.google.com/googleplay/android-developer/answer/10467955?hl=en). Zacząć od wybranego zakresu, bez uzależniania działania od uzyskania tego uprawnienia.

## Co dzielić od początku

1. **Formaty danych.** Wersjonować pomiary, zdarzenia, raporty, wiadomości i identyfikatory zasobów. Do identyfikatora wolumenu dodać urządzenie. Nie używać samej ścieżki jako tożsamości zasobu.
2. **Testy reguł.** Każdy klient musi na tych samych danych rozpoznać aktywną zależność, niepełny pomiar i brak potwierdzonego odzysku. Zdolności platformy opisuje adapter. Brak danej funkcji ma własny stan.
3. **Implementacja.** Pierwszy interfejs w SwiftUI. Przed rozbudową silnika przetestować tę samą kalkulację E1–E3 na Windowsie. Wspólny moduł Rust warto wydzielić, gdy port będzie rzeczywistym kolejnym celem. Zbieranie danych, uprawnienia, integracje i działania na plikach pozostają lokalne dla platformy.
4. **Przesyłanie.** Pierwsza wersja mobilna otwiera raport wyeksportowany przez użytkownika bez nazw plików i treści notatek, chyba że je dołączy. Późniejszy podgląd na żywo wymaga parowania, unieważniania urządzeń i rozróżnienia danych aktualnych od archiwalnych. Zdalne usuwanie pozostaje poza tym planem.
