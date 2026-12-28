import copy
import unittest
import tempfile
from pathlib import Path
from unittest.mock import patch

import ww


def record(name, rendered=False):
    squad = name == "squad"
    return dict(
        scenario=name, seed=47173, warmup=120, players=4 if squad else 1,
        hardware=dict(os="test", cpu="cpu", arch="arm64", gpu="gpu" if rendered else "",
                      godot="test", width=1920 if rendered else 0, height=1080 if rendered else 0,
                      display="window" if rendered else "headless", vsync=0),
        distance_m=150, kills=20, bosses=int(squad), memory_start=1000, memory_peak=2000,
        samples=dict(frame_us=[8000]*360, tick_us=[1100]*360, enemies=[87]*360,
                     shots=[16]*360, fields=[16]*360, encode_us=[200]*90 if squad else [],
                     packet_bytes=[2800]*90 if squad else [], draw_calls=[15]*360 if rendered else [],
                     primitives=[1000]*360 if rendered else []))


def report(rendered=False):
    profile = "1080p" if rendered else "cpu"
    return dict(schema=ww.SCHEMA, profile=profile, runs=3, commit="test", dirty=False,
                hardware=record("movement", rendered)["hardware"],
                scenarios={name: ww.summarize(record(name, rendered), name, profile)
                           for name in ww.SCENARIOS})


class BalanceTests(unittest.TestCase):
    targets = dict(early=dict(boss_seconds_min="45", boss_seconds_max="75", keep_up_min="1", downs_max="1"))

    def results(self, **changes):
        good = dict(what="build", phase="early", boss_seconds=60, boss_downs=0, kills=600, arriving=500, taken=90, downs=0)
        rows = [dict(good, build=name) for name in ("A", "B", "C")]
        rows[0].update(changes)
        rows += [dict(what="tome", build=b, tome=t, held=False, boss=boost, crowd=boost)
                 for b in "ABC" for t, boost in (("Plain", 1.2), ("Dud", 1.0), (dict(A="X", B="Y", C="Y").get(b), 1.3))]
        rows = [row for row in rows if row.get("tome") not in ("X", "Y")]
        rows += [dict(what="tome", build=b, tome=t, held=True, boss=1.3 if hit else 1.15, crowd=1.3 if hit else 1.15)
                 for t, builds in (("X", "A"), ("Y", "B"), ("Z", "C")) for b in "ABC" for hit in [b in builds]]
        rows += [dict(what="spell", id=n, name=n, kind="Sweep", single=v, crowd=v)
                 for n, v in (("weak", 10), ("one", 100), ("two", 100), ("three", 100), ("strong", 300), ("none", 0))]
        return dict(commit="test", dirty=False, rows=rows)

    def test_report_names_what_misses_and_what_changed(self):
        text, missed = ww.balance_report(self.results(), self.targets)
        self.assertEqual(missed, ["Dud adds less than 10% to every build",
                                  "Spells far stronger than most: strong 3.0×",
                                  "Spells far weaker than most: weak 0.1×"])
        self.assertIn("No damage of their own: none.", text)
        for change, words in ((dict(boss_seconds=5), "beats the boss in 5 s"), (dict(boss_seconds=90), "needs 90 s"),
                              (dict(kills=100), "kills only 20%"), (dict(downs=2), "falls 2.0 times")):
            with self.subTest(change=change):
                self.assertTrue(any(words in line for line in ww.balance_report(self.results(**change), self.targets)[1]))
        changed, _ = ww.balance_report(self.results(kills=700), self.targets, self.results())
        self.assertIn("700 (was 600)", changed)
        self.assertNotIn("was", ww.balance_report(self.results(), self.targets, self.results())[0])

    def test_squads_compare_with_playing_alone(self):
        data = self.results()
        squad = dict(data["rows"][0], what="squad", size=4, build="A + B", kills=1500, arriving=1250)
        data["rows"].append(squad)
        text, missed = ww.balance_report(data, self.targets)
        self.assertIn("| early | 4 | 60 s | 1500 | 1250 | 120% |", text)
        self.assertFalse(any("wizards" in line for line in missed))
        squad.update(boss_seconds=30, kills=1000)
        missed = ww.balance_report(data, self.targets)[1]
        self.assertIn("4 wizards, early: the boss lasts 0.5× as long as alone", missed)
        self.assertIn("4 wizards, early: kill only 80% as many enemies as arrive", missed)

    def test_one_tome_must_not_suit_every_build(self):
        data = self.results()
        for row in data["rows"]:
            if row.get("tome") == "Plain":
                row["boss"] = 9
        self.assertIn("Plain is the best tome for 3 of 3 builds", ww.balance_report(data, self.targets)[1])


class BenchmarkTests(unittest.TestCase):
    def test_engine_leaks_fail_even_with_zero_exit_status(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(ww.subprocess, "run") as run:
            run.return_value.returncode = 0
            for message in ("ObjectDB instances leaked", "2 ObjectDB instances were leaked",
                            "1 ObjectDB instance was leaked"):
                run.return_value.stdout = f"WARNING: {message} at exit"
                with self.subTest(message=message), self.assertRaises(ValueError):
                    ww.run("godot", Path(tmp), "leaks", [])

    def test_nearest_rank(self):
        self.assertEqual(ww.percentile(list(range(100, 0, -1)), 95), 95)

    def test_cpu_has_no_fps(self):
        cpu = report()
        self.assertNotIn("throughput_fps", cpu["scenarios"]["movement"])
        self.assertFalse(ww.evaluate(cpu)[1])

    def test_budget_and_jank(self):
        current = report(True)
        self.assertEqual(current["scenarios"]["squad"]["throughput_fps"], 125)
        current["scenarios"]["squad"]["frame_p99_ms"] = 37
        current["scenarios"]["squad"]["packet_p95_bytes"] = 5000
        self.assertEqual(len(ww.evaluate(current)[1]), 2)

    def test_rejects_incomplete_or_empty_workloads(self):
        for key in ("enemies", "fields", "shots", "packet_bytes", "draw_calls", "frame_us"):
            bad = record("squad", True)
            bad["samples"][key] = [0]*360 if key in ("enemies", "fields", "shots") else []
            with self.subTest(key=key), self.assertRaises(ValueError):
                ww.summarize(bad, "squad", "1080p")

    def test_massive_crowd_requires_full_load_and_its_own_baseline(self):
        with self.assertRaisesRegex(ValueError, "too light"):
            ww.summarize(record("horde"), "horde", "cpu", ww.MASSIVE)
        with self.assertRaisesRegex(ValueError, "crowd size"):
            ww.evaluate(dict(report(), population=ww.MASSIVE), report())

    def test_resolution_is_measured(self):
        with self.assertRaises(ValueError):
            ww.summarize(record("horde", True), "horde", "720p")

    def test_only_compare_like_hardware_and_runs(self):
        for key, value in (("hardware", {"cpu":"other"}), ("profile","720p"), ("runs",1), ("schema",0)):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError,"Incompatible"):
                ww.evaluate(report(), dict(report(), **{key:value}))

    def test_regression_requires_both_relative_and_absolute_change(self):
        base = report()
        base["scenarios"]["movement"]["tick_p95_ms"] = 0.03
        candidate = copy.deepcopy(base)
        candidate["scenarios"]["movement"]["tick_p95_ms"] = 0.12
        candidate["scenarios"]["squad"]["tick_p95_ms"] = 1.8
        failures = ww.evaluate(candidate, base)[1]
        self.assertEqual(len(failures), 1)
        self.assertIn("squad tick_p95_ms", failures[0])

    def test_missing_or_nonfinite_metrics_cannot_pass(self):
        for value in (None, float("nan"), -1):
            bad = report()
            row = bad["scenarios"]["squad"]
            if value is None:
                del row["encode_p95_ms"]
            else:
                row["encode_p95_ms"] = value
            with self.assertRaises(ValueError):
                ww.evaluate(bad)
