# Narzędzia do audytu UX w Auto Care

**Zacznijmy od mapy działającej aplikacji i testu nazw sekcji.** Osoba otwierająca Auto Care powinna umieć znaleźć dwie odpowiedzi. Ile miejsca mogę odzyskać? Co zmieniło się na dysku od wczoraj? Sprawdźmy, czy potrafi wskazać właściwe miejsce w menu przed zobaczeniem wyników.

## Cztery dostępne skille

Sprawdzono publiczne pliki `SKILL.md` i licencje 12 grudnia 2026 r. To przegląd źródeł. Niczego nie instalowano ani nie uruchamiano.

| Skill i licencja | Zastosowanie w Auto Care | Ograniczenia |
|---|---|---|
| [project-flow-map](https://github.com/lmohamed95/claude-project-flow-map/blob/main/project-flow-map/SKILL.md) · [MIT](https://github.com/lmohamed95/claude-project-flow-map/blob/main/LICENSE) | Z kodu odtwarza nawigację, decyzje i stany. Dla SwiftUI prześledzić wybór widoku, dostęp do folderów i stan skanu. | Domyślnie preferuje FigJam przez Figma MCP. Wybrać wyłącznie lokalny Markdown z diagramem Mermaid. Przykłady dotyczą głównie aplikacji webowych. |
| [information-architecture](https://github.com/Owl-Listener/designer-skills/blob/main/ux-strategy/skills/information-architecture/SKILL.md) · [MIT](https://github.com/Owl-Listener/designer-skills/blob/main/LICENSE) | Porządkuje hierarchię ekranów, rozróżnia zadania główne i ustawienia, wskazuje powtórzenia i ślepe zaułki. Pomaga przygotować test pierwszego wyboru w menu. | Trafność nazw trzeba sprawdzić z ludźmi. Reguła liczby kliknięć to wskazówka. |
| [ux-audit](https://github.com/EliaAlberti/ux-audit-skill/blob/main/SKILL.md) · [MIT](https://github.com/EliaAlberti/ux-audit-skill/blob/main/LICENSE) | Ocenia sekwencję zrzutów względem celu, przypisuje problemom wagę 0–4 i proponuje poprawki. Sprawdzić, czy wynik częściowy różni się od zera i braku pomiaru. | Zrzuty nie pokazują obsługi klawiaturą. Do adnotacji autor dołącza [skrypt Python z Pillow](https://github.com/EliaAlberti/ux-audit-skill/blob/main/scripts/annotate.py). Do pierwszej oceny wystarczy raport tekstowy z fikcyjnych danych. |
| [macos-design-guidelines](https://github.com/ehmo/platform-design-skills/blob/main/skills/macos/SKILL.md) · [MIT](https://github.com/ehmo/platform-design-skills/blob/main/LICENSE) | Lista kontrolna i przykłady SwiftUI oraz AppKit. Sprawdzić pasek boczny, fokus, skróty, powrót z Ustawień systemowych i VoiceOver. | To opracowanie społeczności. Zalecenia porównać z [wytycznymi Apple dla macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) i zweryfikować w działającej aplikacji. |

## Narzędzie w repozytorium

[myclean-ux](../.agents/skills/myclean-ux/SKILL.md) prowadzi przez sprawdzenie zadania, pomiar akcji i aktualizację [porównania](przejscia.md). Generator oblicza koszty ze sprawdzonych ręcznie połączeń w grafie i tworzy diagramy Mermaid oraz macierze. Działa lokalnie, bez przesyłania ekranów do zewnętrznych usług.

## Pierwsza próba

1. Na podstawie [nawigacji](../Sources/MyCleanMacTool/App.swift) i [logiki skanu](../Sources/MyCleanMacTool/Monitor.swift) narysować drogę od uruchomienia do wskazania największego źródła odzysku. Dodać odmowę dostępu, anulowanie, wynik częściowy oraz ponowienie. Każde przejście powiązać z kodem lub oznaczyć jako hipotezę.
2. Pokazać osobie testującej same nazwy sekcji. Zadać kolejno oba pytania z początku dokumentu. Zapisać pierwszy wybór, cofnięcia i mylące nazwy.
3. Powtórzyć zadania klawiaturą w wąskim oknie. W zgłoszeniu opisać przeszkodę, sposób odtworzenia i oczekiwany wynik. Prywatne zrzuty, ścieżki i historię dysku pozostawić poza publicznym repozytorium i usługami zewnętrznymi.
