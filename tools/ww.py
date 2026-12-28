"""Wiener Wizard local and CI checks. Python 3.9+, no third-party dependencies."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import datetime
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys

import runs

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
    "ui/check": "UI_CHECK 64 states",
    "tests/integration": "PASS new run resets powerups",
    "tests/tomes": "TOME_TEST PASS",
    "tests/balance": "BALANCE_TEST PASS",
    "tests/steam": "STEAM_TEST PASS",
    "tests/recording": "RECORDING_TEST PASS",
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


def run(binary, folder, name, flags, env=None, timeout=180):
    path = folder / (name + ".txt")
    result = subprocess.run([binary, "--log-file", str(folder / (name + ".log")), *flags],
                            cwd=PROJECT, text=True, encoding="utf-8", errors="replace",
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout,
                            env=dict(os.environ, **(env or {})))
    out = result.stdout
    path.write_text(out, encoding="utf-8")
    # Godot 4.8 reports the count and uses singular/plural leak messages.
    if (result.returncode or "ERROR:" in out or "Assertion failed" in out or
            any("ObjectDB instance" in line and "leaked" in line for line in out.splitlines())):
        raise ValueError(f"{name} failed ({result.returncode}). See {path}\n{out[:1000]}")
    return out


def check(binary, folder, script):
    # Tests of how the game works use fixed numbers, so tuning never breaks
    # them. Only tests/balance reads the live tables.
    env = {} if script == "tests/balance" else {"WW_BALANCE": "res://tests/sample_balance/"}
    out = run(binary, folder, script.replace("/", "-"),
              ["--headless", "--fixed-fps", "60", "--script", script + ".gd"], env)
    if CHECKS[script] not in out:
        raise ValueError(f"{script}: missing completion marker {CHECKS[script]}")


def checks(binary, folder, network):
    subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", "tools"],
                   cwd=ROOT, check=True)
    for script in CHECKS:
        check(binary, folder, script)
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
                       env=dict(os.environ, GODOT=binary, WW_BALANCE="res://tests/sample_balance/"), timeout=90)


TOME_SHARDS = 4


SQUADS = (4, 2)


def by_size(rows):
    """Average results for each squad size and stage. Boss times average as speeds,
    because the fast builds of a squad do most of the work."""
    groups = {}
    for row in rows:
        if row["what"] in ("build", "squad"):
            groups.setdefault((row.get("size", 1), row["phase"]), []).append(row)
    return {key: dict({name: statistics.mean(row[name] for row in group)
                       for name in ("kills", "arriving", "taken", "boss_downs", "downs")},
                      boss_seconds=1 / statistics.mean(1 / row["boss_seconds"] for row in group))
            for key, group in groups.items()}


def balance_jobs(builds, quick):
    jobs = [["build", name] for name in builds]
    jobs += [["spells", str(i), "2"] for i in range(2)]
    # Big squads take longest, so they go first.
    jobs = [["squad", str(size), str(first), phase] for size in SQUADS for first in range(0, len(builds), 2)
            for phase in ("late", "middle", "early")] + jobs
    if not quick:
        jobs = [["tomes", name, str(i), str(TOME_SHARDS)] for name in builds for i in range(TOME_SHARDS)] + jobs
    return jobs


def measure_balance(binary, folder, quick):
    with open(PROJECT / "balance" / "report_builds.csv", encoding="utf-8-sig", newline="") as source:
        builds = list(dict.fromkeys(row["build"] for row in csv.DictReader(source) if row["build"]))

    def go(job):
        out = run(binary, folder, "-".join(job).replace(" ", "-").lower(),
                  ["--headless", "--script", "tests/balance_report.gd", "--", *job], timeout=900)
        return [json.loads(line[11:]) for line in out.splitlines() if line.startswith("WW_BALANCE ")]

    # Each job is one busy core. Leave some for the rest of the machine.
    with ThreadPoolExecutor(max(1, (os.cpu_count() or 2) * 2 // 3)) as pool:
        rows = [row for part in pool.map(go, balance_jobs(builds, quick)) for row in part]
    return {"commit": git("rev-parse", "HEAD"), "dirty": bool(git("status", "--porcelain")), "rows": rows}


def worth(row):
    return math.sqrt(row["boss"] * row["crowd"])


def balance_report(data, targets, before=None):
    """The report as Markdown, and what misses the targets."""
    def pick(source, what):
        return [row for row in source["rows"] if row["what"] == what]

    def key(row):
        return tuple(row.get(name) for name in ("build", "phase", "tome", "id"))

    old = {(row["what"], key(row)): row for row in before["rows"]} if before else {}

    def was(row, name, form):
        prior = old.get((row["what"], key(row)))
        return f" (was {form.format(prior[name])})" if prior and form.format(prior[name]) != form.format(row[name]) else ""

    missed = []
    lines = ["# Balance report", "", f"Revision `{data['commit']}`" + (" with local changes" if data["dirty"] else ""), "",
             "MISSED", "## Builds", "",
             "| Build | Stage | Boss time | Kills a minute | Enemies arriving | Damage taken a minute | Falls a minute, boss / crowd |",
             "|---|---|---:|---:|---:|---:|---:|"]
    builds = pick(data, "build")
    for row in builds:
        goal = targets[row["phase"]]
        name = f"{row['build']}, {row['phase']}"
        low, high = float(goal["boss_seconds_min"]), float(goal["boss_seconds_max"])
        if row["boss_seconds"] < low:
            missed.append(f"{name}: beats the boss in {row['boss_seconds']:.0f} s, under {low:g} s")
        if row["boss_seconds"] > high:
            missed.append(f"{name}: needs {row['boss_seconds']:.0f} s to beat the boss, over {high:g} s")
        kept = row["kills"] / row["arriving"]
        if kept < float(goal["keep_up_min"]):
            missed.append(f"{name}: kills only {kept:.0%} as many enemies as arrive")
        falls = max(row["boss_downs"], row["downs"])
        if falls > float(goal["downs_max"]):
            missed.append(f"{name}: falls {falls:.1f} times a minute")
        lines.append(f"| {row['build']} | {row['phase']} | {row['boss_seconds']:.0f} s{was(row, 'boss_seconds', '{:.0f}')} | "
                     f"{row['kills']:.0f}{was(row, 'kills', '{:.0f}')} | {row['arriving']:.0f} | "
                     f"{row['taken']:.0f}{was(row, 'taken', '{:.0f}')} | {row['boss_downs']:.1f} / {row['downs']:.1f} |")
    for phase in targets:
        group = [row for row in builds if row["phase"] == phase]
        for metric, text in (("boss_seconds", "boss times"), ("kills", "kill rates")):
            if len(group) > 1:
                small, big = min(group, key=lambda r: r[metric]), max(group, key=lambda r: r[metric])
                if big[metric] > 3 * max(small[metric], 0.001):
                    missed.append(f"{phase}: {text} differ {big[metric] / max(small[metric], 0.001):.1f}×, "
                                  f"from {small['build']} to {big['build']}")
    if pick(data, "squad"):
        sizes, before_sizes = by_size(data["rows"]), by_size(before["rows"]) if before else {}
        lines += ["", "## Squads", "", "Average over squads with different builds. Damage and falls are for each wizard. "
                  "The game should feel about as hard as it does alone.", "",
                  "| Stage | Wizards | Boss time | Kills a minute | Enemies arriving | Keeps up | Damage taken a minute | Falls a minute, boss / crowd |",
                  "|---|---:|---:|---:|---:|---:|---:|---:|"]
        for phase in targets:
            for size in sorted(size for size, p in sizes if p == phase):
                row, prior = sizes[size, phase], before_sizes.get((size, phase))
                def seen(form):
                    return form(row) + (f" (was {form(prior)})" if prior and form(prior) != form(row) else "")
                lines.append(f"| {phase} | {size} | " + " | ".join(seen(form) for form in (
                    lambda r: f"{r['boss_seconds']:.0f} s", lambda r: f"{r['kills']:.0f}", lambda r: f"{r['arriving']:.0f}",
                    lambda r: f"{r['kills'] / r['arriving']:.0%}", lambda r: f"{r['taken']:.0f}",
                    lambda r: f"{r['boss_downs']:.1f} / {r['downs']:.1f}")) + " |")
                alone = sizes.get((1, phase))
                if size == 1 or not alone:
                    continue
                pace = row["boss_seconds"] / alone["boss_seconds"]
                if not 2 / 3 <= pace <= 1.5:
                    missed.append(f"{size} wizards, {phase}: the boss lasts {pace:.1f}× as long as alone")
                if row["kills"] < row["arriving"]:
                    missed.append(f"{size} wizards, {phase}: kill only {row['kills'] / row['arriving']:.0%} as many enemies as arrive")
    tomes = pick(data, "tome")
    if tomes:
        names = list(dict.fromkeys(row["build"] for row in tomes))
        lines += ["", "## Tomes", "", "Boss speed / crowd kills with the tome at rank 3, against the same build without it, "
                  "ten minutes in. Bold tomes are part of the build. Differences under about 15% can be chance.", "",
                  "| Tome | " + " | ".join(names) + " |", "|---|" + "---:|" * len(names)]
        table = {(row["tome"], row["build"]): row for row in tomes}
        titles = sorted({row["tome"] for row in tomes},
                        key=lambda t: -sum(worth(table[t, b]) for b in names))
        for title in titles:
            cells = []
            for build in names:
                row = table[title, build]
                text = f"{row['boss']:.2f} / {row['crowd']:.2f}"
                prior = old.get(("tome", key(row)))
                if prior and abs(worth(prior) - worth(row)) >= 0.1:
                    text += f" (was {prior['boss']:.2f} / {prior['crowd']:.2f})"
                cells.append(f"**{text}**" if row["held"] else text)
            lines.append(f"| {title} | " + " | ".join(cells) + " |")
        best = [max(titles, key=lambda t: worth(table[t, build])) for build in names]
        for title in titles:
            if best.count(title) >= max(2, len(names) / 2):
                missed.append(f"{title} is the best tome for {best.count(title)} of {len(names)} builds")
            if max(worth(table[title, build]) for build in names) < 1.1:
                missed.append(f"{title} adds less than 10% to every build")
    spells = pick(data, "spell")
    armed = [row for row in spells if row["single"] > 0 and row["crowd"] > 0]
    if armed:
        middle = {name: statistics.median(row[name] for row in armed) for name in ("single", "crowd")}
        for row in armed:
            row["strength"] = math.sqrt(row["single"] / middle["single"] * row["crowd"] / middle["crowd"])
        armed.sort(key=lambda row: -row["strength"])
        lines += ["", "## Spells", "", "Damage a second at tier 3 with no tomes. Strength combines both, and 1.00 is the middle spell. "
                  "Spells that mostly control, soak or heal should sit lower. The crowd stands spread out, so "
                  "spells that hit in a line score low.", "",
                  "| Spell | Kind | One enemy | Crowd of 40 | Strength |", "|---|---|---:|---:|---:|"]
        lines += [f"| {row['name']} | {row['kind']} | {row['single']:.0f}{was(row, 'single', '{:.0f}')} | "
                  f"{row['crowd']:.0f}{was(row, 'crowd', '{:.0f}')} | {row['strength']:.2f} |" for row in armed]
        quiet = [row["name"] for row in spells if row not in armed]
        if quiet:
            lines += ["", "No damage of their own: " + ", ".join(quiet) + "."]
        for test, text in ((lambda s: s > 2, "far stronger than most: "), (lambda s: s < 0.5, "far weaker than most: ")):
            found = [f"{row['name']} {row['strength']:.1f}×" for row in armed if test(row["strength"])]
            if found:
                missed.append("Spells " + text + ", ".join(found))
    at = lines.index("MISSED")
    lines[at:at + 1] = ["## Outside the targets", ""] + ([f"- {text}" for text in missed] or ["Nothing."]) + [""]
    return "\n".join(lines) + "\n", missed


def balance(binary, folder, quick, baseline):
    before = json.loads(baseline.read_text()) if baseline else None
    data = measure_balance(binary, folder, quick)
    with open(PROJECT / "balance" / "report_phases.csv", encoding="utf-8-sig", newline="") as source:
        targets = {row["phase"]: row for row in csv.DictReader(source) if row["phase"]}
    markdown, missed = balance_report(data, targets, before)
    (folder / "results.json").write_text(json.dumps(data, indent=1) + "\n")
    (folder / "report.md").write_text(markdown, encoding="utf-8")
    print(markdown)
    print("Report:", folder / "report.md")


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
    tune = commands.add_parser("balance", help="play the builds and report how they compare")
    tune.add_argument("--quick", action="store_true", help="skip the tome table, which takes most of the time")
    tune.add_argument("--baseline", type=Path, help="results.json of an earlier run, to show what changed")
    compare = commands.add_parser("compare", help="check two existing reports")
    compare.add_argument("baseline", type=Path)
    compare.add_argument("candidate", type=Path)
    table = commands.add_parser("matrix", help="tabulate reports from different devices and profiles")
    table.add_argument("reports", type=Path, nargs="+")
    played = commands.add_parser("runs", help="report on a recorded run, by default the latest one in Dropbox")
    played.add_argument("paths", type=Path, nargs="*", help="recordings or folders of them")
    played.add_argument("--all", action="store_true", help="list every recording instead")
    for cmd in (check, bench, tune):
        cmd.add_argument("--out", type=Path, help="new directory for logs and results")
    args = parser.parse_args()
    if args.action == "runs":
        runs.show(args.paths, args.all)
        return 0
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
        folder = (args.out or ROOT / "artifacts" / (getattr(args, "profile", args.action) + "-" + timestamp)).resolve()
        folder.mkdir(parents=True, exist_ok=False)
        print("Results:", folder, flush=True)
        run(binary, folder, "import", ["--headless", "--import"])
        if args.action == "check":
            checks(binary, folder, args.network)
            return 0
        if args.action == "balance":
            balance(binary, folder, args.quick, args.baseline)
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
