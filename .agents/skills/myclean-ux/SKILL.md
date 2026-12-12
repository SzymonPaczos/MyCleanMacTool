---
name: myclean-ux
description: Audytuj ścieżki użytkownika w MyCleanMacTool, gdy zmienia się nawigacja, skan, podgląd lub obsługa dostępów. Policz kroki i odtwórz mapę przejść. Nie stosuj do samej kosmetyki kodu.
---

# Audyt ścieżek MyCleanMacTool

Zacznij od celu wyrażonego językiem użytkownika. Przykładowe zadanie do testu brzmi „Znajdź największy folder, który da się odtworzyć, i powiedz, co stracisz po usunięciu jego zawartości”. Podczas testu odnajdywania funkcji pomiń podpowiedzi z nazwami przycisków.

1. Porównaj stan wejścia, decyzje i wynik w [grafie](../../../docs/przejscia.json) z kodem nawigacji, skanu i badanego ekranu. Rozdziel pierwsze uruchomienie, istniejący wynik i skan w tle. Zapisz wersję i rodzaj dowodu. Oddziel obserwację działającego interfejsu od wniosku z kodu lub instrukcji.
2. Przejdź ścieżkę na danych testowych. Przy minimalnym rozmiarze okna sprawdź, czy akcja jest widoczna przed przewinięciem. Sprawdź klawiaturę, powrót ze szczegółów, przerwanie i ponowienie. Rozróżnij zero, brak odczytu, wynik częściowy i poprzedni pomiar. Dla każdej akcji zapisz stan po wykonaniu. Zatrzymaj próbę przed zmianą danych, zakupem lub udzieleniem dostępu.
3. Zmień właściwy produkt w grafie lub dodaj nowy, zachowując historyczny punkt odniesienia. Pole edges zawiera stan początkowy, końcowy, koszt i etykietę. W paths podaj faktyczną kolejność stanów. Licz jedno celowe polecenie jako 1 i samoczynną zmianę jako 0. Nieznaną ścieżkę pomiń, a brak zastosowania oznacz null. Nie wyciągaj wniosków o czasie ani zrozumieniu z samej liczby akcji.
4. Od katalogu głównego uruchom poniższe polecenia. Przejrzyj różnice w [mapach i macierzach](../../../docs/przejscia.md). Sprawdź, czy zmiana celu lub punktu startowego nie zafałszowała porównania.

```sh
python3 -B scripts/ux_flows.py
python3 -B scripts/ux_flows.py --check
python3 -B tests/test_ux_flows.py
```

W raporcie wybierz najważniejszą przeszkodę, wskaż dowód i zaproponuj próbę, która rozstrzygnie, czy poprawka pomaga. Do porównań użyj [matrycy funkcji](../../../docs/konkurencja.md). Lokalny materiał z prywatnymi ścieżkami przechowuj w ignorowanym katalogu roboczym. W publicznym repozytorium opisz obserwacje bez danych z prywatnego dysku.
