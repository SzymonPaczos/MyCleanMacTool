# Autostart w MyCleanMacTool 0.9.0

**Chcesz ustalić, do czego służy wpis w tle?** Wybierz **Autostart** na pasku bocznym. Jeśli uda się odczytać wpisy, po lewej zobaczysz listę, a po prawej szczegóły pierwszej pozycji. Do wyszukiwania i zmiany wyświetlanej nazwy wystarczy sam Mac. Wyjaśnienie AI jest opcjonalne.

## Znajdź i nazwij wpis

1. Naciśnij **⌘F** i wpisz fragment nazwy, identyfikatora, programu lub harmonogramu. Kliknij wynik albo użyj strzałek, gdy lista ma fokus. Jeśli nic nie pasuje, wyczyść wyszukiwanie. **⌘R** odświeża listę.
2. Po prawej stronie pod identyfikatorem sprawdź źródło, program i harmonogram. „Po załadowaniu” oznacza załadowanie definicji przez `launchd`. Może to nastąpić również poza logowaniem. „Wtorek 06:04” oznacza zadeklarowaną porę. Obecność pliku nie potwierdza, że zadanie jest aktywne lub wykonało się o tej godzinie. [Opis warunków uruchomienia w dokumentacji Apple](https://github.com/apple-oss-distributions/launchd/blob/main/man/launchd.plist.5)
3. W części **Nazwa w aplikacji** wpisz własną nazwę w jednym wierszu, do 80 znaków, lub wybierz **Użyj propozycji**. Zatwierdź przez **Zapisz** albo Return. Esc w polu odrzuca niezapisany tekst. **Przywróć** usuwa zapisaną nazwę i pokazuje lokalną propozycję.

Aplikacja wykorzystuje słowa z identyfikatora i nazwy programu. Na przykład `org.example.ocr` może otrzymać nazwę „Rozpoznawanie tekstu (OCR)”. To przypuszczenie. Oryginalny identyfikator nadal jest widoczny i można go wyszukać. [Własna nazwa](../Sources/MyCleanMacTool/StartupNames.swift) trafia do lokalnych preferencji pod skrótem SHA-256 ścieżki, identyfikatora i nazwy programu. Sama nazwa jest zapisana jawnie. Zmiana tych danych może przerwać powiązanie z wpisem.

## Co obejmuje lista

[Odczyt](../Sources/MyCleanMacTool/StartupCatalog.swift) obejmuje pliki `.plist` bezpośrednio w trzech katalogach. [Apple opisuje osobno agentów użytkownika i demony systemowe](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/CreatingLaunchdJobs.html).

| Źródło | Zakres |
|---|---|
| `~/Library/LaunchAgents` | Agent bieżącego użytkownika |
| `/Library/LaunchAgents` | Agent dostępny dla użytkowników Maca |
| `/Library/LaunchDaemons` | Demon działający na poziomie systemu |

Aplikacja pomija katalog `/System`, pakiety aplikacji, podfoldery, dowiązania, rozpoznane kopie zapasowe i pliki większe niż 512 KiB. Licznik „Pominięto” obejmuje niedostępne katalogi oraz kandydatów, których nie udało się bezpiecznie odczytać. Brak wpisów na liście nie wyklucza innych [elementów logowania i usług zarejestrowanych przez aplikacje](https://developer.apple.com/documentation/servicemanagement/updating-helper-executables-from-earlier-versions-of-macos).

Odczyt nie uruchamia programów, nie otwiera ich skryptów i nie włącza ani nie wyłącza usług. Pole programu pokazuje samą końcową nazwę z `Program` lub z pierwszego elementu `ProgramArguments`. Jeśli nie da się jej ustalić, zobaczysz „Nie ustalono”. Pliki systemowe pozostają bez zmian.

## Kiedy dane mogą opuścić Maca

**Zapytaj AI** otwiera [podgląd danych](../Sources/MyCleanMacTool/StartupAskSheet.swift) jednej pozycji. Samo otwarcie okna niczego nie wysyła. Przykład fikcyjnego wpisu wygląda tak.

```text
Label: org.example.ocr
Program: python3
Trigger: StartCalendarInterval
```

Znak `?` oznacza nieznaną wartość. Model dostaje typ wyzwalacza bez dokładnego harmonogramu. [Kod zapytania](../Sources/MyCleanMacTool/StartupExplanation.swift) pomija Twoją nazwę, ścieżki, dodatkowe argumenty, zmienne środowiskowe, inne wpisy i historię skanów. **Identyfikator i nazwa programu mogą ujawnić nazwę projektu lub organizacji.** Jeśli nie chcesz ich udostępniać, wybierz model lokalny albo **Anuluj**.

### Własny czat bez klucza API

W podglądzie wybierz **Kopiuj pytanie**. Po komunikacie **Skopiowano** możesz nacisnąć **Anuluj**. W schowku pozostaje zwykły tekst z trzema polami oraz prośbą o wyjaśnienie wpisu. Klucz API nie trafia do schowka. Aplikacja nie wysyła pytania do żadnego modelu. Jeśli wkleisz tekst do własnego czatu, obowiązują zasady tej usługi.

Kopiowanie zastępuje poprzednią zawartość schowka. Przy włączonym [uniwersalnym schowku Apple](https://support.apple.com/pl-pl/102430) tekst może być dostępny także na innych Twoich urządzeniach.

### Odpowiedź w aplikacji

| Wybór | Co dzieje się po potwierdzeniu |
|---|---|
| **Apple · na Macu** | **Zapytaj na Macu** używa [lokalnego modelu Apple](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel). Potrzebujesz macOS 26 lub nowszego, wersji aplikacji z obsługą Foundation Models oraz dostępnego modelu Apple Intelligence. Aplikacja wybiera polski, a jeśli jest niedostępny, angielski. Przy braku modelu lub języka nie przełącza się automatycznie na OpenAI. |
| **OpenAI · GPT-5 mini** | Wpisz swój klucz API. Dopiero **Wyślij do OpenAI** przekazuje do Responses API trzy pola z podglądu, instrukcję wyjaśnienia i ustawienia [modelu GPT-5 mini](https://developers.openai.com/api/docs/models/gpt-5-mini). Klucz służy do uwierzytelnienia w nagłówku żądania. Aplikacja czyści pole i nie zapisuje klucza. [API ma osobne rozliczenie od ChatGPT](https://help.openai.com/en/articles/9039756-managing-billing-for-chatgpt-and-the-api-platform). |

Po wysłaniu **Anuluj** przerywa oczekiwanie. Nie cofnie już przekazanych danych ani ewentualnej opłaty. Po błędzie aplikacja nie ponawia żądania automatycznie. Odpowiedź jest sugestią. Jeśli nazwa Ci odpowiada, możesz ją skopiować, zamknąć okno i zapisać samodzielnie.

Aplikacja ustawia `store: false`. Nadal mogą powstawać dzienniki monitorowania nadużyć zawierające treść pytania i odpowiedzi. OpenAI domyślnie przechowuje je do 30 dni, z wyjątkami prawnymi i dotyczącymi bezpieczeństwa. Dane API domyślnie nie służą do trenowania modeli. [Zasady przetwarzania danych OpenAI](https://developers.openai.com/api/docs/guides/your-data)

## Weryfikacja w projekcie

[Mapa przejść i kosztów](autostart-przejscia.md) opisuje 19 scenariuszy na podstawie kodu interfejsu. [Testy odczytu](../tests/MyCleanMacToolTests/StartupCatalogTests.swift) używają plików tymczasowych. [Testy nazw](../tests/MyCleanMacToolTests/StartupNamesTests.swift) sprawdzają zapis i wyszukiwanie, a [testy zapytań](../tests/MyCleanMacToolTests/StartupExplanationTests.swift) podstawiają odpowiedzi serwera. Kontrola mapy sprawdza zgodność Markdown z opisem przejść. Osobnej próby w aplikacji wymaga obsługa klawiaturą i VoiceOver.

```sh
python3 -B tests/test_ux_flows.py
python3 -B scripts/ux_flows.py --startup --check
```
