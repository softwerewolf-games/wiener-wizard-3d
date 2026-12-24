# Wiener Wizard 3D

## Cel-shaded fairground, December 24

The park now matches the wizards. Light falls in two flat tones with hard shadow edges, from `arena/cel.gdshaderinc`. Tiles are plain colour shapes with drawn seams instead of speckle. Props are flat vertex paint and no longer snap their vertices, so outlines stay put.

`arena/ink.gdshader` draws the outlines in one full-screen pass from scene depth, one world pixel wide, fading out between 40 and 150 metres. It covers the arena and the crowd, which mark their pixels in the stencil buffer. Wizards have an outline in their model, so they are left out and drawn first. Transparent spells and warnings draw over the ink. MSAA is off because it blended half pixels into every edge.

The new look costs 0.1 to 0.3 ms a frame. Median 800p frame p95 of three runs per side on an Apple M5 Ultra, against the previous commit with MSAA also off: movement 2.296 → 2.576 ms, horde 3.544 → 3.736 ms, squad 5.639 → 5.774 ms. All budgets and gates pass. The tracked 800p and 1080p baselines were recorded with MSAA on, so the bench tool will not compare against them until they are recorded again. Handheld and Windows hardware are untested.

## Fairground stands, December 24

Rebuilt the park around the slide controller with two kinds of piece: level slabs and straight ramps with vertical sides. Four stands, two small blocks, four stepping stones, nine jump ramps and four high strikers sit on flat ground. The radius stays at 250 metres, so packets and spawning are unchanged. Every position still has one height. Collision, enemies and spells read the same piece list in `arena/grounds.gd`.

Walls are new for combat. Enemies still cross them in one step in the simulation. The crowd view shows them climbing or dropping at 30 m/s. Puddles, blasts and attack tells follow ramps but stay level past an edge.

Surfaces use generated 64 px tiles at eight pixels per metre. The world renders at a whole-number fraction of the window, about 450 lines tall. The HUD stays at full resolution.

`arena/check.gd` drives production wizards down every ramp and launcher. Median p95 of three 800p runs per side on an Apple M5 Ultra, in milliseconds:

| Scenario | CPU tick before → after | Frame before → after |
|---|---|---|
| Movement | 0.132 → 0.061 | 2.198 → 2.413 |
| Horde | 0.551 → 0.476 | 3.317 → 3.645 |
| Squad | 0.899 → 0.867 | 5.058 → 5.592 |

The primitive regression gate fails (squad 152k → 207k) because the old park had almost no scenery. Tracked baselines are unchanged. Handheld and Windows hardware are untested.

## Steam co-op, December 21

Added Boxel-style Steam server codes, optional passwords, four-seat waiting rooms, rich presence and invite handling. The host runs the server in-process. Solo and direct LAN remain available without Steam. See [Steam setup and verification](../steam/README.md).

On an Apple M5 Ultra, four Godot processes filled a password-protected room over Steam's relay with anonymous test identities on App ID 480. All saw four players and reached at least level 4. Offline checks exercised wrong passwords, invite handling, late joins, seat reuse, disconnects and hosting again. The standard extension excludes the test client. The signed-in overlay and actual Steam launches still need a two-account test.

Local benchmark medians across three trials per side, in milliseconds. These scenarios measure game workloads independently of live network latency.

| Scenario | CPU tick p95 before → after | 800p frame p95 before → after |
|---|---|---|
| Movement | 0.103 → 0.104 | 3.677 → 3.703 |
| Horde | 0.854 → 0.857 | 5.567 → 5.624 |
| Squad | 1.593 → 1.598 | 8.404 → 8.291 |

Both profiles passed budget and regression gates. Local reports live under `artifacts/steam-before`, `artifacts/steam-final`, `artifacts/steam-ui-before` and `artifacts/steam-ui-final`.

## First build, December 21

Separate local Godot 4.6.1 project. The original mobile repository remains untouched. The mobile game's elemental spell names and fairground theme carry over. Vertical traversal, free aim and network play need a new simulation, so the first version uses GDScript throughout. No Rust extension or Steam account is needed for development.

The host owns movement, combat and upgrades. Clients send inputs, predict movement and reconcile against the host. World snapshots run at 15 Hz. Solo shares the host simulation. Direct ENet uses UDP 28462 for development.

## Integration

The game has one procedural park, six spells, four crowd types and two alternating bosses. The fairground, wizard and human models, animations and sound effects are generated in the project. Ramps use the same height model for moving enemies and impacts as the arena mesh. Three chests change movement or casting for the whole team.

The first co-op test uncovered oversized packets and disconnect errors. Compressed world snapshots now travel in chunks of at most 1,080 payload bytes. The receiver drops incomplete old updates. Peer relay is off. A long run caught an invalid fire field radius when collecting Flash Fry. The field now uses the grease radius, and the integration test covers this case.

## Verification on Apple silicon

| Check | Result |
|---|---|
| Movement | 24 scripted checks, including a 28.67 m/s momentum hop |
| Arena | 3.58 m ramp crossing, 9.98 m launch apex, clear spawn areas |
| Combat | Shared reactions, explosion boost, boss attacks, victory, endless and replication passed. The 88-enemy headless stress case averaged about 2 ms per step on this Mac. This excludes GPU rendering. |
| Interface | 18 isolated states, 7 rendered integrated states, 13 synthesized sound streams |
| Run integration | Upgrade pause, shared powers, dash fire, proximity revival, disconnect cleanup, endless, defeat and restart passed |
| Standalone Mac | Local signature verified. The final accelerated solo simulation beat eight bosses in 20m 11s of game time with 11,158 kills at level 66. No warnings or errors appeared in the final log. |
| Final co-op build | Rendered host plus three headless clients on one Mac. All four reached level 5. Host recorded 77 kills in 18 seconds. The peers exited successively with clean logs. |
| Windows and Linux | Exported x86-64 binaries and verified file formats. Runtime untested. All three desktop ZIP archives passed integrity checks. |

## Reproduce

Run from the Godot project directory. Use an installed Godot 4.8 binary or the workspace copy shown below.

```sh
engine=../.tools/godot-4.8/Godot.app/Contents/MacOS/Godot
for check in actors/verify arena/check combat/test_combat ui/check tests/integration
do
    "$engine" --headless --fixed-fps 60 --script "$check.gd" || exit 1
done
"$engine" --script ui/check.gd -- --scene --pictures
"$engine" --headless --fixed-fps 60 -- --solo --bot --marathon
tests/session.sh
GODOT="../build/mac/Wiener Wizard.app/Contents/MacOS/Wiener Wizard 3D" CAPTURE=1 tests/session.sh
```

## Next playtest

1. Tune crowd pressure, healing and upgrade frequency. A bot moving in circles and prioritizing damage won with full health. Test with new players and with a coordinated group.
2. Play on separate machines. Check latency, packet loss, real controller sensitivity and sound mix. Automated co-op tests use scripted input and dummy audio.
3. Validate signed-in Steam invites and launch behavior on Windows and Steam Deck hardware. The Mac build uses local ad hoc signing.
4. Tune upgrade combinations around the mobile roster and persistent unlocks.
