import json
from pathlib import Path
import tempfile
import unittest

import runs


def wizard(**changes):
    return dict(dict(who=0, dealt={"Cleave": 900, "burn": 100}, boss={}, wasted=0, hp=90, max_hp=100, low=80, under_half=0,
                     took={"grunt bite": 10}, healed={"heart": 10}, spare_healing=40, dodged=0, level=3, tickets=5, power=1,
                     near=4, pos=[0, 0, 0], speed=9, top_speed=26, slide=0), **changes)


def recording():
    lines = [dict(e="start", t=0, clock=0, version=1, revision="abc", date="2026-12-27T00:00:00Z", kind="solo", heat=0,
                  system=dict(os="Windows", gpu="GPU", window=[1920, 1080]),
                  wizards=[dict(slot=0, hero="Wyatt Wiener", prizes={"Bite Back": 5})])]
    lines += [dict(e="sample", t=5 * i, clock=6 * i, seconds=5, stage=1, wave=1, toughness=1, alive=20, spawned={"grunt": 10},
                   killed={"grunt": 10}, frame_ms=16, worst_ms=20, wizards=[wizard()]) for i in range(1, 25)]
    lines += [dict(e="boss", t=60, name="Bill", hp=1100, final=False), dict(e="hit", t=62, who=0, by="bill rush", lost=20, hp=80),
              dict(e="boss_down", t=69, name="Bill", hp=1100, seconds=9),
              dict(e="pick", t=70, who=0, offer=["spell: Cleave new", "tome: Leftovers 1"], took=1, why="level")]
    lines.sort(key=lambda line: line["t"])
    lines.append(dict(e="end", t=120, clock=144, result="victory", stage=1, kills=240, wizards=[
        dict(slot=0, level=3, spells=["Cleave 2"], tomes={"Leftovers": 1}, items={"Sharp Cheddar": 2}, max_hp=100, power=1, haste=1, tickets=5)]))
    return lines


class RunTests(unittest.TestCase):
    def test_report_explains_an_easy_run(self):
        text = runs.report(recording())
        for words in ("Victory at 2:00", "Bite Back 5", "Nobody fell", "health never went below 80%", "could heal 5.0× the damage taken",
                      "1 of 1 bosses died in under 45 s", "Cleave dealt 90%", "| Bill | 1:00 | 1,100 | 9 s | 20 | 80 | 0 |",
                      "took tome: Leftovers 1 over spell: Cleave new", "Sharp Cheddar ×2"):
            self.assertIn(words, text)

    def test_cut_short_and_newer_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "runs" / "2026_solo.jsonl"
            path.parent.mkdir()
            text = "\n".join(json.dumps(line) for line in recording()[:-1])
            path.write_text(text + '\n{"e":"sam')
            self.assertEqual(runs.find([Path(tmp)]), [path])
            report = runs.report(runs.load(path))
            self.assertIn("No ending", report)
            self.assertIn("Some lines are damaged", report)
            path.write_text(json.dumps(dict(recording()[0], version=99)))
            with self.assertRaisesRegex(ValueError, "format 99"):
                runs.load(path)
            path.write_text("[]")
            with self.assertRaises(ValueError):
                runs.load(path)


if __name__ == "__main__":
    unittest.main()
