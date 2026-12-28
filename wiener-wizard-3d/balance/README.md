# Tuning the game

Edit these files in Excel, Numbers, Google Sheets or a text editor. Save as CSV and restart the game. No code changes are needed.

| File | What it sets |
|---|---|
| [spells.csv](spells.csv) | Damage, cooldown, reach and duration of every spell |
| [masters.csv](masters.csv) | Damage and cooldown of the six master spells |
| [tomes.csv](tomes.csv) | What each tome gives at each rank |
| [enemies.csv](enemies.csv) | Enemy health, speed and damage |
| [rules.csv](rules.csv) | Tiers, burn, poison, shock, freezing, critical hits, and how enemies grow over a run |

- **Damage** is one hit from a tier 1 spell with no bonuses. Each tier adds `tier_power`, which is 45%.
- **Cooldown** and **duration** are in seconds. **Reach** is in metres.
- A blank cell means the value does not apply to that spell. Filling it in does nothing.
- Keep the first column, the headings and the names as they are. Other columns can change.
- Numbers on tome and tier cards follow these files. Sentences do not. If critical hits stop dealing double damage, the Bullseye text needs a rewrite too.
- In a multiplayer game the host's numbers count, so everyone should run the same build.

`tests/balance.gd` finds missing, mistyped, duplicate and unused rows. `python3 tools/ww.py check` runs it with everything else. The other checks test how the game works, so they use the fixed numbers in `tests/sample_balance` and tuning never breaks them. Leave that folder alone unless a rule itself changes.

Run `tests/tomes.gd` by itself to see how the tomes compare with the live numbers. It also reports exact values that no longer match, which is fine after a change.

A few numbers are still in code: starting stats, items, power-ups, wave sizes, status durations, puddle sizes and one-off tier 5 sizes.
