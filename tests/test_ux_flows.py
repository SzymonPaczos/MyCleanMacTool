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
        history = [p for p in baseline["products"] if p["name"].startswith(
            ("MyCleanMacTool 0.5.0", "MyCleanMacTool 0.6.0"))]
        self.assertEqual(len(history), 2)
        self.assertEqual(len(history[0]["paths"]), 23)
        self.assertEqual(history[0]["paths"].keys(), history[1]["paths"].keys())
        self.assertTrue(history[0]["paths"].keys() <= baseline["scenarios"].keys())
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

    def test_auto_care_separates_first_scan_background_refresh_and_cancellation(self):
        data = json.loads((ux_flows.DOCS / "przejscia.json").read_text(encoding="utf-8"))
        product = next(p for p in data["products"] if p["name"].startswith("MyCleanMacTool 0.8.0"))
        costs = ux_flows.graph(product, data["scenarios"])
        paths = product["paths"]
        self.assertEqual(paths.keys(), data["scenarios"].keys())
        self.assertEqual(paths["activeFolder"], ["A", "B", "T"])
        self.assertEqual(costs["B", "T"], 0)
        self.assertEqual(paths["openWatch"], ["R", "N"])
        self.assertEqual(paths["cancelRefresh"], ["N", "X"])
        self.assertNotEqual(paths["cancel"][-1], paths["cancelRefresh"][-1])
        self.assertEqual(costs["X", "O"], 1)
        for scenario, expected in {"first": 1, "join": 1, "manual": 1, "auto": 0,
                                   "details": 2, "location": 3, "all": 1, "restoreCost": 1,
                                   "cancel": 1, "cancelAuto": 1, "retry": 1, "refresh": 1,
                                   "openWatch": 1, "cancelRefresh": 1}.items():
            with self.subTest(scenario=scenario):
                self.assertTrue(ux_flows.path_cell(paths, scenario, costs).startswith(f"**{expected}**"))

    def test_places_compares_the_same_six_goals_with_projects_pinned(self):
        data = json.loads((ux_flows.DOCS / "miejsca-przejscia.json").read_text(encoding="utf-8"))
        self.assertEqual(len(data["products"]), 2)
        keys = ["usage", "startup", "projects", "cloud", "archive", "settings"]
        self.assertEqual(list(data["scenarios"]), keys)
        for product, expected in zip(data["products"], ([1, 1, 1, 2, 2, 1], [1, 2, 1, 1, 2, 1])):
            costs = ux_flows.graph(product, data["scenarios"])
            for key, count in zip(keys, expected):
                cell = ux_flows.path_cell(product["paths"], key, costs)
                self.assertTrue(cell.startswith(f"**{count}** · A→"), cell)
        self.assertEqual(costs["A", "B"] + costs["B", "D"], 2)
        text = ux_flows.render(data, places=True)
        self.assertIn("miejsca-przejscia.json", text)
        self.assertIn("--places --check", text)
        self.assertEqual(text.count("```mermaid"), 2)

    def test_analysis_survives_restart_and_serializes_new_measurements(self):
        ux_flows.generate(ux_flows.DOCS, check=True, advisor=True)
        data = json.loads((ux_flows.DOCS / "analizy-przejscia.json").read_text(encoding="utf-8"))
        old, current = data["products"]
        self.assertIsNone(old["paths"]["busy"])
        costs = ux_flows.graph(current, data["scenarios"])
        for name, count in {"enable": 3, "decline": 3, "background": 0, "busy": 0,
                            "reopen": 1, "stop": 1, "retry": 1}.items():
            cell = ux_flows.path_cell(current["paths"], name, costs)
            self.assertTrue(cell.startswith(f"**{count}**"))

    def test_cleanup_requires_explicit_confirmation_for_both_directions(self):
        ux_flows.generate(ux_flows.DOCS, check=True, cleanup=True)
        data = json.loads((ux_flows.DOCS / "porzadki-przejscia.json").read_text(encoding="utf-8"))
        product = data["products"][0]
        paths = product["paths"]
        costs = ux_flows.graph(product, data["scenarios"])
        self.assertEqual(paths.keys(), data["scenarios"].keys())
        for confirm, operation in [("I", "J"), ("M", "N")]:
            incoming = {start: cost for (start, end), cost in costs.items() if end == operation}
            self.assertEqual(incoming, {confirm: 1})
        for scenario in ("open", "empty", "blocked", "cancelCheck", "clear", "cancel",
                         "openHistory", "cancelRestore"):
            self.assertTrue({"J", "N"}.isdisjoint(paths[scenario]))
        self.assertEqual(paths["clear"][-1], "E")
        self.assertEqual(paths["cancel"][-1], "H")
        for name, count in {"open": 1, "manual": 5, "background": 1, "move": 4,
                            "cancel": 4, "interrupt": 1, "moveError": 4, "openHistory": 1,
                            "restore": 2, "restoreAfterRestart": 3, "collision": 2,
                            "finderHelp": 1}.items():
            with self.subTest(scenario=name):
                self.assertTrue(ux_flows.path_cell(paths, name, costs).startswith(f"**{count}**"))
        with self.assertRaises(ValueError):
            ux_flows.options(False, False, advisor=True, cleanup=True)

    def test_developer_mode_needs_review_then_user_confirmation_for_each_operation(self):
        data = json.loads((ux_flows.DOCS / "porzadki-przejscia.json").read_text(encoding="utf-8"))
        normal, first_review, with_journal = data["products"]
        for reviewed in (first_review, with_journal):
            with self.subTest(version=reviewed["name"]):
                self.check_reviewed_cleanup(data["scenarios"], normal, first_review, reviewed)

    def check_reviewed_cleanup(self, scenarios, normal, first_review, reviewed):
        paths = reviewed["paths"]
        self.assertEqual(paths.keys(), scenarios.keys())
        costs = ux_flows.graph(reviewed, scenarios)
        for preview, operation, back in [("I", "J", "H"), ("M", "N", "L")]:
            pending, approved, denied, failed = [preview + str(i) for i in range(1, 5)]
            for target, required in [(pending, {preview: 1, failed: 1}),
                                     (approved, {pending: 0}), (operation, {approved: 1})]:
                incoming = {start: cost for (start, end), cost in costs.items() if end == target}
                self.assertEqual(incoming, required)
            for state in (pending, approved, denied, failed):
                self.assertEqual(costs[state, back], 1)
            self.assertEqual({end for start, end in costs if start == denied}, {back})
            self.assertEqual({end for start, end in costs if start == failed}, {back, pending})
        for key, route in paths.items():
            if normal["paths"][key] is None and first_review["paths"][key] is not None:
                self.assertTrue({"J", "N"}.isdisjoint(route), key)
        for name, count in {"enableReview": 2, "disableReview": 2, "move": 5, "manual": 6,
                            "restore": 3, "restoreAfterRestart": 4, "denyMove": 2, "denyRestore": 2,
                            "retryMove": 2, "retryRestore": 2, "cancelMoveReview": 1,
                            "cancelRestoreReview": 1, "cancelApprovedMove": 2,
                            "cancelApprovedRestore": 2}.items():
            with self.subTest(scenario=name):
                self.assertTrue(ux_flows.path_cell(paths, name, costs).startswith(f"**{count}**"))

    def test_cleanup_category_switch_and_missing_access_do_not_reuse_selection(self):
        data = json.loads((ux_flows.DOCS / "porzadki-przejscia.json").read_text(encoding="utf-8"))
        normal, reviewed, current = data["products"]
        paths = current["paths"]
        costs = ux_flows.graph(current, data["scenarios"])
        self.assertEqual([sum(p is not None for p in v["paths"].values()) for v in data["products"]],
                         [19, 29, 48])
        for key, path in paths.items():
            self.assertIsNotNone(path, key)
            if reviewed["paths"][key] is None:
                self.assertIsNone(normal["paths"][key], key)
            else:
                self.assertEqual(path, reviewed["paths"][key], key)
        self.assertEqual(paths["switchCategory"], ["H", "W1", "E"])
        self.assertEqual(paths["decisionsBack"], ["H", "X", "D", "E"])
        self.assertEqual({end for start, end in costs if start == "W2"}, {"W1", "W4"})
        self.assertEqual({end for start, end in costs if start == "W3"}, {"W4"})
        for key, count in {"yarnDetails": 2, "switchCategory": 1, "pipAccess": 2,
                           "pipAlternative": 1, "restorePipAccess": 2, "decisionsBack": 2}.items():
            with self.subTest(scenario=key):
                self.assertTrue({"I", "M", "J", "N"}.isdisjoint(paths[key]))
                self.assertTrue(ux_flows.path_cell(paths, key, costs).startswith(f"**{count}**"))

    def test_yarn_move_requires_acknowledgement_before_requesting_review(self):
        data = json.loads((ux_flows.DOCS / "porzadki-przejscia.json").read_text(encoding="utf-8"))
        current = data["products"][-1]
        paths = current["paths"]
        costs = ux_flows.graph(current, data["scenarios"])
        self.assertEqual(paths["moveYarn"], paths["yarnDetails"] + ["H", "IY"] +
                         ["I", "I1", "I2", "J", "L"])
        self.assertEqual({end for start, end in costs if start == "IY"}, {"I", "H"})
        self.assertEqual(costs["IY", "I"], 1)
        self.assertTrue(ux_flows.path_cell(paths, "moveYarn", costs).startswith("**7**"))
        self.assertEqual([key for key, route in paths.items() if "IY" in route], ["moveYarn"])

    def test_decisions_separate_approval_from_outcome_and_protect_restore_history(self):
        data = json.loads((ux_flows.DOCS / "porzadki-przejscia.json").read_text(encoding="utf-8"))
        current = data["products"][-1]
        paths = current["paths"]
        costs = ux_flows.graph(current, data["scenarios"])
        self.assertEqual(paths["openDecisions"], ["A", "L", "X"])
        self.assertEqual(paths["clearThenHistory"], ["X", "X2", "X1", "L"])
        self.assertNotIn(("X", "X1"), costs)
        self.assertEqual(costs["X", "X2"], 1)
        self.assertEqual(costs["X2", "X1"], 1)
        self.assertEqual(paths["abandonedDecision"][:3], paths["movedDecision"][:3])
        for key, count in {"openDecisions": 2, "emptyDecisions": 2, "declinedDecision": 3,
                           "abandonedDecision": 3, "cancelledDecision": 2, "failedDecision": 3,
                           "movedDecision": 3, "restoredDecision": 3, "clearDecisions": 2,
                           "cancelClearDecisions": 2, "clearThenHistory": 3,
                           "clearDecisionsError": 3}.items():
            with self.subTest(scenario=key):
                expected = {"movedDecision": {"J"}, "restoredDecision": {"N"}}.get(key, set())
                self.assertEqual({"J", "N"}.intersection(paths[key]), expected)
                self.assertTrue(ux_flows.path_cell(paths, key, costs).startswith(f"**{count}**"))

    def test_split_maps_show_each_edge_once_and_keep_shared_destinations(self):
        self.product.update(choices=["B"], zones={"Start": ["A"], "Wynik": ["B", "C"]},
                            splitByZone=True)
        result = ux_flows.render(self.data)
        self.assertEqual(result.count("```mermaid"), 2)
        self.assertEqual(result.count('B{"B · Skan"}'), 2)
        self.assertEqual(result.count('A -. "1 · Uruchom" .-> B'), 1)
        self.assertEqual(result.count('B -->|"0 · Gotowe"| C'), 1)
        self.assertEqual(result.count('C["C · Wynik"]'), 1)
        self.assertIn("| manual | **1** · A→B→C |", result)


if __name__ == "__main__":
    unittest.main()
