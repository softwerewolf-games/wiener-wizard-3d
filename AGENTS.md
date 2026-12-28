# Working on Wiener Wizard 3D

This checkout contains the standalone Godot 4.8 game. The mobile prototype lives elsewhere. Work from the repository root. See [README](README.md) for the game and [performance guide](benchmarks/README.md) for methodology and budgets.

## Iteration loop

1. Check `git status --short` and scope the change. Keep unrelated work intact. On a fresh machine run `python3 tools/setup_godot.py` or set `GODOT` to the 4.8 editor executable.
2. For runtime changes measure the unmodified checkout first. Run `python3 tools/ww.py bench --out artifacts/before`. Choose a fresh output path for each run. Add a rendered before/after pair with the same `--profile 1080p` or `--profile 800p` for visual, camera, HUD, effects, arena or crowd changes when a display is available.
3. Make a focused change and extend the relevant test. Run `python3 tools/ww.py check`. Add `--network` for changes to inputs, authority, session state, upgrades or replication. It uses Bash and UDP 28462. Keep the gameplay loop and benchmark deterministic where possible.
4. Run `python3 tools/ww.py bench --baseline artifacts/before/report.json --out artifacts/after` on the same hardware. Inspect the full summary and trial spread. A one-trial run is useful while editing. Use three trials per side for decisions. Record missing hardware coverage explicitly.
5. Report what changed, tests run, profile and device, p95 before and after, remaining risks and the results path. Investigate red gates. Keep evidence of noisy runs. Changes to budgets, scenario load or tracked baselines deserve their own rationale and review. Never replace a baseline just to clear a failure.

After moving anything in the park, or changing how slides move, run `tests/flow.gd` with `-- --out=<folder>`. It rides production wizards between every pair of nearby runs, lists each hand-off that breaks and where, and draws `flow.png` and `tour.png`. Add new runs through `courses()` in `arena/grounds.gd` so it knows about them.

Generated parks have twice the classic park's ground (`area` in `arena/grounds.gd`). `tests/flow.gd -- --area=1` tries another size. Wide parks have empty wedges between the long runs, so their coverage floor is 65%, against 80% for the classic size. Raise it when something fills them.

Seed 0 is the hand-built classic park, used by bots and benchmarks. Real runs draw a new park from their seed in `arena/planner.gd`. After changing the planner, ride about 20 seeds it has not seen with `tests/flow.gd -- --seed=<n> --quick`, several at a time. Send anything the planner decides through `Grounds.plan()`, because joined players build from the host's plan and never plan themselves.

## Follow-up for in-game feedback

Run toasts and station prompts are intentionally hidden while interactions change. Reintroduce feedback one flow at a time. Keep top-center instructions sparse. The old triggers remain in `main.gd`, `arena/prizes.gd` and `combat/director.gd`. The UI currently filters messages in `ui/interface.gd`.

- [ ] Show small floating prices over chests and present rewards on a chest-opening screen with an opening animation.
- [ ] Show shrine charge progress and offer a choice when the High-Striker finishes charging.
- [ ] Queue bottom-right unlocks for badges, wizards and spells. Decide separately how to show temporary rewards.
- [ ] Revisit station actions, costs, failed actions, Rush Bell progress, stage and boss transitions, co-op alerts and countdowns during playtests.

## Windows playtests via Dropbox

For a requested Windows playtest or Dropbox refresh, run `python3 tools/ship.py` from the repo root after the relevant iteration checks. This is the normal remote playtest handoff. Prefer a clean commit so the build is identifiable. The command builds the normal Steam libraries, runs `check --network`, exports a fresh Windows release, and verifies the files in `~/Dropbox/ww-builds/`. Keep the stable filenames and preserve unrelated files and playtest results. Always include both DLLs with the executable.

Use `python3 tools/ship.py --dest artifacts/ship-preview` for a local rehearsal. An explicit `--dest` overrides `WW_SHIP_DIR`, which overrides the default. Report the destination, revision and any failures. Local checksum verification does not establish remote sync or Windows runtime success. See [remote playtests](README.md#remote-windows-playtests) for setup and launch instructions.

## Code map

| Area | Owner files | Fast checks under wiener-wizard-3d |
|---|---|---|
| Movement, camera, costume | actors/ | actors/verify.gd |
| Park geometry, physics, prizes | arena/ (layouts: planner.gd) | arena/check.gd, tests/flow.gd |
| Park textures and models | tools/build_tiles.py, arena/paint.gd, props.gd, scenery.gd | tests/park_preview.gd |
| Spells, enemies, serialization, visuals | combat/director.gd, ground.gd, fusion.gd, rules.gd, parade.gd | combat/test_combat.gd |
| Damage, cooldowns, health and tome numbers | balance/*.csv, combat/balance.gd, [guide](wiener-wizard-3d/balance/README.md) | tests/balance.gd, tests/tomes.gd, `ww.py balance` |
| Recordings of real runs | run_log.gd, tools/runs.py, [format](wiener-wizard-3d/RUN_LOG.md) | tests/recording.gd, `ww.py runs` |
| Look of each spell, props | combat/fx/plates.gd, combat/props/, tools/build_props.py | combat/test_combat.gd, tests/prop_preview.gd |
| Authority, session lifecycle, prediction | main.gd | tests/integration.gd, tests/session.sh |
| Steam codes, lobby, transport | net/, steam/src/, tools/build_steam.py | tests/steam.gd, [live relay test](steam/README.md) |
| HUD, menus, generated sounds | ui/ | ui/check.gd |
| Chest opening | ui/chest_show.gd, chest_base and chest_lid in arena/props.gd | ui/check.gd, tests/chest_preview.gd |
| Items: chest models and their icons | tools/build_items.py, tools/model_kit.py, ui/prize_stage.gd | ui/check.gd, tests/prize_preview.gd |
| Spell icons, drawn from models that are not shipped | tools/build_spells.py, tests/prize_preview.gd with --spells | python3 -m unittest discover -s tools |
| Power-up, prize and menu icons, drawn the same way | tools/build_perks.py, tests/prize_preview.gd with --perks | python3 -m unittest discover -s tools |
| Workloads and gates | tests/benchmark.gd, tools/ww.py, benchmarks/policy.json | python3 -m unittest discover -s tools |

The host owns damage, upgrades, pickups and enemy state. Keep solo on the host path. Preserve the 60 Hz gameplay tick and 15 Hz replication cadence unless explicitly redesigning them. Exercise both ends when changing packet layout. Keep benchmark drivers under tests/ and use production code for timed work. Keep Godot UID sidecars with scripts. Generated builds, .godot, .tools and raw artifacts stay out of Git.

For Steam changes run `python3 tools/build_steam.py` before `python3 tools/ww.py check --network`. Confirm `PASS native Steam extension loaded` in `tests-steam.txt`. Normal checks substitute an in-memory Steam service and exercise the real Godot peers. Never export a build staged with `--relay-test`. Keep solo and LAN usable on a checkout without Rust or Steam.
