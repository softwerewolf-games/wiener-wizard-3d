# Run recordings

Playtest builds record every run you play or host. Each run is one file in the `runs` folder beside the game, so Dropbox syncs it:

```
~/Dropbox/ww-builds/ww-itemization/runs/2026-12-27_17-05-16_solo.jsonl
```

A build records when `BUILD.txt` sits next to the game, which `tools/ship.py` does and a Steam release does not. Run the game from the Dropbox folder. A copy extracted from the ZIP has no `BUILD.txt` and does not record. If the folder cannot be written to, recordings go in the game's own data folder under `runs`. From the editor, add `-- --record` to write to `artifacts/runs`.

```sh
python3 tools/ww.py runs          # Report on the latest run
python3 tools/ww.py runs --all    # One row for each run
python3 tools/ww.py runs FILE     # Report on one recording
```

In co-op only the host records, with all wizards in one file. No names, accounts or addresses are stored. A half-hour run takes about half a megabyte.

## Format

One JSON object on each line. Lines are only ever added, so a crash loses at most the last five seconds of play. A recording without an `end` line crashed, was killed or is still going.

Every line has `e` (what it is), `t` (run clock in seconds, which stops in menus) and `clock` (real seconds since the start). `who` is a wizard's seat, from 0.

| `e` | What it holds |
|---|---|
| `start` | `version` of this format, `revision` of the build, date, solo or host, heat, park seed and `radius` in metres, system, and each wizard with their permanent prizes |
| `sample` | Five seconds of play. See below |
| `hit` | One hit on a wizard: `by`, health `lost`, `hp` left |
| `down`, `revived` | A wizard fell, and to what, or got up |
| `pick` | Cards `offer`ed, the one `took` (from 0), `why` (level, boon or golden), `timeout`, and the whole build after it |
| `reroll` | The cards turned down and the `cost` |
| `station` | A chest, bell, press or other station used, its `cost` and `tickets` left |
| `item` | What came out, and `from` where. `boss_chest` and `elite_chest` are the free ones |
| `boss`, `boss_down` | A boss arrived with this much `hp`, or fell after `seconds` |
| `furious` | A boss had lived long enough to turn furious |
| `cleared`, `stage` | The last boss of a stage fell. The next stage began |
| `join`, `leave` | Co-op wizards |
| `debug` | The debug loadout changed the build, so the run is no use for balance |
| `error` | A script error and how often it came |
| `end` | `result` (victory, defeat, quit or closed), kills and the final builds |

A `sample` covers `seconds` of play:

- `stage`, `wave`, `last_call`, `boss` (name, share of health left and metres to the nearest wizard) and `toughness`, the enemy health multiplier
- `alive`, `spawned`, `killed` and `fled` enemies. Fled ones were left too far behind
- `kill_time`: seconds from first hit to death, added up for each kind of enemy. Divide by `killed`
- `frame_ms`, `worst_ms` and `tick_ms` for performance, with counts of `shots` and `fields`
- `wizards`, each with:
  - `dealt` and `boss`: damage by source, to everything and to bosses. `wasted` went past zero health
  - `took` and `healed`: by source. `spare_healing` came at full health
  - `hp`, `max_hp`, `low` (the lowest it got), `under_half` (seconds below half health) and `dodged`
  - `level`, `tickets`, `power`, enemies within 12 m as `near`, and `pos`
  - `speed` (average), `top_speed` and `slide` (seconds), in m/s

A `who` of -1 is damage nobody owns. Balance numbers are not stored, because `revision` names the commit that holds them.

Adding a field is safe. Change `VERSION` in `run_log.gd` and `runs.py` when an old field changes meaning.
