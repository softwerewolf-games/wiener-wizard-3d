"""Read recordings of real runs. wiener-wizard-3d/RUN_LOG.md describes the format."""

from collections import Counter
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = 1
PLACES = (Path.home() / "Dropbox/ww-builds", ROOT / "artifacts/runs")


def find(places=PLACES):
    """Every recording, oldest first. The names start with the date."""
    found = [p for place in places if place.is_dir() for p in place.rglob("*.jsonl") if p.parent.name == "runs"]
    return sorted(found, key=lambda p: p.name)


def load(path):
    lines = []
    for number, text in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        try:
            lines.append(json.loads(text))
        except ValueError:
            # A crash or a sync in progress can cut a line short.
            lines.append({"e": "damaged", "t": lines[-1]["t"] if lines else 0, "line": number})
    if not lines or not isinstance(lines[0], dict) or lines[0].get("e") != "start":
        raise ValueError(f"{path} is not a run recording")
    if lines[0]["version"] > VERSION:
        raise ValueError(f"{path} uses format {lines[0]['version']}. This tool reads up to {VERSION}")
    return lines


def clock(seconds):
    return f"{int(seconds) // 60}:{int(seconds) % 60:02d}"


def total(rows, name):
    out = Counter()
    for row in rows:
        out.update(row.get(name, {}))
    return out


def share(book, limit=8):
    everything = sum(book.values())
    return [(name, n, n / everything) for name, n in book.most_common(limit)] if everything else []


def boss_target():
    with open(ROOT / "wiener-wizard-3d/balance/report_phases.csv", encoding="utf-8-sig", newline="") as source:
        rows = [row for row in csv.DictReader(source) if row["phase"]]
    return min(float(row["boss_seconds_min"]) for row in rows)


def bosses(lines):
    """Each fight, with how long it took and what it cost the squad."""
    fights = []
    waiting = []
    for line in lines:
        if line["e"] == "boss":
            waiting.append(dict(name=line["name"], start=line["t"], hp=line["hp"], end=None))
            fights.append(waiting[-1])
        elif line["e"] == "boss_down":
            fight = next((f for f in waiting if f["name"] == line["name"] and f["hp"] == line["hp"]), None)
            if fight:
                waiting.remove(fight)
                fight["end"] = line["t"]
    for fight in fights:
        end = fight["end"] or lines[-1]["t"]
        fight["seconds"] = end - fight["start"]
        during = [line for line in lines if fight["start"] <= line["t"] <= end]
        fight["lost"] = sum(line["lost"] for line in during if line["e"] == "hit")
        fight["low"] = min((line["hp"] for line in during if line["e"] == "hit"), default=None)
        fight["downs"] = sum(line["e"] == "down" for line in during)
    return fights


def summary(lines):
    start = lines[0]
    samples = [line for line in lines if line["e"] == "sample"]
    end = next((line for line in lines if line["e"] == "end"), None)
    # Without an ending the game was closed or crashed, or is still going.
    return dict(date=start["date"], revision=start["revision"], wizards=len(start["wizards"]), heat=start["heat"],
                result=end["result"] if end else "no ending", length=lines[-1]["t"], real=lines[-1]["clock"] if "clock" in lines[-1] else 0,
                stage=samples[-1]["stage"] if samples else 1, samples=samples,
                low=min((w["low"] / w["max_hp"] for s in samples for w in s["wizards"] if "low" in w), default=1),
                downs=sum(line["e"] == "down" for line in lines))


def stages(samples):
    out = []
    for stage in sorted({s["stage"] for s in samples}):
        group = [s for s in samples if s["stage"] == stage]
        wizards = [w for s in group for w in s["wizards"] if "low" in w]
        seconds = sum(s["seconds"] for s in group)
        minutes = max(seconds, 1) / 60
        people = max(1, len({w["who"] for w in wizards}))
        spawned, killed = total(group, "spawned"), total(group, "killed")
        out.append(dict(stage=stage, seconds=seconds, spawned=sum(spawned.values()), killed=sum(killed.values()),
                        alive=max(s["alive"] for s in group),
                        dealt=sum(sum(w["dealt"].values()) for s in group for w in s["wizards"]) / max(seconds, 1),
                        took=sum(total(wizards, "took").values()) / minutes / people,
                        healed=sum(total(wizards, "healed").values()) / minutes / people,
                        spare=sum(w["spare_healing"] for w in wizards) / minutes / people,
                        low=min((w["low"] / w["max_hp"] for w in wizards), default=1),
                        under=sum(w["under_half"] for w in wizards) / max(seconds, 1) / people))
    return out


def findings(lines, info, rows, fights):
    out = []
    target = boss_target()
    if info["result"] in ("victory", "quit", "closed") and info["downs"] == 0:
        out.append("Nobody fell")
    for row in rows:
        if row["seconds"] < 60:
            continue
        name = f"Stage {row['stage']}"
        if row["low"] > 0.5:
            out.append(f"{name}: health never went below {row['low']:.0%}")
        if row["healed"] + row["spare"] > 2 * max(row["took"], 1):
            out.append(f"{name}: could heal {(row['healed'] + row['spare']) / max(row['took'], 1):.1f}× the damage taken")
        if row["killed"] > 0.95 * row["spawned"] and row["alive"] < 60:
            out.append(f"{name}: the crowd never grew past {row['alive']}")
    quick = [f for f in fights if f["end"] and f["seconds"] < target]
    if quick:
        out.append(f"{len(quick)} of {len(fights)} bosses died in under {target:g} s")
    wizards = [w for s in info["samples"] for w in s["wizards"]]
    for name, _, part in share(total(wizards, "dealt"), 1):
        if part > 0.5:
            out.append(f"{name} dealt {part:.0%} of all damage")
    for name, _, part in share(total(wizards, "healed"), 1):
        if part > 0.5:
            out.append(f"{name} gave {part:.0%} of all healing")
    if any(line["e"] == "debug" for line in lines):
        out.append("Debug tools changed this build, so do not balance against it")
    errors = sum(line["count"] for line in lines if line["e"] == "error")
    if errors:
        out.append(f"{errors} script errors")
    if any(line["e"] == "damaged" for line in lines):
        out.append("Some lines are damaged")
    return out


def table(heads, rows):
    return ["| " + " | ".join(heads) + " |", "|" + "---|" * len(heads)] + ["| " + " | ".join(map(str, row)) + " |" for row in rows]


def report(lines):
    info = summary(lines)
    samples, start = info["samples"], lines[0]
    rows, fights = stages(samples), bosses(lines)
    wizards = [w for s in samples for w in s["wizards"]]
    out = [f"# Run of {info['date']}", "",
           f"{info['result'].capitalize()} at {clock(info['length'])} in stage {info['stage']}, {clock(info['real'])} of real time. "
           f"{info['wizards']} wizard{'s' if info['wizards'] != 1 else ''}, heat {info['heat']}, revision `{info['revision']}`.", ""]
    for w in start["wizards"]:
        prizes = ", ".join(f"{name} {rank}" for name, rank in w["prizes"].items()) or "none"
        out.append(f"- Wizard {w['slot'] + 1}: {w['hero']}. Permanent prizes: {prizes}")
    out += ["", "## What stands out", ""] + ([f"- {text}" for text in findings(lines, info, rows, fights)] or ["Nothing."])
    out += ["", "## Stages", "", "Damage and healing are for each wizard, a minute. Spare healing came at full health.", ""]
    out += table(["Stage", "Time", "Enemies", "Killed", "Most alive", "Squad damage a second", "Damage taken", "Healed", "Spare", "Lowest health", "Under half health"],
                 [[r["stage"], clock(r["seconds"]), r["spawned"], f"{r['killed'] / max(1, r['spawned']):.0%}", r["alive"], f"{r['dealt']:,.0f}",
                   f"{r['took']:.0f}", f"{r['healed']:.0f}", f"{r['spare']:.0f}", f"{r['low']:.0%}", f"{r['under']:.0%} of the time"] for r in rows])
    if fights:
        out += ["", "## Bosses", ""] + table(["Boss", "Came at", "Health", "Lasted", "Damage taken", "Lowest health", "Falls"],
            [[f["name"], clock(f["start"]), f"{f['hp']:,}", f"{f['seconds']:.0f} s" + ("" if f["end"] else ", not beaten"), f"{f['lost']:.0f}",
              "—" if f["low"] is None else f"{f['low']:.0f}", f["downs"]] for f in fights])
    out += ["", "## Every two minutes", ""] + table(["Time", "Level", "Tickets", "Health", "Lowest", "Alive", "Near", "Damage a second", "Speed", "Enemy toughness"],
        [[clock(s["t"]), " / ".join(str(w["level"]) for w in here), " / ".join(str(w["tickets"]) for w in here),
          " / ".join(f"{w['hp']:.0f} of {w['max_hp']:.0f}" for w in here), " / ".join(f"{w['low']:.0f}" for w in here), s["alive"],
          " / ".join(str(w["near"]) for w in here), f"{sum(sum(w['dealt'].values()) for w in s['wizards']) / s['seconds']:,.0f}",
          " / ".join(f"{w['speed']:.0f}" for w in here), f"{s['toughness']:.1f}×"]
         for i, s in enumerate(samples) if i % 24 == 0 or s is samples[-1] for here in [[w for w in s["wizards"] if "low" in w]]])
    for title, name in (("Damage by source", "dealt"), ("Damage to bosses", "boss"), ("What hurt", "took"), ("What healed", "healed")):
        parts = share(total(wizards, name))
        if parts:
            out += ["", f"## {title}", ""] + [f"- {label}: {part:.0%} ({n:,.0f})" for label, n, part in parts]
    out += ["", "## Falls", ""] + ([f"- {clock(l['t'])}: wizard {l['who'] + 1}, by {l['by']}, {l['alive']} enemies alive" for l in lines if l["e"] == "down"] or ["None."])
    out += ["", "## Choices", ""]
    for line in lines:
        who = f"wizard {line['who'] + 1} " if info["wizards"] > 1 and "who" in line else ""
        at = f"- {clock(line['t'])}: {who}"
        if line["e"] == "pick":
            offer, took = line["offer"], line["took"]
            rest = ", ".join(card for i, card in enumerate(offer) if i != took)
            out.append(f"{at}took {offer[took]}" + (" (time ran out)" if line.get("timeout") else "") + (f" over {rest}" if rest else ""))
        elif line["e"] == "item":
            out.append(f"{at}got {', '.join(line['got'])} from {line['from'].replace('_', ' ')}")
        elif line["e"] == "station" and "chest" not in line["name"]:
            out.append(f"{at}used {line['name'].replace('_', ' ')}" + (f" for {line['cost']} tickets" if line["cost"] else ""))
        elif line["e"] == "reroll":
            out.append(f"{at}rerolled for {line['cost']} tickets")
        elif line["e"] == "stage":
            out.append(f"{at}entered stage {line['stage']}")
    if out[-1] == "":
        out.append("None.")
    end = next((line for line in lines if line["e"] == "end"), None)
    if end:
        out += ["", "## Final builds", ""]
        for w in end["wizards"]:
            out.append(f"- Wizard {w['slot'] + 1}, level {w['level']}: {', '.join(w['spells'])}. Tomes: "
                       + (", ".join(f"{k} {v}" for k, v in w["tomes"].items()) or "none") + ". Items: "
                       + (", ".join(f"{k} ×{v}" if v > 1 else k for k, v in w["items"].items()) or "none")
                       + f". {w['max_hp']:.0f} health, {w['power']:.2f}× power, {w['haste']:.2f}× cast speed, {w['tickets']} tickets left")
    if samples:
        frames = [s["frame_ms"] for s in samples]
        out += ["", "## Performance", "", f"Average frame {sum(frames) / len(frames):.1f} ms, slowest sample {max(frames):.1f} ms, worst single frame "
                f"{max(s['worst_ms'] for s in samples):.0f} ms. {start['system']['os']}, {start['system']['gpu'] or 'no display'}, {'×'.join(map(str, start['system']['window']))}."]
    errors = [f"- {line['text']}" + (f" ({line['count']} times)" if line["count"] > 1 else "") for line in lines if line["e"] == "error"]
    if errors:
        out += ["", "## Errors", ""] + errors
    return "\n".join(out) + "\n"


def show(paths, everything):
    """Print one run, by default the latest, or a table of all of them."""
    found = []
    for path in paths:
        found += find([path]) or sorted(path.glob("*.jsonl")) if path.is_dir() else [path]
    # Real runs come before the ones recorded here while testing.
    for place in () if paths else PLACES:
        found = found or find([place])
    if not found:
        raise ValueError("No recordings found in " + " or ".join(map(str, paths or PLACES)))
    if not everything and len(paths) < 2:
        print(f"Recording: {found[-1]}\n")
        print(report(load(found[-1])))
        return
    rows = []
    for path in found:
        lines = load(path)
        info = summary(lines)
        fights = [f["seconds"] for f in bosses(lines) if f["end"]]
        rows.append([path.name, info["revision"], info["wizards"], info["result"], info["stage"], clock(info["length"]), f"{info['low']:.0%}", info["downs"],
                     f"{sum(fights) / len(fights):.0f} s" if fights else "—"])
    print("\n".join(table(["Recording", "Revision", "Wizards", "Result", "Stage", "Length", "Lowest health", "Falls", "Average boss"], rows)))
