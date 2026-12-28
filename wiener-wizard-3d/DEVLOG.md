# Wiener Wizard 3D

## A new park every stage, December 26

The seed used to turn one hand-built park round and scatter stations over it. All 99 pieces of terrain stood in the same places relative to one another, and the test only checked that the Big Top had moved.

`arena/planner.gd` now draws a park for each seed: the order, spacing and distance of the four landmarks, the links between them, seven to nine chutes and ridges out to the ring road, and any hills and loose jumps. It keeps to the shape of the classic park's runs. They leave a stand square to its edge, arrive lined up with what follows, bend wide and slope gently, and nothing crosses a run or a jump's landing. Hills and jumps go only where runs already lead up to them and on. The planner then works out which run ends can turn into which runs, allowing for the speed a climb needs. A park must join 93% of its runs in one loop, offer four climbs back from the ring road and feed that road both ways round. Star pads keep off the turns it expects.

Of 20 seeds the final planner had not seen, less one kept from an earlier round, all pass the linking, coverage and launcher checks of `tests/flow.gd`: 97 to 100% of runs linked, 82 to 90% of the park passed. The search for one unbroken ride is less settled. On 11 generated parks it found one through at least 90% of the runs in 9, but only one of those held when ridden again in one go. Two parks gave 53% and 70%. The old rotated parks held in 3 of 6. The standard check therefore rides generated parks with `--quick`, which skips the search.

Drawing takes about 0.7 seconds and up to 3, so the next park is drawn on a worker thread during play. The host sends the finished plan, about 11 KB, because two machines can round differently and settle one placement in different ways. Seed 0 is still the classic park.

`tests/benchmark.gd` had been starting each trial on a random seed, because it set its bot flag after the run began. Turning the park hardly showed in the timings. Different parks would, so it now asks for seed 0. With both versions pinned, median headless movement tick p95 of three runs a side on an Apple M5 Ultra is 0.089 → 0.087 ms and squad 1.689 → 1.745 ms. Two generated parks took 0.13 to 0.16 ms and 1.57 to 1.81 ms, inside the budgets. Rendered timings, handheld and Windows hardware are untested.

## Park detail pass, December 25

The park keeps its cel shading, ink and chunky pixels, with much more drawn into them. `tools/build_tiles.py` bakes `arena/tiles.png`, 32 tiles of 128 px that Godot imports as a texture array. It has turf, dirt, planks, cut stone, cloth, bark, leaves, metal, shingles, playbills and lettered signs. Ground and stands now use 16 texels to the metre instead of 8, and props are textured at 32 where they used to be flat paint.

`arena/paint.gd` lays tiles on every part it builds and has smooth pipes, turned shapes, hoops, pictures and glowing bulbs. `arena/props.gd` holds the models: six food stands, three kinds of tree, bushes, piles of hay and crates, lanterns, bunting, the high striker and all the stations. The tents, Big Wheel, coaster, Helter Skelter, fence and skyline are rebuilt with it. Walls carry a stone foot, a frieze, a row of lamps, playbills and timber ribs. Grass and flowers grow along walls and in drifts. The plaza has a medallion, a cobbled border and a kerb. The sky gained the sun, mesas and dithered bands.

Light falls in three tones instead of two. Grass draws after the ink without writing depth, so it has no outlines and spells and warnings cover it.

Rides, launchers and stations have not moved. Piles are the one new kind of obstacle. They lean on stand walls, on a physics body of their own: on the shared one their extra shapes were enough to change how `tests/flow.gd` replays its tour. Stands of food are two metres wider, for the barrels and crates beside them.

`tests/park_preview.gd` photographs every landmark, station and model.

The sky's vertical seam, where the bearing wraps, is gone. The hills fade into the haze in checked steps, because their flat base showed as a line from high up. The medallion samples inside its tile's edge, which removes a line across its middle.

Median 1080p frame p95 of three runs per side on an Apple M5 Ultra: movement 2.697 → 2.939 ms, horde 4.647 → 4.708 ms, squad 6.061 → 6.184 ms. All budgets and time gates pass. The draw call and primitive gates fail because the park has more in it: squad 282 → 328 draws and 245k → 350k primitives, movement 149 → 215 and 123k → 297k. Tracked baselines are unchanged. Handheld and Windows hardware are untested, and a handheld run should come before a release.

## Routes round the whole park, December 25

`tests/flow.gd` measures flow. Production wizards hold slide, never jump or dash, and ride from the end of every run into each run nearby, at every speed they arrive with. It reports the runs you can keep leaving and coming back to, how much of the park they pass, and where each failed hand-off broke. It then finds one long ride and repeats it without a pause. Scored the same way, the old layout linked 2 of 78 runs and passed 4% of the park. This one links 77 of 77 and passes 87%, and one unbroken ride of 428 seconds takes in 73 of them at 38 m/s on average.

Banked chutes now join each stand to the next, touching the ground halfway. Every stand also has a chute or a ridge to the ring road. The ring road has hills, and its jump ramps stand back to back, so it runs both ways. `arena/route.gd` lays each run as a turn, a straight and a turn, so it leaves and arrives in line. The stands are lower, 24, 20, 15 and 15 metres instead of 32, 24, 16 and 16, because a slide from the ring road could not climb the old ones.

Climbing now takes 0.9 of gravity from a slide where it took 1.65. Going down still adds 1.65. Jump ramps bring a slide up to 42 m/s, were 30, and throw it lower.

Median 800p frame p95 of three runs per side on an Apple M5 Ultra: movement 2.605 → 2.650 ms, horde 4.139 → 4.264 ms, squad 6.566 → 6.794 ms. Budgets pass. The movement primitive gate fails, 99.6k → 110.9k, 1.4 points over its 10% limit, because the park has more ramps. Handheld and Windows hardware are untested.

## Curved runs and surfing, December 24

The side terraces and stepping stones are gone. Long runs swept along straights and circular arcs replace them, and every ramp now has a rounded brow and foot. A chute has a plank floor and sides that curl up, so it carries a slide round its bend. A surf ridge falls away at 53 degrees on both sides, too steep to walk. `Piece` in `arena/grounds.gd` gives the exact height of each shape, and collision, mesh, enemies and spells all read it. Two chutes leave the Big Top, two ridges leave the Big Wheel, and a 214 metre ridge winds from the Big Top toward the Big Wheel.

Holding slide now grips slopes up to 68 degrees, including on landing. A fall onto a slope becomes speed along it. Sliding off a lip keeps the angle of the surface, where it used to go level. Rounded brows still hold a slide. The wizard leans square to the slope. The controls and packets are unchanged.

Jumping within 0.18 seconds of hitting a wall kicks off it with the speed from before the hit. A press up to 0.1 seconds early waits for the wall and does not spend the double jump. Each spot works once until landing.

`arena/ink.gdshader` compares angles instead of depth slopes, so the facets of a curve seen edge on no longer draw as corners. Stands are separate meshes, so those out of view are skipped.

## Shadow cut while sliding, December 24

The sun used two shadow zones that met about 7.6 metres from the camera. Tall stands behind the camera could drop out of the near zone, which cut their shadow along a straight line near the bottom of the screen. The sun now uses one zone. Ray casts towards the sun from 22,550 visible points disagreed with the picture at 144 points before and 25 after, the rest being shadow edges. Close shadows are slightly softer.

## High refresh rates, December 24

The simulation, collisions and packets stay at 60 Hz. The host now draws the camera, wizards, enemies, shots and summons part way between the last two ticks, so displays above 60 Hz get new positions every frame. Joined players already smoothed enemies this way and now smooth wizards too. This shows movement up to one tick (17 ms) late. Looking around is still immediate. Steps too long to be movement are drawn as jumps.

In a straight 20 m/s run at 144 fps, 63 of 109 frames used to show no motion. Now none do, and per-frame speed varies by 2%. Median 800p frame p95 on an Apple M5 Ultra: movement 2.595 → 2.600 ms, horde 3.869 → 3.908 ms, squad 5.864 → 5.987 ms. All gates pass.

## Cel-shaded fairground, December 24

The park now matches the wizards. Light falls in two flat tones with hard shadow edges, from `arena/cel.gdshaderinc`. Tiles are plain colour shapes with drawn seams instead of speckle. Props are flat vertex paint and no longer snap their vertices, so outlines stay put.

`arena/ink.gdshader` draws the outlines in one full-screen pass from scene depth, one world pixel wide, fading out between 20 and 95 metres. It covers the arena and the crowd, which mark their pixels in the stencil buffer. Wizards have an outline in their model, so they are left out and drawn first. Transparent spells and warnings draw over the ink.

Hard steps in a shader crawl as the camera moves, and MSAA cannot see them. `arena/steady.gdshaderinc` spreads tile seams, painted ground lines and stripes over one screen pixel. Shadow edges and ink use narrow ramps, the sky takes four samples a pixel, and wizard and enemy textures use their mipmaps. MSAA is 4x for geometry edges. In a slow camera drift over five views, average frame-to-frame flicker fell 46% and hard pixel pops fell 77%.

Median 800p frame p95 of three runs per side on an Apple M5 Ultra, against the first cel-shaded version, both at 4x MSAA: movement 2.605 → 2.595 ms, horde 3.792 → 3.869 ms, squad 6.027 → 5.864 ms. All budgets and gates pass. The tracked 800p and 1080p baselines were recorded at 2x MSAA, so the bench tool will not compare against them until they are recorded again. Handheld and Windows hardware are untested.

## Fairground stands, December 24

Rebuilt the park around the slide controller with two kinds of piece: level slabs and straight ramps with vertical sides. Four stands, two small blocks, four stepping stones, nine jump ramps and four high strikers sit on flat ground. The radius stays at 250 metres, so packets and spawning are unchanged. Every position still has one height. Collision, enemies and spells read the same piece list in `arena/grounds.gd`.

Walls are new for combat. Enemies still cross them in one step in the simulation. The crowd view shows them climbing or dropping at 30 m/s. Puddles, blasts and attack tells follow ramps but stay level past an edge.

Surfaces use generated 64 px tiles at eight pixels per metre. The world renders at a whole-number fraction of the window, about 450 lines tall. The HUD stays at full resolution. (Since December 25 this is the optional Retro 3D resolution. The default is native.)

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
