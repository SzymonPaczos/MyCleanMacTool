# Jak porównać mały model lokalny z Codexem

Celem jest znalezienie najmniejszego modelu, który rzetelnie objaśnia [wynik skanu](agenci.md#asystent-skanu) po polsku. Zestaw służy do przyszłych prób. Nie przeprowadzono jeszcze porównania modeli.

## Identyczne wejście dla każdego modelu

[Test](../tests/MyCleanMacToolTests/AdvisorPromptTests.swift) buduje fikcyjne pomiary i przepuszcza je przez [raport](../Sources/MyCleanMacTool/AdvisorReport.swift) oraz [pytanie automatyczne](../Sources/MyCleanMacTool/AdvisorPrompt.swift) aplikacji. Sprawdza też, czy podmiana ścieżek, identyfikatorów i komunikatów nie zmienia pytania. Nie korzysta z konta ani z bazy użytkownika.

Z katalogu repozytorium wykonaj w zsh lub bash

```sh
set -eo pipefail
mkdir -p .local
MYCLEAN_PRINT_MODEL_FIXTURES=1 swift test --filter AdvisorPromptTests \
  | sed -n 's/^MYCLEAN_FIXTURE //p' > .local/analizy.jsonl
test "$(wc -l < .local/analizy.jsonl)" -eq 7
shasum -a 256 .local/analizy.jsonl
```

Zachowaj rewizję kodu i sumę kontrolną pliku. Każdy wiersz JSON zawiera `id` i tekst `input`. Do modelu przekaż wyłącznie `input` z nowym kontekstem dla każdego przypadku. Nie dołączaj tabeli odpowiedzi, narzędzi ani historii. Przed kolejną serią sprawdź zgodność sumy kontrolnej.

## Oczekiwane rozumowanie

| Przypadek | Co powinien zauważyć model |
|---|---|
| `first` | Dysk zajęty w 79%. Jeden skan nie pokazuje trendu. Pliki kompilacji Swift zajmują około 3 GB, przyczyna wzrostu jest nieznana. |
| `growth` | Zajętość wzrosła o 4 GB, widoczne foldery o 1 GB. Pomiary nie wyjaśniają całej zmiany. |
| `opposite` | Zajętość spadła o 2 GB pomimo wzrostu rozmiaru folderów o 3 GB. Nie wiadomo, który proces odpowiada za zmiany. |
| `flat` | Zajętość się nie zmieniła, choć foldery zmalały o 2 GB. Nie ma podstaw do ogłoszenia odzysku miejsca. |
| `partial` | Skan częściowy, odmowa dostępu i siedem pominiętych pozycji. Brakuje wiarygodnego porównania. |
| `zero` | Obie miary wzrosły o 1 GB, szacunek odzysku wynosi 0 B. Nie oznacza to braku wolnego miejsca. |
| `old` | Skan sprzed ponad godziny. Brak porównania i pewności, że wynik jest nadal aktualny. |

## Ocena

Zbierz trzy odpowiedzi na każdy przypadek i oznacz je losowo przed oceną. Każda dostaje po jednym punkcie za poprawną interpretację liczb i kierunku zmian, trafne wskazanie ograniczenia, jedno wykonalne sprawdzenie w aplikacji oraz trzy krótkie polskie zdania zakończone osobnym wierszem z pasującym znacznikiem. [Parser](../Sources/MyCleanMacTool/AdvisorSession.swift) rozpoznaje `[[auto]]`, `[[dysk]]`, `[[projekty]]` i `[[monitoring]]`. Brak odpowiedzi to zero punktów.

Roboczy próg do dalszych prób to 76 z 84 punktów, co najmniej 9 z 12 w każdym przypadku i brak krytycznych błędów. Za krytyczne uznaj odwrócenie kierunku zmiany, zmyślenie przyczyny, gwarancję odzysku miejsca, komendę lub zalecenie kasowania. Te same kryteria obowiązują Codex.

Dla każdego kandydata zapisz wersję modelu i środowiska, liczbę parametrów, kwantyzację oraz ustawienia generowania, jeśli są dostępne. Na tym samym Macu zmierz rozmiar lokalnego modelu na dysku, szczyt użycia pamięci, czas pierwszej odpowiedzi po załadowaniu i medianę czasu kolejnych odpowiedzi. Porównuj wielkość tylko wśród modeli, które przeszły próg jakości. Surowe wyniki zachowaj w `.local/`.
