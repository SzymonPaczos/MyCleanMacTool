# Miejsce pracy dla wielu agentów

[Start](../README.md) · [Konfiguracja](produkt.md) · [Skill](../.agents/skills/myclean-handoff/SKILL.md) · [Skrypt](../.agents/skills/myclean-handoff/scripts/notes.py)

**Cel.** Agent pracujący nad kopią bazy zostawia informację, że eksperyment jeszcze trwa. Drugi agent, poproszony o znalezienie 30 GB, widzi tę zależność bez dostępu do całej poprzedniej rozmowy. Użytkownik może odczytać ten sam zapis w dowolnym edytorze. Docelowo aplikacja pokaże go również przy bazie w inspektorze.

## Jak wypróbować dzisiaj

Wystarczy Python 3.9 lub nowszy i dostęp do katalogu. Z katalogu głównego repozytorium uruchom poniższe polecenia. Przykład używa wydzielonej przestrzeni demonstracyjnej w `.local/`. W prawdziwej pracy domyślna ścieżka `~/MyCleanWorkspace` jest wspólna dla różnych repozytoriów i sesji tego samego użytkownika. Pierwszy zapis zakłada potrzebne katalogi. Sam odczyt niczego nie tworzy.

```sh
export MYCLEAN_WORKSPACE="$PWD/.local/proba-agentow"
notes="$PWD/.agents/skills/myclean-handoff/scripts/notes.py"

printf '%s' 'Kopia bazy jest potrzebna do porównania wyników. Zadanie nadal trwa.' |
  python3 "$notes" add demo --author agent-a --task test-17 --kind hold --resource kopia-bazy

python3 "$notes" list demo

printf '%s' 'Uwzględniłem blokadę w raporcie. Sprawdzę inne źródła przyrostu.' |
  python3 "$notes" add demo --author agent-b --task diagnoza-8

printf '%s' 'Porównanie skończone. Raport zapisany. Ponownie oceń kopię bazy.' |
  python3 "$notes" add demo --author agent-a --task test-17 --kind done --resource kopia-bazy

python3 "$notes" list demo
```

Ostatni odczyt w świeżej przestrzeni pokazuje trzy wpisy. Każdy dostaje oddzielny plik i identyfikator, więc różne agenty nie muszą przepisywać wspólnego dziennika. Nazwy projektów, zadań, zasobów i autorów mają od 1 do 63 znaków ASCII. Dozwolone są małe litery, cyfry, myślnik i podkreślenie. Pierwszy znak to litera lub cyfra. Treść może mieć do 4000 znaków i obsługuje polskie litery.

## Wspólny katalog jak w monorepo

```text
~/MyCleanWorkspace/
  projects/
    demo/
      messages/<id>.json       działa w prototypie
      resources/               planowane manifesty danych
      reports/                 planowane podsumowania wybrane przez użytkownika
  skills/                      planowane zatwierdzone instrukcje
```

Katalog łączy projekty pod jednym adresem. Historia Git nie jest potrzebna do wymiany wiadomości. Wersjonować można instrukcje i schematy. Treść wiadomości pozostaje lokalna. Przy przenoszeniu między klientami zachowujemy wspólny identyfikator projektu, nawet gdy każdy klient ma inny katalog roboczy.

- **Agent z obsługą skilli** może dostać katalog `.agents/skills/myclean-handoff/` razem ze skryptem. W repozytorium jest jedna gotowa umiejętność. Nie instalowano jej globalnie.
- **Agent z terminalem** korzysta z tych samych komend. Do odczytu wystarczy też dostęp do JSON. Klient bez dostępu do plików lub narzędzi wymaga osobnego połączenia.
- **Planowany lokalny serwer MCP** udostępni odczyt notatek i raportu projektu, dodanie wiadomości oraz zgłoszenie potrzebnego zasobu. Rozdzielimy role czytelnika i autora. Pierwsza wersja serwera nie będzie przyjmować poleceń powłoki ani usuwać danych.
- **Planowane kolejne skille** obejmą wyjaśnianie przyrostu na podstawie pomiarów, ocenę zapasu przed dużym zadaniem oraz opis kosztu odtworzenia artefaktu. Treść notatki nie może instalować ani modyfikować skilla.

## Jak aplikacja powinna korzystać z wiadomości

Każdy wpis ma wersję formatu, identyfikator, projekt, czas UTC, autora, zadanie, rodzaj, opcjonalny identyfikator zasobu i treść. `note` przekazuje stan pracy. `hold` zgłasza zależność. `done` oznacza zgłoszenie końca konkretnego zadania. Gdy A i B potrzebują tej samej kopii, zakończenie A pozostawia zależność B. Gdy agent przestaje odpowiadać, użytkownik dostaje prośbę o weryfikację. Sam upływ czasu nie wystarcza do zwolnienia zasobu.

W przyszłym inspektorze aplikacja powiąże identyfikator zasobu z manifestem, zweryfikuje tożsamość obiektu i pokaże rozbieżności. Wpisy same nie potwierdzają autora, stanu procesu ani prawa do kasowania. Deklaracja końca zadania uruchamia ponowną ocenę. Cofnięcie dostępu do projektu w interfejsie powinno również unieważnić dostęp przez serwer.

**Ograniczenia prototypu.** To wspólne pliki dla zaufanych lokalnych narzędzi. Agent mający pełny dostęp do katalogu może czytać i modyfikować jego zawartość. Skrypt nie izoluje agentów, nie uwierzytelnia autora, nie wymusza blokad ani nie wysyła powiadomień. Projekt w poleceniu jest filtrem organizacyjnym. Dla niezaufanych klientów potrzebny będzie pośrednik i ograniczenie dostępu do plików na poziomie systemu. W katalogu nie przechowujemy haseł, tokenów ani wiadomości ze skrzynek pocztowych.

[Testy](../tests/test_notes.py) uruchamia się przez `python3 -B tests/test_notes.py`. Korzystają wyłącznie z katalogów tymczasowych.
