"""Generate a Polish UX comparison from declared routes through directed graphs."""
import argparse
import json
from pathlib import Path
import re
import sys

DOCS = Path(__file__).resolve().parents[1] / "docs"


def graph(product, scenarios):
    """Validate costs once. Reject ambiguous hops rather than guessing an action."""
    nodes, paths = product["nodes"], product["paths"]
    if not nodes or not all(re.fullmatch(r"[A-Z][A-Z0-9_]*", key) for key in nodes):
        raise ValueError("Identyfikatory stanów powinny mieć postać A, B, C1…")
    if paths.keys() - scenarios.keys():
        raise ValueError(f"Nieznane scenariusze: {sorted(paths.keys() - scenarios.keys())}")
    costs = {}
    for start, end, cost, label in product["edges"]:
        if start not in nodes or end not in nodes or (start, end) in costs:
            raise ValueError(f"Nieznany stan lub powtórzone przejście {start} → {end}")
        if type(cost) is not int or cost not in (0, 1) or not label.strip():
            raise ValueError(f"Nieprawidłowy koszt lub opis {start} → {end}")
        costs[start, end] = cost
    return costs


def path_cell(paths, scenario, costs):
    # The same destination can follow a manual action or an automatic scan.
    if scenario not in paths:
        return "?"
    route = paths[scenario]
    if route is None:
        return "—"
    if not isinstance(route, list) or len(route) < 2:
        raise ValueError(f"Brak przejść w scenariuszu {scenario}")
    total = 0
    for start, end in zip(route, route[1:]):
        if (start, end) not in costs:
            raise ValueError(f"Scenariusz {scenario} nie ma przejścia {start} → {end}")
        total += costs[start, end]
    return f"**{total}** · " + "→".join(route)


def table(header, rows):
    for row in [header, ["---"] * len(header), *rows]:
        yield "| " + " | ".join(str(item).replace("|", r"\|") for item in row) + " |"


def quoted(label):
    return label.replace('"', "#quot;").replace("|", "#124;").replace("\n", " ")


def section(product, costs):
    nodes = product["nodes"]
    yield from ("", "## " + product["name"], "", product["source"], "", "```mermaid", "flowchart TD")
    for key, name in nodes.items():
        yield f'  {key}["{key} · {quoted(name)}"]'
    for start, end, cost, label in product["edges"]:
        arrow = "-->" if cost else "-.->"
        yield f'  {start} {arrow}|"{cost} · {quoted(label)}"| {end}'
    yield from ("```", "", "### Macierz przejść bezpośrednich", "")
    yield from table(["Z ↓ / Do →", *nodes], (
        [start, *(costs.get((start, end), "·") for end in nodes)] for start in nodes
    ))


def render(data):
    scenarios = data["scenarios"]
    products = [(product, graph(product, scenarios)) for product in data["products"]]
    if not products or not scenarios:
        raise ValueError("Brak produktów lub scenariuszy")
    lines = [
        "# Od skanu do folderu", "",
        "Tabela porównuje liczbę świadomych działań. Nie mierzono czasu ani łatwości obsługi. "
        "Pod każdą mapą widać koszty pojedynczych przejść.",
        "",
        "**1** oznacza jedną akcję w aplikacji, np. kliknięcie lub naciśnięcie Return, "
        "**0** przejście automatyczne. "
        "Zaczynamy od otwartego okna bez poprzedniego wyniku, chyba że podano inny stan. "
        "Pomijamy uruchomienie aplikacji, przewijanie i decyzje w oknach macOS.",
        "",
        "Litery wskazują kolejne stany na mapie danego produktu. **?** oznacza brak danych, "
        "**—** scenariusz bez zastosowania. Kropka w macierzy oznacza brak bezpośredniego "
        "przejścia w opisanym grafie. Niektóre drogi są dostępne tylko przy określonym stanie skanu.",
        "",
    ]
    rows = ([label, *(path_cell(p["paths"], key, costs) for p, costs in products)]
            for key, label in scenarios.items())
    lines.extend(table(["Scenariusz", *(p["name"] for p, _ in products)], rows))
    for product, costs in products:
        lines.extend(section(product, costs))
    lines.extend((
        "", "## Aktualizacja", "",
        "Edytuj [graf i scenariusze](przejscia.json). Każde przejście zawiera stan początkowy, "
        "stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. "
        "Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.",
        "", "```sh", "python3 -B scripts/ux_flows.py", "python3 -B scripts/ux_flows.py --check",
        "python3 -B tests/test_ux_flows.py", "```", "",
    ))
    return "\n".join(lines)


def generate(directory, check):
    content = render(json.loads((directory / "przejscia.json").read_text(encoding="utf-8")))
    target = directory / "przejscia.md"
    if check:
        if not target.is_file() or target.read_bytes() != content.encode("utf-8"):
            raise ValueError("Odśwież docs/przejscia.md poleceniem python3 -B scripts/ux_flows.py")
    else:
        target.write_text(content, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Sprawdź zgodność bez zapisu")
    try:
        generate(DOCS, parser.parse_args().check)
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        sys.exit(f"Błąd grafu UX: {error}")
