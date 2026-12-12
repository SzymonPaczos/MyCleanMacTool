"""Checks for the UX comparison generator. Run directly with Python 3."""
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import ux_flows


class UXFlowsTest(unittest.TestCase):
    def setUp(self):
        self.product = {
            "name": "Demo", "source": "Fixture",
            "nodes": {"A": "Start", "B": "Skan", "C": "Wynik"},
            "edges": [["A", "B", 1, "Uruchom"], ["B", "C", 0, "Gotowe"]],
            "paths": {"manual": ["A", "B", "C"], "auto": ["B", "C"], "other": None},
        }
        self.data = {"scenarios": {k: k for k in ("manual", "auto", "unknown", "other")},
                     "products": [self.product]}

    def test_explicit_routes_matrix_and_map_share_costs(self):
        text = ux_flows.render(self.data)
        self.assertIn("| manual | **1** · A→B→C |", text)
        self.assertIn("| auto | **0** · B→C |", text)
        self.assertIn("| unknown | ? |", text)
        self.assertIn("| other | — |", text)
        self.assertIn("| B | · | · | 0 |", text)
        self.assertIn('B -.->|"0 · Gotowe"| C', text)

    def test_rejects_ambiguous_edges_unknown_states_and_invalid_costs(self):
        for edge in [["A", "B", 0, "Duplikat"], ["C", "X", 0, "Brak"],
                     ["C", "A", 2, "Błąd"], ["C", "A", True, "Błąd"]]:
            with self.subTest(edge=edge), self.assertRaises(ValueError):
                ux_flows.graph({**self.product, "edges": self.product["edges"] + [edge]},
                               self.data["scenarios"])

    def test_scenario_must_follow_declared_edges(self):
        self.product["paths"]["manual"] = ["A", "C"]
        with self.assertRaisesRegex(ValueError, "A → C"):
            ux_flows.render(self.data)

    def test_repeat_includes_confirmation_return_and_automatic_completion(self):
        self.product["nodes"]["D"] = "Potwierdzenie"
        self.product["edges"][0][3] = "Skanuj przez Return"
        self.product["edges"].extend([["C", "D", 1, "Ponów"], ["D", "A", 1, "Potwierdź"]])
        self.data["scenarios"]["repeat"] = "Ponowienie"
        self.product["paths"]["repeat"] = ["C", "D", "A", "B", "C"]
        text = ux_flows.render(self.data)
        self.assertIn("| Ponowienie | **3** · C→D→A→B→C |", text)
        self.assertIn('A -->|"1 · Skanuj przez Return"| B', text)

    def test_check_does_not_create_or_overwrite_documentation(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            (folder / "przejscia.json").write_text(json.dumps(self.data), encoding="utf-8")
            target = folder / "przejscia.md"
            with self.assertRaises(ValueError):
                ux_flows.generate(folder, check=True)
            self.assertFalse(target.exists())
            ux_flows.generate(folder, check=False)
            ux_flows.generate(folder, check=True)
            target.write_bytes(b"edited")
            with self.assertRaises(ValueError):
                ux_flows.generate(folder, check=True)
            self.assertEqual(target.read_bytes(), b"edited")

    def test_startup_uses_separate_files_and_check_never_writes(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            source = folder / "autostart-przejscia.json"
            target = folder / "autostart-przejscia.md"
            base = folder / "przejscia.md"
            base.write_bytes(b"untouched")
            source.write_text(json.dumps({**self.data, "method": "Założenia"}), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "--startup"):
                ux_flows.generate(folder, check=True, startup=True)
            self.assertFalse(target.exists())
            ux_flows.generate(folder, check=False, startup=True)
            ux_flows.generate(folder, check=True, startup=True)
            result = target.read_text(encoding="utf-8")
            self.assertIn("(autostart-przejscia.json)", result)
            self.assertIn("ux_flows.py --startup --check", result)
            self.assertNotIn("Od skanu do folderu", result)
            target.write_bytes(b"edited")
            with self.assertRaisesRegex(ValueError, "autostart-przejscia.md"):
                ux_flows.generate(folder, check=True, startup=True)
            self.assertEqual(target.read_bytes(), b"edited")
            self.assertEqual(base.read_bytes(), b"untouched")

    def test_zones_require_one_owner_per_state_and_known_choices(self):
        self.product.update(choices=["B"], zones={"Lista": ["A", "B"], "Wynik": ["C"]})
        result = ux_flows.render(self.data)
        self.assertIn('B{"B · Skan"}', result)
        self.assertIn('B -. "0 · Gotowe" .-> C', result)
        for invalid in [{"choices": ["M"]}, {"zones": {"Lista": ["A", "B"]}},
                        {"zones": {"Lista": ["A", "B"], "Wynik": ["B", "C"]}}]:
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                ux_flows.render({**self.data, "products": [{**self.product, **invalid}]})

    def test_startup_preserves_baseline_and_requires_explicit_confirmation(self):
        baseline = json.loads((ux_flows.DOCS / "przejscia.json").read_text(encoding="utf-8"))
        self.assertEqual(len(baseline["scenarios"]), 23)
        data = json.loads((ux_flows.DOCS / "autostart-przejscia.json").read_text(encoding="utf-8"))
        product = data["products"][0]
        paths = product["paths"]
        costs = ux_flows.graph(product, data["scenarios"])
        self.assertEqual(data["scenarios"].keys(), paths.keys())
        self.assertEqual({edge for edge in costs if edge[1] == "W"}, {("V", "W")})
        self.assertEqual(costs["V", "W"], 1)
        self.assertEqual(paths["copy"], ["C", "P", "Q", "C"])
        for scenario in ("preview", "cancel", "copy", "cancel_key", "apple", "name"):
            self.assertNotIn("W", paths[scenario])
        for scenario, expected in {"open": 1, "name": 3, "apple": 2, "openai": 5}.items():
            self.assertTrue(ux_flows.path_cell(paths, scenario, costs).startswith(f"**{expected}**"))


if __name__ == "__main__":
    unittest.main()
