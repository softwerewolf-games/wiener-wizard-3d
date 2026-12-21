# Wiener Wizard 3D

## First build, December 21

Separate local Godot 4.6.1 project. The original mobile repository remains untouched. The mobile game's elemental spell names and fairground theme carry over. Vertical traversal, free aim and network play need a new simulation, so the first version uses GDScript throughout. No Rust extension or Steam account is needed for development.

The host owns movement, combat and upgrades. Clients send inputs, predict movement and reconcile against the host. World snapshots run at 15 Hz. Solo shares the host simulation. Direct ENet uses UDP 28462 for development. Steam invites and relay support are pending.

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

Run from the Godot project directory. Use an installed Godot 4.6.1 binary or the workspace copy shown below.

```sh
engine=../.tools/Godot.app/Contents/MacOS/Godot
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
2. Play on separate machines. Check latency, packet loss, real controller sensitivity and sound mix. The current co-op test uses loopback, scripted input and dummy audio.
3. Add Steam lobby discovery, invites and transport, then validate Windows and Steam Deck builds on hardware. The Mac build uses local ad hoc signing.
4. Expand the spell roster and upgrade combinations from the mobile prototype. There is no persistent unlock progression yet.
