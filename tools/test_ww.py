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
