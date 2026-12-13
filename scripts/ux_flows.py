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


def zoned_map(product, origins=None):
    """Keep global state IDs when dividing a dense map by the origin of each edge."""
    zones = product["zones"]
    choices = set(product["choices"])
    nodes = product["nodes"]
    edges = [edge for edge in product["edges"] if origins is None or edge[0] in origins]
    visible = set(nodes) if origins is None else {key for edge in edges for key in edge[:2]}
    zone_of = {}
    yield "flowchart LR"
    if not choices <= nodes.keys():
        raise ValueError("Nieznany stan decyzji")
    for i, (name, keys) in enumerate(zones.items()):
        for key in keys:
            if key not in nodes or key in zone_of:
                raise ValueError(f"Nieznany lub powtórzony stan w sekcji {name}")
            zone_of[key] = i
        if not visible.intersection(keys):
            continue
        yield f'  subgraph zone{i}["{quoted(name)}"]'
        yield "    direction TB"
        for key in keys:
            if key not in visible:
                continue
            left, right = ("{", "}") if key in choices else ("[", "]")
            yield f'    {key}{left}"{key} · {quoted(nodes[key])}"{right}'
        yield "  end"
    if zone_of.keys() != nodes.keys():
        raise ValueError("Każdy stan musi należeć do sekcji")
    for start, end, cost, label in edges:
        text = f'{cost} · {quoted(label)}'
        if zone_of[start] != zone_of[end]:
            yield f'  {start} -. "{text}" .-> {end}'
        else:
            yield f'  {start} -->|"{text}"| {end}'
    yield "  classDef state fill:#f1f5f9,stroke:#64748b,color:#0f172a"
    yield "  classDef decision fill:#fde68a,stroke:#d97706,color:#78350f"
    for style, keys in [("state", visible - choices), ("decision", visible & choices)]:
        if keys:
            yield f"  class {','.join(sorted(keys))} {style}"


def section(product, costs):
    nodes = product["nodes"]
    yield from ("", "## " + product["name"], "", product["source"], "")
    if product.get("splitByZone"):
        for name, origins in product["zones"].items():
            yield from ("### " + name, "", "```mermaid")
            yield from zoned_map(product, origins)
            yield from ("```", "")
    elif "zones" in product:
        yield "```mermaid"
        yield from zoned_map(product)
        yield from ("```", "")
    else:
        yield "```mermaid"
        yield "flowchart TD"
        for key, name in nodes.items():
            yield f'  {key}["{key} · {quoted(name)}"]'
        for start, end, cost, label in product["edges"]:
            arrow = "-->" if cost else "-.->"
            yield f'  {start} {arrow}|"{cost} · {quoted(label)}"| {end}'
        yield from ("```", "")
    yield from ("### Macierz przejść bezpośrednich", "")
    yield from table(["Z ↓ / Do →", *nodes], (
        [start, *(costs.get((start, end), "·") for end in nodes)] for start in nodes
    ))


def options(startup, places, advisor=False, cleanup=False):
    if sum((startup, places, advisor, cleanup)) > 1:
        raise ValueError("Wybierz jedną mapę UX")
    if cleanup:
        return "porzadki-przejscia", " --cleanup"
    if advisor:
        return "analizy-przejscia", " --advisor"
    if places:
        return "miejsca-przejscia", " --places"
    return ("autostart-przejscia", " --startup") if startup else ("przejscia", "")


def introduction(data, startup, places, advisor=False, cleanup=False):
    if cleanup:
        return [
            "# Od wyniku Auto Care do Kosza i z powrotem", "",
            "[Mapa skanowania](przejscia.md) · [Próby porządków](plan.md#pierwsze-porządki-w-auto-care)",
            "", data["method"], "",
        ]
    if advisor:
        return [
            "# Od skanu do zapisanej oceny", "",
            "[Zakres danych i zgoda](agenci.md#asystent-skanu)", "", data["method"], "",
        ]
    if places:
        return [
            "# Klasyczny pasek i Miejsca · MyCleanMacTool 0.10.0", "",
            "[Zadania i plan próby](nawigacja.md) · [Kod paska](../Sources/MyCleanMacTool/App.swift)", "",
            data["method"], "",
        ]
    return [
        "# Autostart · od listy do wyjaśnienia", "",
        "[Jak czytać wpisy i chronić dane](autostart.md) · "
        "[Mapa skanowania dysku](przejscia.md)", "",
        data["method"], "",
        "Szary prostokąt oznacza stan, żółty romb wybór, a przerywana strzałka przejście "
        "między sekcjami. W macierzy kropka oznacza brak bezpośredniego przejścia w modelu.",
        "",
    ] if startup else [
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


def render(data, startup=False, places=False, advisor=False, cleanup=False):
    scenarios = data["scenarios"]
    products = [(product, graph(product, scenarios)) for product in data["products"]]
    if not products or not scenarios:
        raise ValueError("Brak produktów lub scenariuszy")
    lines = introduction(data, startup, places, advisor, cleanup)
    rows = ([label, *(path_cell(p["paths"], key, costs) for p, costs in products)]
            for key, label in scenarios.items())
    lines.extend(table(["Scenariusz", *(p["name"] for p, _ in products)], rows))
    for product, costs in products:
        lines.extend(section(product, costs))
    stem, flag = options(startup, places, advisor, cleanup)
    source = stem + ".json"
    command = "python3 -B scripts/ux_flows.py" + flag
    lines.extend((
        "", "## Aktualizacja", "",
        f"Edytuj [graf i scenariusze]({source}). Każde przejście zawiera stan początkowy, "
        "stan końcowy, koszt i opis. W `paths` podaj wszystkie kolejne stany. "
        "Pomiń klucz przy braku danych, a dla scenariusza bez zastosowania wpisz `null`.",
        "", "```sh", command, command + " --check",
        "python3 -B tests/test_ux_flows.py", "```", "",
    ))
    return "\n".join(lines)


def generate(directory, check, startup=False, places=False, advisor=False, cleanup=False):
    stem, flag = options(startup, places, advisor, cleanup)
    source = directory / (stem + ".json")
    target = directory / (stem + ".md")
    content = render(json.loads(source.read_text(encoding="utf-8")), startup=startup,
                     places=places, advisor=advisor, cleanup=cleanup)
    if check:
        if not target.is_file() or target.read_bytes() != content.encode("utf-8"):
            raise ValueError(f"Odśwież docs/{target.name} poleceniem python3 -B scripts/ux_flows.py{flag}")
    else:
        target.write_text(content, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--places", action="store_true", help="Porównaj układy paska bocznego")
    modes.add_argument("--startup", action="store_true", help="Wybierz osobną mapę Autostartu")
    modes.add_argument("--advisor", action="store_true", help="Porównaj analizę skanów")
    modes.add_argument("--cleanup", action="store_true", help="Sprawdź porządki npm i przywracanie")
    parser.add_argument("--check", action="store_true", help="Sprawdź zgodność bez zapisu")
    try:
        args = parser.parse_args()
        generate(DOCS, args.check, startup=args.startup, places=args.places,
                 advisor=args.advisor, cleanup=args.cleanup)
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        sys.exit(f"Błąd grafu UX: {error}")
