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


if __name__ == "__main__":
    unittest.main()
