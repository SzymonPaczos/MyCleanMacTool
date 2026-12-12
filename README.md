# MyCleanMacTool

**Co zajęło miejsce na Macu od wczoraj?** MyCleanMacTool ma pokazać, kiedy zmieniła się zajętość dysku, które katalogi urosły i jaka część zmiany nadal wymaga wyjaśnienia.

Projekt jest na etapie specyfikacji i pierwszych prototypów. **Nie ma jeszcze gotowej aplikacji do zainstalowania.** Pierwsze wydanie na macOS będzie działać w trybie odczytu danych użytkownika.

[Postęp prac](https://github.com/SzymonPaczos/MyCleanMacTool/issues) · [Plan wersji 0.1.0](https://github.com/SzymonPaczos/MyCleanMacTool/milestone/1) · [Zgłoś pomysł lub problem](https://github.com/SzymonPaczos/MyCleanMacTool/issues/new/choose)

## Dwa pytania na początek

**Dlaczego dysk ciągle pokazuje 79%?** W ciągu kilku minut proces może zwolnić 29,5 GB, a kopia bazy zająć 30,3 GB. Na wykresie całego dnia widać spadek o zaledwie 0,8 GB. Chcemy pokazać oba zdarzenia, dowody i to, czego nie udało się ustalić.

**Co jest na tym starym dysku?** Jedno kliknięcie ma przygotować spis i propozycję uporządkowania archiwum. Użytkownik zobaczy oryginalne ścieżki, proponowane grupy oraz konflikty. Zdjęcie z plikiem edycji pozostanie parą. Folder rodzinny zachowa swoją nazwę. [Projekt tej funkcji](docs/archiwum.md) opisuje również postępowanie przy odłączeniu nośnika.

## Kolejność prac

| Etap | Zakres | Zadania |
|---|---|---|
| 0.1.0 · macOS | Pierwsze uruchomienie, historia pomiarów, wyjaśnianie zmian i plan archiwum | [Konfiguracja](https://github.com/SzymonPaczos/MyCleanMacTool/issues/3) · [Wykres](https://github.com/SzymonPaczos/MyCleanMacTool/issues/4) · [Diagnoza](https://github.com/SzymonPaczos/MyCleanMacTool/issues/5) · [Archiwum](https://github.com/SzymonPaczos/MyCleanMacTool/issues/1) |
| Następny etap | Uporządkowana kopia plików, kontrola integralności i wznowienie | [Wykonanie planu](https://github.com/SzymonPaczos/MyCleanMacTool/issues/2) |
| Do zbadania | Lokalna analiza treści i opcjonalne sterowanie aplikacją przez asystenta | [Treść plików](https://github.com/SzymonPaczos/MyCleanMacTool/issues/6) · [Asystent](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) |

## Co można uruchomić dzisiaj

Niezależny [prototyp wymiany notatek](docs/agenci.md) pozwala lokalnym narzędziom przekazać informację, że konkretny zasób jest potrzebny do trwającego zadania. To opcjonalny eksperyment. Nie skanuje dysku i nie usuwa plików.

Do uruchomienia testów wystarczy Python 3.9 lub nowszy. Testy tworzą własne dane w katalogach tymczasowych.

```sh
python3 -B tests/test_notes.py
```

## Dokumentacja

- [Jak będzie wyglądała praca z aplikacją](docs/produkt.md)
- [Jak rozliczyć zajęte miejsce i uniknąć podwójnego liczenia](docs/pomiary.md)
- [Etapy i scenariusze testowe](docs/plan.md)
- [Dalsze funkcje i porty](docs/platformy.md)

Jeśli masz przykład nietypowego zachowania dysku, opisz go w Issues. Zastąp nazwy prywatnych plików i kont przykładowymi. Nie załączaj pełnych spisów dysków ani zawartości prywatnych dokumentów.
