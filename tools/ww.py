"""Wiener Wizard local and CI checks. Python 3.9+, no third-party dependencies."""

import argparse
import datetime
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "wiener-wizard-3d"
POLICY = json.loads((ROOT / "benchmarks/policy.json").read_text())
SCENARIOS = ("movement", "horde", "squad")
CHECKS = {
    "actors/verify": "errors 0",
    "tests/roster": "ROSTER PASS",
    "arena/check": "Pad peak",
    "tests/flow": "Flow errors 0",
    "combat/test_combat": "COMBAT_TEST PASS",
    "ui/check": "UI_CHECK 56 states",
    "tests/integration": "PASS new run resets powerups",
    "tests/steam": "STEAM_TEST PASS",
}
GENERATED = (590001, 4711)  # park seeds; the first once left the ring road one-way
MASSIVE = 384
SCHEMA = 1
GODOT = "4.8"


def engine():
    if os.getenv("GODOT"):
        return str(Path(shutil.which(os.environ["GODOT"]) or os.environ["GODOT"]).resolve())
    for name in ("Godot.app/Contents/MacOS/Godot", "godot",
                 f"Godot_v{GODOT}-stable_win64_console.exe", "godot.exe"):
        path = ROOT / ".tools" / f"godot-{GODOT}" / name
        if path.is_file():
            return str(path)
    return shutil.which("godot") or shutil.which("godot4") or "godot"


def git(*args):
    try:
        return subprocess.check_output(["git", *args], cwd=ROOT, text=True,
                                       stderr=subprocess.DEVNULL).strip()
    except (OSError, subprocess.CalledProcessError):
        return None


def run(binary, folder, name, flags):
    path = folder / (name + ".txt")
    result = subprocess.run([binary, "--log-file", str(folder / (name + ".log")), *flags],
                            cwd=PROJECT, text=True, encoding="utf-8", errors="replace",
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180)
    out = result.stdout
    path.write_text(out, encoding="utf-8")
    # Godot 4.8 reports the count and uses singular/plural leak messages.
    if (result.returncode or "ERROR:" in out or "Assertion failed" in out or
            any("ObjectDB instance" in line and "leaked" in line for line in out.splitlines())):
        raise ValueError(f"{name} failed ({result.returncode}). See {path}\n{out[:1000]}")
    return out


def checks(binary, folder, network):
    subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", "tools"],
                   cwd=ROOT, check=True)
    for script, success in CHECKS.items():
        out = run(binary, folder, script.replace("/", "-"),
                  ["--headless", "--fixed-fps", "60", "--script", script + ".gd"])
        if success not in out:
            raise ValueError(f"{script}: missing completion marker {success}")
        print("PASS", script, flush=True)
    # The flow test above rides the classic park. Real runs draw their own.
    for seed in GENERATED:
        out = run(binary, folder, f"tests-flow-{seed}",
                  ["--headless", "--fixed-fps", "60", "--script", "tests/flow.gd",
                   "--", f"--seed={seed}", "--quick"])
        if "Flow errors 0" not in out or "never made a park" in out:
            raise ValueError(f"Generated park {seed} does not flow")
        print("PASS generated park", seed, flush=True)
    if network:
        subprocess.run(["bash", "tests/session.sh"], cwd=PROJECT, check=True,
                       env=dict(os.environ, GODOT=binary), timeout=90)


def percentile(values, q):
    return sorted(values)[math.ceil(len(values) * q / 100) - 1]


def summarize(record, scenario, profile, population=88):
    samples = record["samples"]
    hw = record["hardware"]
    width, height, target = POLICY["profiles"][profile]
    squad = scenario == "squad"
    if record["scenario"] != scenario or record["players"] != (4 if squad else 1):
        raise ValueError("Unexpected scenario or player count")
    if record["seed"] != 47173 or record["warmup"] != 120 or record["distance_m"] < 50:
        raise ValueError("Wrong seed, warmup or insufficient movement")
    if [hw["width"], hw["height"]] != [width, height]:
        raise ValueError(f"Expected {width}x{height}, got {hw['width']}x{hw['height']}")
    if target and (hw["display"] == "headless" or not hw["gpu"] or hw["vsync"] != 0):
        raise ValueError("Rendered runs need a visible GPU viewport and VSync disabled")
    for key in ("tick_us", "frame_us", "enemies", "shots", "fields", "encode_us",
                "packet_bytes", "draw_calls", "primitives"):
        count = 360
        if key in ("encode_us", "packet_bytes"):
            count = 90 if squad else 0
        if key in ("draw_calls", "primitives"):
            count = 360 if target else 0
        if len(samples[key]) != count or not all(math.isfinite(v) and v >= 0 for v in samples[key]):
            raise ValueError(f"Invalid {key} samples, expected {count}")
    if target and not min(samples["draw_calls"]):
        raise ValueError("No rendered draw calls")
    if scenario != "movement" and (statistics.mean(samples["enemies"]) < population - 8 or
                                    not max(samples["shots"]) or not record["kills"]):
        raise ValueError("Combat workload missing or too light")
    if squad and (record["bosses"] != 1 or max(samples["fields"]) < 10 or
                  not min(samples["packet_bytes"])):
        raise ValueError("Missing boss, spell fields or replication payload")
    result = {}
    for metric, key in (("tick", "tick_us"), ("frame" if target else "loop", "frame_us"),
                        ("encode", "encode_us")):
        if samples[key]:
            for q in (50, 95, 99):
                result[f"{metric}_p{q}_ms"] = percentile(samples[key], q) / 1000
    if target:
        result["throughput_fps"] = 1e6 / statistics.mean(samples["frame_us"])
        result["over_budget_pct"] = round(100 * sum(
            v > 1e6 / target for v in samples["frame_us"]) / len(samples["frame_us"]), 2)
        for name in ("draw_calls", "primitives"):
            result[name + "_p95"] = percentile(samples[name], 95)
    if squad:
        result["packet_p95_bytes"] = percentile(samples["packet_bytes"], 95)
    result["static_peak_mib"] = round(record["memory_peak"] / 2**20, 2)
    result["static_growth_mib"] = round((record["memory_peak"] - record["memory_start"]) / 2**20, 2)
    result["mean_enemies"] = round(statistics.mean(samples["enemies"]), 1)
    result["peak_shots"] = max(samples["shots"])
    result["peak_fields"] = max(samples["fields"])
    result["kills"] = record["kills"]
    return result


def benchmark(binary, folder, profile, runs, population):
    width, height, fps = POLICY["profiles"][profile]
    args = ["--fixed-fps", "60", "--audio-driver", "Dummy"]
    size = f"{width}x{height}"
    args += ["--resolution", size, "--disable-vsync"] if fps else ["--headless"]
    data = {"schema": SCHEMA, "population": population, "profile": profile, "runs": runs,
            "commit": git("rev-parse", "HEAD"), "dirty": bool(git("status", "--porcelain")),
            "utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
            "scenarios": {}}
    measurements = {name: [] for name in SCENARIOS}
    for index in range(runs):
        for scenario in SCENARIOS:
            name = f"{scenario}-{index+1}"
            out = run(binary, folder, name, args + ["--script", "tests/benchmark.gd",
                                                    "--", scenario, size, str(population)])
            rows = [line[9:] for line in out.splitlines() if line.startswith("WW_BENCH ")]
            if len(rows) != 1:
                raise ValueError(f"{name}: missing or duplicate benchmark result")
            record = json.loads(rows[0])
            if data.setdefault("hardware", record["hardware"]) != record["hardware"]:
                raise ValueError("Hardware or settings changed mid-run")
            metrics = summarize(record, scenario, profile, population)
            measurements[scenario].append(metrics)
            key = "frame_p95_ms" if fps else "loop_p95_ms"
            print(f"{name}: tick p95 {metrics['tick_p95_ms']} ms, {key} {metrics[key]}", flush=True)
    for name, series in measurements.items():
        data["scenarios"][name] = {key: statistics.median(row[key] for row in series)
                                   for key in series[0]}
    (folder / "trials.json").write_text(json.dumps(measurements, indent=2) + "\n")
    (folder / "report.json").write_text(json.dumps(data, indent=2) + "\n")
    return data


def evaluate(current, baseline=None):
    if current["schema"] != SCHEMA or set(current["scenarios"]) != set(SCENARIOS):
        raise ValueError("Unknown benchmark format or incomplete scenario set")
    if baseline is not None:
        if set(baseline["scenarios"]) != set(SCENARIOS):
            raise ValueError("Incomplete baseline scenario set")
        if current.get("population", 88) != baseline.get("population", 88):
            raise ValueError("Incompatible baseline (crowd size)")
        for key in ("schema", "profile", "hardware", "runs"):
            if current[key] != baseline[key]:
                raise ValueError(f"Incompatible baseline ({key}). Re-run both on the same setup.")
    limits = POLICY["limits"].copy()
    fps = POLICY["profiles"][current["profile"]][2]
    if fps:
        limits.update(frame_p95_ms=1000/fps, frame_p99_ms=2000/fps)
    failures = []
    hw = current["hardware"]
    lines = [f"## Wiener Wizard · {current['profile']} · {current['runs']} trial(s) · {current.get('population', 88)} enemies",
             "", f"{hw['os']} {hw['arch']} · {hw['cpu']} · {hw['gpu'] or 'headless'} · {hw['godot']}",
             "", f"Revision `{current['commit']}`" + (" with local changes" if current["dirty"] else ""),
             "", "Scenario | Metric | Current | Baseline | Change | Result",
             "---|---|---:|---:|---:|---"]
    for name, row in current["scenarios"].items():
        prior = baseline["scenarios"][name] if baseline else {}
        required = ["tick_p95_ms", "static_peak_mib", "static_growth_mib"]
        required += ["frame_p95_ms", "frame_p99_ms", "draw_calls_p95", "primitives_p95"] if fps else ["loop_p95_ms"]
        if name == "squad":
            required += ["encode_p95_ms", "packet_p95_bytes"]
        for metric in required:
            if metric not in row:
                raise ValueError(f"Missing {name} {metric}")
        if baseline and set(row) != set(prior):
            raise ValueError(f"Different metrics for {name}")
        for metric, value in row.items():
            if not math.isfinite(value) or value < 0:
                raise ValueError(f"Invalid {name} {metric}")
            reasons = []
            if value > limits.get(metric, math.inf):
                reasons.append(f"budget {limits[metric]:.3f}")
            old = prior.get(metric)
            if baseline and (old is None or not math.isfinite(old) or old < 0):
                raise ValueError(f"Invalid baseline {name} {metric}")
            if old is not None and metric in POLICY["regression"]:
                fraction, floor = POLICY["regression"][metric]
                if value - old > max(floor, old * fraction):
                    reasons.append("regression")
            delta = f"{(value/old-1):+.1%}" if old else "—"
            result = ", ".join(reasons) or "ok"
            if reasons:
                failures.append(f"{name} {metric} = {value} ({result})")
            lines.append(f"{name} | {metric} | {value} | {old if old is not None else '—'} | {delta} | {result}")
    return "\n".join(lines) + "\n", failures


def matrix(reports):
    print("Revision | OS | CPU | GPU | Profile | Enemies | Scenario | Tick p95 ms | Frame p95 ms | Frame p99 ms | Budget")
    print("---|---|---|---|---|---:|---|---:|---:|---:|---")
    for path in reports:
        data = json.loads(path.read_text())
        _, failures = evaluate(data)
        hw = data["hardware"]
        revision = (data["commit"] or "unknown")[:8] + ("*" if data["dirty"] else "")
        for name in SCENARIOS:
            row = data["scenarios"][name]
            status = "FAIL" if any(f.startswith(name + " ") for f in failures) else "pass"
            print(" | ".join(map(str, [revision, hw["os"], hw["cpu"], hw["gpu"] or "—",
                                      data["profile"], data.get("population", 88) if name != "movement" else 0,
                                      name, row["tick_p95_ms"],
                                      row.get("frame_p95_ms", "—"), row.get("frame_p99_ms", "—"), status])))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    check = commands.add_parser("check", help="run logic and performance harness tests")
    check.add_argument("--network", action="store_true", help="also run ENet loopback using Bash")
    bench = commands.add_parser("bench", help="measure gameplay and enforce budgets")
    bench.add_argument("--profile", choices=POLICY["profiles"], default="cpu")
    bench.add_argument("--runs", default=3, type=int, choices=range(1, 11))
    bench.add_argument("--massive", action="store_true", help=f"stress combat at {MASSIVE} enemies")
    bench.add_argument("--baseline", type=Path, help="prior report.json from this machine")
    compare = commands.add_parser("compare", help="check two existing reports")
    compare.add_argument("baseline", type=Path)
    compare.add_argument("candidate", type=Path)
    table = commands.add_parser("matrix", help="tabulate reports from different devices and profiles")
    table.add_argument("reports", type=Path, nargs="+")
    for cmd in (check, bench):
        cmd.add_argument("--out", type=Path, help="new directory for logs and results")
    args = parser.parse_args()
    if args.action == "matrix":
        matrix(args.reports)
        return 0
    if args.action == "compare":
        current = json.loads(args.candidate.read_text())
    else:
        binary = engine()
        version = subprocess.check_output([binary, "--version"], text=True, timeout=20).strip()
        if not version.startswith(GODOT + ".stable"):
            raise ValueError(f"Use Godot {GODOT} stable. Found {version}")
        timestamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        folder = (args.out or ROOT / "artifacts" / (getattr(args, "profile", "check") + "-" + timestamp)).resolve()
        folder.mkdir(parents=True, exist_ok=False)
        print("Results:", folder, flush=True)
        run(binary, folder, "import", ["--headless", "--import"])
        if args.action == "check":
            checks(binary, folder, args.network)
            return 0
        current = benchmark(binary, folder, args.profile, args.runs, MASSIVE if args.massive else 88)
    baseline = json.loads(args.baseline.read_text()) if args.baseline else None
    markdown, failures = evaluate(current, baseline)
    if args.action == "bench":
        (folder / "summary.md").write_text(markdown, encoding="utf-8")
    else:
        print(markdown)
    for failure in failures:
        print("FAIL", failure)
    if not failures:
        print("PASS budgets" + (" and baseline comparison" if baseline else ""))
    return int(bool(failures))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        sys.exit(f"Check failed: {exc}")
