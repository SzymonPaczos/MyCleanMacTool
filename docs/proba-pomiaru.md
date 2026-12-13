# Ile miejsca przybywa po przeniesieniu pliku?

**Etap 0A, symulacja.** W lokalnej próbie plik zmienił położenie na tym samym wolumenie. Po przeniesieniu i po przywróceniu wszystkie trzy odczyty pozostały bez zmian względem pomiaru początkowego. Tożsamość i treść pliku zgadzały się w obu miejscach. Osobna próba przeniesienia pod zajętą nazwę zakończyła się odmową, a oba pliki zachowały treść.

## Powtórzenie

Na macOS uruchom z katalogu projektu `swift scripts/trash_probe.swift`. [Skrypt](../scripts/trash_probe.swift) działa poza aplikacją. Nie przyjmuje argumentów. Zwykłe uruchomienie korzysta wyłącznie z nowego prywatnego katalogu tymczasowego. Rolę Kosza pełni jego podkatalog.

1. Skrypt tworzy pliki z losowymi bajtami. Na dwóch sprawdza blokadę nadpisania przez `renamex_np` z `RENAME_EXCL`. Do pomiaru pozostaje jeden plik.
2. Odczytuje wolne miejsce przed przeniesieniem, po przeniesieniu i po przywróceniu. Oba salda liczy względem pierwszego odczytu `volumeAvailableCapacity`. Osobno porównuje systemowe szacunki dla ważnych i opcjonalnych zapisów.
3. Otwarty deskryptor pozwala sprawdzić tożsamość pliku przez numer urządzenia i i-węzła. Skrypt porównuje też zawartość bajt po bajcie. Przywraca plik bez nadpisywania. Sprząta wyłącznie zweryfikowane dane próby w miejscu utworzenia i puste katalogi próby.

Brak początkowego odczytu wolnego miejsca lub identyfikatora wolumenu blokuje przeniesienie. Przy utracie kolejnego odczytu albo zmianie wolumenu skrypt wypisuje „Nie ustalono”. Saldo obejmuje również inne zapisy na wolumenie. Przy niezgodności tożsamości albo błędzie ruch zostaje zatrzymany. Plik próbny może wtedy pozostać na dysku.

## Granice wyniku

To część [prób 38 i 40](plan.md#pierwsze-porządki-w-auto-care). Wariant kompilacji `ISOLATED_TRASH_ACCOUNT` przeznaczony jest tylko dla odizolowanego konta testowego z wcześniej potwierdzonymi uprawnieniami. Używa `FileManager.trashItem` i wyłącznie zwróconego adresu pliku. Nie przegląda ani nie opróżnia Kosza. Przy niepewnych zgodach należy pozostać przy symulacji.

Wariant systemowy przeszedł sprawdzanie typów bez uruchamiania. Do sprawdzenia pozostają rzeczywisty Kosz, równoległe zapisy, brak pomiaru końcowego i wpływ migawek APFS. Wynik symulacji nie rozstrzyga, ile miejsca odzyska użytkownik.
