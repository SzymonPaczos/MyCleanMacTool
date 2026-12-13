# Asystent i współpraca z agentami

[Start](../README.md) · [Konfiguracja](produkt.md) · [Skill](../.agents/skills/myclean-handoff/SKILL.md) · [Skrypt](../.agents/skills/myclean-handoff/scripts/notes.py)

## Asystent skanu

Otwórz **Asystent** w prawym górnym rogu (⇧⌘J) albo **Analizy skanów** z menu aplikacji na pasku macOS. Domyślna zakładka **Analizy** pokazuje ostatnie oceny od najnowszej. Rozwiń **Raport ze skanu**, aby porównać wniosek modelu z liczbami z tego samego pomiaru. Przycisk **Pokaż starsze analizy** wczytuje kolejną stronę. [Mapa siedmiu ścieżek](analizy-przejscia.md) porównuje dostęp do wyników w dwóch wydaniach.

### Stała analiza przez Codex

1. Wybierz **Analizuj każdy skan…** (⇧⌘A). Sprawdź zasady wysyłania i potwierdź przyciskiem **Włącz analizy** (⌘↩). Esc anuluje. Na nowej instalacji funkcja jest wyłączona.
2. Jeśli ostatni dostępny skan nie ma jeszcze wpisu w archiwum, aplikacja od razu zleci jego ocenę. Każdy kolejny udany skan folderów, ręczny lub automatyczny, uruchamia analizę. Dotyczy to również wyników częściowych z wyraźnym oznaczeniem braków. Sam minutowy odczyt wolumenu, nieudany skan i anulowanie nie uruchamiają analizy.
3. [Monitor](../Sources/MyCleanMacTool/Monitor.swift) od razu zapisuje zestawienie z czasem zakończenia skanu. Gdy Codex jeszcze odpowiada, kolejne raporty czekają w kolejce. Po błędzie można użyć **Ponów analizę** dla bieżącego zakresu. Następne skany nadal trafiają do oceny.
4. Zamknięcie okna pozostawia działający proces na pasku menu. Zakończenie aplikacji przerywa pomiary. Po ponownym uruchomieniu program odtwarza zgodę dla tego samego zakresu i wznawia kolejkę. Przerwane zapytanie może ponownie zużyć limit konta. Gotowych ocen nie wysyła ponownie.
5. **Zatrzymaj analizy** w panelu lub **Zatrzymaj automatyczne analizy** w menu macOS wyłącza wysyłanie, zatrzymuje oczekujące zadania i zachowuje oceny. Wstrzymanie samego monitoringu zatrzymuje cykliczne pomiary. Skan ręczny nadal podlega analizie. Zmiana folderów, dostępów lub dysku wymaga ponownego włączenia. Starsze oceny pozostają do wglądu z oznaczeniem innego zakresu.

### Dane i historia

- **Analizy.** [Stałe pytanie](../Sources/MyCleanMacTool/AdvisorPrompt.swift) i [podsumowanie](../Sources/MyCleanMacTool/AdvisorReport.swift) zawierają zajętość dysku, szacunek, do trzech znanych kategorii, porównanie dostępnych skanów i ograniczenia pomiaru. Aplikacja pomija nazwy projektów, ścieżki, treści plików, dokładny czas, surowe błędy i rozmowę. Każde pytanie zużywa limit konta. Nie ma limitu liczby analiz ani czasu trwania sesji po stronie aplikacji.
- **Rozmowa.** W tej zakładce możesz zadać własne pytanie. **Podejrzyj treść** pokazuje tekst przygotowany do wysyłki, w tym skróconą poprzednią wymianę zdań, jeśli była. Sprawdź, czy w pytaniu nie ma prywatnych danych. **Wyślij** (⌘↩) korzysta z aktualnego pomiaru. Aplikacja przechowuje do 12 wymian w pamięci okna. **Wyczyść rozmowę** usuwa ten kontekst.
- **Kopiuj raport dla innego agenta.** Do systemowego schowka trafia samo zestawienie. Użytkownik wybiera, gdzie je wkleić. Działa również bez zainstalowanego klienta.

[Historia SQLite](../Sources/MyCleanMacTool/Storage.swift) zachowuje zestawienia automatyczne, chwile skanów, skrót zakresu, odpowiedzi i informacje o błędach do ręcznego wyczyszczenia. To oddzielne wpisy od szczegółowych pomiarów folderów, które wygasają po ośmiu dniach. **Wyczyść analizy…** usuwa archiwum ocen i wyłącza ich generowanie. Wyczyszczenie całej historii pomiarów w ustawieniach usuwa także analizy i bieżącą rozmowę. Zatrzymanie lub lokalne czyszczenie nie cofa wcześniejszej wysyłki. Zasady przechowywania danych przez dostawcę są odrębne.

### Połączenie i uprawnienia

Pierwszy [klient](../Sources/MyCleanMacTool/AdvisorClient.swift) korzysta z zainstalowanego [Codex CLI w trybie nieinteraktywnym](https://developers.openai.com/codex/noninteractive/) i sprawdza jego [logowanie przez ChatGPT](https://developers.openai.com/codex/auth/). Potrzebne jest zaufane narzędzie w jednym z obsługiwanych miejsc, np. `~/.local/bin` lub katalogu Homebrew. Sprawdzono wersję 0.177.3. Inne wersje mogą różnić się opcjami. Każde wywołanie zużywa limit konta. Aplikacja nie pobiera tokenu i nie łączy się z otwartym wątkiem czatu. Test połączenia wykorzystał fikcyjny pomiar. Testy automatyczne korzystają z zastępczego klienta.

Proces dostaje tekst przez standardowe wejście w pustym katalogu, z wyłączoną konfiguracją użytkownika, w trybie tymczasowym i tylko do odczytu. Wyłączamy m.in. powłokę, wyszukiwanie i sterowanie komputerem. Sam program CLI działa na koncie użytkownika i może dodawać własne instrukcje lub metadane. Podgląd obejmuje tekst przygotowany przez MyCleanMacTool.

[Odpowiedź](../Sources/MyCleanMacTool/AdvisorSession.swift) jest tekstem. Jeden dozwolony znacznik na końcu może wyświetlić przycisk otwierający Auto Care, Zajętość dysku, Projekty albo Monitoring. Użytkownik klika przycisk. Model nie uruchamia skanu, nie zmienia dostępów i nie zatwierdza porządków.

### Kolejni dostawcy

[Zgłoszenie #7](https://github.com/SzymonPaczos/MyCleanMacTool/issues/7) obejmuje wymienny sposób wysyłania pytań. Następny krok to [porównanie małych modeli lokalnych](ocena-modeli.md) na siedmiu syntetycznych raportach. Przed zmianą dostawcy potrzebne będą osobny wybór, odrębna zgoda i test przerwania trwającej analizy. Pełne sterowanie oraz historia wykonanych kroków pozostają do zaprojektowania. Poniższe notatki są odrębnym, dobrowolnym eksperymentem.

## Ocena planu porządków

Od 0.14.0 w **Ustawienia → Tryb deweloperski** można wybrać **Codex** albo **Claude**. Domyślna opcja **Wyłączona** zachowuje lokalną ścieżkę porządków. Ustawienie dotyczy przenoszenia plików do Kosza i przywracania z historii. Od 0.15.0 obejmuje npm, pip i Yarn. Jest niezależne od analizy skanów. Nie obejmuje innych aplikacji, poleceń powłoki ani utrzymania wewnętrznych danych aplikacji.

1. Na ekranie potwierdzenia wybierz **Pokaż dane**. [Zapytanie](../Sources/MyCleanMacTool/CleanupReview.swift) zawiera kierunek, kategorię pamięci, liczbę i rozmiar plików, rozmiar największego, stan przerwania i opis lokalnych kontroli. Przy przywracaniu liczba i maksimum dotyczą pierwotnej partii, a pozostały rozmiar pochodzi z dziennika. Ścieżki, skróty, nazwy plików, zawartość i rozmowy pozostają poza zapytaniem.
2. **Poproś o ocenę** uruchamia osobne wywołanie wybranego narzędzia. Każde może zużyć limit konta. Model ocenia ryzyko na podstawie podsumowania. Nie ma podglądu plików ani wiedzy, czy trwa instalacja. To osobne wywołanie bez historii otwartego czatu. Narzędzie może dodawać własne instrukcje i metadane.
3. [Koordynator](../Sources/MyCleanMacTool/NPMCleanup.swift) akceptuje tylko ustalone kody odpowiedzi. Interfejs pokazuje ich znaczenie po polsku. Odmowa wstrzymuje operację. Po błędzie można użyć **Spróbuj ponownie**. **Anuluj** odrzuca ocenę i spóźnione odpowiedzi. Nie cofa wysłanego zapytania.
4. Po zgodzie modelu nadal trzeba wybrać **Przenieś do Kosza** lub **Przywróć**. Aplikacja wiąże ocenę z konkretnymi plikami lub wpisem dziennika i zakresem. Sprawdza je lokalnie przed działaniem. Upoważnienie do potwierdzenia jest jednorazowe i pozostaje tylko w pamięci. Wynik recenzji trafia do osobnego dziennika. Awaryjne wycofywanie przygotowania jest częścią tej samej operacji. Po ponownym otwarciu planu trzeba poprosić o nową ocenę.

**Wymagania.** Codex CLI korzysta z logowania przez ChatGPT, tak jak asystent skanu. [Klient Claude](../Sources/MyCleanMacTool/ClaudeReviewClient.swift) wymaga Claude Code z obsługą użytych flag oraz osobistego logowania Pro lub Max. Uruchamia proces bez dostępnych narzędzi wykonawczych, z wyłączonymi rozszerzeniami i zapisem sesji. Odmawia uruchomienia przy wykrytych lokalnych politykach administratora. Błąd nie powoduje przełączenia dostawcy. Jeśli przywracanie musi się odbyć bez sieci, zamknij podgląd, wyłącz ocenę w Ustawieniach i wróć do historii porządków.

**Sprawdzenie.** Obaj klienci zwrócili prawidłowy kod dla fikcyjnego planu. [Testy operacji](../tests/MyCleanMacToolTests/NPMCleanupTests.swift) sprawdzają m.in. odmowę, anulowanie, ponowienie, wymaganie oddzielnych ocen, zamianę plików o jednakowej wielkości i zmianę treści po zgodzie. Testy automatyczne korzystają z atrap i tymczasowych katalogów.

## Dziennik decyzji AI

**Auto Care → Historia porządków → Decyzje AI** pokazuje od najnowszej do 200 ostatnich prób oceny. Każde ponowienie ma osobny wpis. Recenzje sprzed 0.15.0 nie były zapisywane. Zwykłe skany i porządki bez recenzji nie dodają wpisów.

- **Ocena** pokazuje narzędzie, czas, kierunek, kategorię i rozmiar planu. Odmowa wskazuje jedną z trzech przyczyn przekazanych kodem przez model. Błąd odpowiedzi i anulowanie mają osobne oznaczenia.
- **Wykonanie** pokazuje, czy operacja rozpoczęła się po zgodzie. Po wykonaniu można porównać liczbę przeniesionych bajtów ze zmianą wolnego miejsca. Na saldo mogą wpływać inne procesy. Przywracanie z historią AI ma własną ocenę i wynik.
- **Przerwanie** nie uruchamia pracy ponownie. Po restarcie trwające zapytanie ma status przerwanego, zgoda bez rozpoczęcia pozostaje niewykorzystana, a niezakończona operacja ma wynik nieznany. Żeby sprawdzić pliki, użyj zakładki **Historia**.
- **Prywatność**. [Dziennik](../Sources/MyCleanMacTool/DecisionJournal.swift) przechowuje podsumowanie liczbowe i ustalone stany w prywatnym pliku `~/Library/Application Support/MyCleanMacTool/ai-decisions/decisions.json`. Nie zawiera nazw pakietów, ścieżek, treści plików, pełnych odpowiedzi ani diagnostyki CLI. **Wyczyść dziennik…** wymaga potwierdzenia i zachowuje spisy przywracania. Czyszczenie historii pomiarów i analiz skanów nie czyści ocen porządków.

Gdy nie uda się zapisać początku recenzji, aplikacja nie wyśle zapytania. Bez zapisu zgody i rozpoczęcia operacja pozostaje zablokowana. Gdy nie powiedzie się zapis końcowy, sprawdź stan w historii porządków. [Testy dziennika](../tests/MyCleanMacToolTests/DecisionJournalTests.swift) obejmują wznowienie, ograniczenie liczby wpisów i ochronę przed podmianą pliku.

## Prototyp wspólnych notatek

**Cel.** Agent pracujący nad kopią bazy zostawia informację, że eksperyment jeszcze trwa. Drugi agent, poproszony o znalezienie 30 GB, widzi tę zależność bez dostępu do całej poprzedniej rozmowy. Użytkownik może odczytać ten sam zapis w dowolnym edytorze. Docelowo aplikacja pokaże go również przy bazie w inspektorze.

### Jak wypróbować notatki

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
