# Współpraca w MyCleanMacTool

- Na początku sesji przeczytaj [rejestr tematów](docs/tematy.md) i sprawdź `git status --short`. Wznów pracę od zapisanego następnego kroku, uwzględniając bieżące priorytety użytkownika.
- Koordynator prowadzi rejestr. Dopisuj nowe wątki na bieżąco. Przy zmianie priorytetu zapisz, gdzie przerwano poprzedni temat i jak go wznowić. Zachowuj otwarte zadania, chyba że użytkownik je anuluje lub zastąpi.
- Zlecaj wykonanie zadań podagentom. Każdemu określ cel, zakres plików i sposób sprawdzenia wyniku. Równolegle prowadź prace o rozłącznych zakresach. Koordynator przegląda zmiany, scala je i sprawdza całość.
- Dobierz weryfikację do zmian. Testy aplikacji uruchamia `swift test`, testy notatek `python3 -B tests/test_notes.py`, a pakiet macOS buduje `./scripts/build.sh`.
- Przy wydaniach stosuj [zasady wersjonowania](docs/wersjonowanie.md). Zwiększaj Build dla każdej kolejnej kompilacji przekazywanej do użycia. Zmiany dokumentacji i lokalne testy zachowują oba numery.
- Pracuj w tle. Unikaj przywracania okien na pierwszy plan i przejmowania wskaźnika. Testuj dostępy na danych tymczasowych. Decyzje o zgodach systemowych pozostaw użytkownikowi.
- Repozytorium jest publiczne. Prywatne pomiary, lokalne ścieżki użytkownika, zrzuty i surowe notatki zachowaj w ignorowanym katalogu `.local/`. W rejestrze zapisuj tylko informacje bezpieczne do publikacji.
- Po weryfikacji zaktualizuj statusy, decyzje i następne kroki w rejestrze. Krótko podsumuj użytkownikowi po polsku, co działa, co sprawdzono i co pozostaje otwarte.
