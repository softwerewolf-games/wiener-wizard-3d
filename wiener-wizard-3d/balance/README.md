# Tuning the game

Edit these files in Excel, Numbers, Google Sheets or a text editor. Save as CSV and restart the game. No code changes are needed.

| File | What it sets |
|---|---|
| [growth.csv](growth.csv) | One or two automatic stat increases for each wizard per level |
| [spells.csv](spells.csv) | Damage, cooldown, reach and duration of every spell |
| [masters.csv](masters.csv) | Damage and cooldown of the six master spells |
| [tomes.csv](tomes.csv) | What each tome gives at each rank |
| [enemies.csv](enemies.csv) | Enemy health, speed and damage |
| [rules.csv](rules.csv) | Tiers, burn, poison, shock, freezing, critical hits, and how enemies grow over a run |

- **Wizard growth** uses the model ID in the first column. Set a positive amount for each stat, leaving both secondary fields empty for a single bonus. Use the stat keys in `GROWTH_LABELS` in [progression.gd](../progression.gd). Percentage bonuses use percentage points. Max health, burn and shock use flat amounts. Regen means HP restored per ten seconds.
- **Damage** is one hit from a tier 1 spell with no bonuses. Each tier adds `tier_power`, which is 45%.
- **Cooldown** and **duration** are in seconds. **Reach** is in metres.
- A blank cell means the value does not apply to that spell. Filling it in does nothing.
- Keep the first column, the headings and the names as they are. Other columns can change.
- Numbers on tome and tier cards follow these files. Sentences do not. If critical hits stop dealing double damage, the Bullseye text needs a rewrite too.
- `squad_spawns` and `boss_health_per_player` set how much harder the game gets for each extra wizard. XP and tickets from each pickup shrink as `squad_spawns` grows, so a squad levels about as fast as one wizard.
- Enemy speed, `aim_lead`, `shot_speed` and `spawn_ahead` decide how often enemies reach a moving wizard. They matter more than enemy damage.
- In a multiplayer game the host's numbers count, so everyone should run the same build.

## See what a change did

```sh
python3 tools/ww.py balance --quick --out artifacts/balance-before
# Edit the numbers, then:
python3 tools/ww.py balance --quick --out artifacts/balance-after --baseline artifacts/balance-before/results.json
```

This plays the six builds 3, 10 and 20 minutes into a run, plays squads of two and four with mixed builds, and measures every spell on its own. It prints a report, starting with whatever misses the targets, and saves it as `report.md`. With `--baseline`, changed results show the old number too. Leave out `--quick` to also measure every tome on every build, which takes a few minutes.

| File | What it sets |
|---|---|
| [report_phases.csv](report_phases.csv) | Each stage of the run: its boss, upgrades, items and targets |
| [report_builds.csv](report_builds.csv) | Spells and tomes of each build, how fast it moves and how close it stands |

At each stage every build has the same number of upgrades. The targets are first guesses, to be corrected by playtests.

**What it cannot tell you.** The wizard is a simple bot. It runs laps, chases what is out of reach and circles the boss. It does not dodge, slide, aim or use the terrain, so real wizards take less damage. Drive-Thru is given a steady 26 m/s, which is generous in a boss fight. The same numbers always give the same report. With other random seeds, results usually move by about 5% and sometimes by 20%.

## Compare with a real run

Playtest builds record every run. `python3 tools/ww.py runs` reports on the latest one. See [run recordings](../RUN_LOG.md).

## Checks

`tests/balance.gd` finds missing, mistyped, duplicate and unused rows. `python3 tools/ww.py check` runs it with everything else. The other checks test how the game works, so they use the fixed numbers in `tests/sample_balance` and tuning never breaks them. Leave that folder alone unless a rule itself changes.

Run `tests/tomes.gd` by itself to see how the tomes compare with the live numbers. It also reports exact values that no longer match, which is fine after a change.

A few numbers are still in code: starting stats, items, power-ups, wave sizes, status durations, puddle sizes and one-off tier 5 sizes.
