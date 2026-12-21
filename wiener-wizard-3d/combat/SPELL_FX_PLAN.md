# Spell FX implementation plan

## Running the first implementation

From the repository root, run the preview with the Godot 4.6.1 executable in `GODOT`.

```sh
"$GODOT" --path wiener-wizard-3d --script tests/spell_preview.gd
"$GODOT" --path wiener-wizard-3d --script tests/spell_preview.gd -- --lightning --slow
"$GODOT" --path wiener-wizard-3d --script tests/spell_preview.gd -- --lightning --orbit --slow
"$GODOT" --path wiener-wizard-3d --script tests/spell_preview.gd -- --slow --ramp
"$GODOT" --path wiener-wizard-3d --fixed-fps 60 --script tests/spell_preview.gd -- --capture
```

The default preview keeps three targets stationary and fires all six spells through the combat director. It ends with a close-range Chili Blast. Use `--lightning` for a six-target formation that demonstrates dry, soaked and frozen strikes. Capture mode writes selected frames to `artifacts/fx-*.png` and overwrites the previous captures. Add `--ramp` after `--` to save a separate banked-track set.

Shock Mustard follows the [mobile Arc Lightning implementation](https://github.com/softwerewolf-games/wiener-wizard/blob/b9db8d3bceaa0e944550a06cc995cd095a6a12fa/sim/src/lib.rs#L3228-L3302). The 3D version uses a fixed six-target limit per chain, crosshair priority for manual casts and the existing wet and shatter reactions. The host sends one `arc` event per hit. Its size value carries the damage fraction before reactions so later strokes can taper. Each link renders its own endpoint sparks without a second event. The first bolt starts at the wand's star. Targeting and knockback use the simulation muzzle so animation never changes combat.

Tune the six profiles in [kit.gd](fx/kit.gd). The first pass uses a GDScript catalog, a generated ramp atlas, one tileable noise texture and procedural shader masks. [SpellFX](fx/spell_fx.gd) batches projectile heads, trails, forked bolts and accents. The [field pool](fx/field_pool.gd) caches ground geometry and emitter positions by field ID. [Parade](parade.gd) still owns the crowd, hit flashes, frozen bodies and hostile warnings.

## Tuning Shock Mustard

- Use `--lightning` to check the foreshortened cast from the wand. Add `--orbit` to see the same strikes from the side and above. Check that the forks stay anchored as the camera moves and that the yellow core remains visible against the plaza.
- [Discharge](fx/discharge.gd) builds the shared branching tube and contact arcs at setup. The main path runs from local X = 0 to 1. Its transform puts those ends at the host's strike positions. Secondary strands and a soft halo share the same mesh. The separate projectile trail material no longer handles lightning.
- [The discharge shader](fx/discharge.gdshader) uses the kit's base and highlight ramps. Its instance data contains the element, normalized age, remaining strength and phase. Tune the return stroke and the halo here. Keep displacement zero at both ends.
- [SpellFX](fx/spell_fx.gd) staggers the visible links by up to 62 ms without waiting for other events. It stops drawing contact arcs and sparks beyond 32 metres. The glow uses the shared ramp atlas and depth-tested masks, avoiding dynamic light changes during combat. All of these effects use the session's visual clock.

## Design

**First playable goal** — One wizard lays down Fryer Grease. Another fires Chili Blast into it. Both see the slick catch, can tell where the fire ends, and can still see a boss winding up behind it. A third wizard joining mid-burn sees an active fire immediately. Snow Cone then proves we can give the same projectile and impact a different silhouette through data alone.

The December 21 Dropbox guide (`ww-builds/vfx-guide.md`) infers a reusable art kit from an asset inventory. Adopt its separation of shape, color and timing. Build original food-themed art, sized for our third-person camera and bright fairground. Leave movement, camera, damage, targeting, upgrade rules and network cadence alone.

## What we author

Give each visual decision one owner. Keep the first catalog small enough to read in one file under `combat/fx/`. Use typed, reusable Godot resources for the entries artists will tune. Resolve and validate references at setup.

| Part | Owns | Example |
|---|---|---|
| Form | Geometry, attachment and timing of named layers | A projectile has a head and trail. An impact has a flash, ring and fragments. A field has a rim and fill. |
| Element | Base and highlight ramps, masks, fragment mesh and motion | Chili spits rising pepper flecks. Snow throws falling facets. Both use the same impact timing. |
| Reaction | A small change to specific layers when combat confirms an outcome | Ignition replaces the slick fill and adds one outward flare. Shatter adds ice fragments to the incoming spell's impact. |
| Context | Actual position, velocity or endpoints, radius, stable ID where available, and local age | Twin Twists already creates two shot IDs. Flash Fry already creates a burning field. |

Map existing [spell IDs](rules.gd) to these parts. For example, `FIRE` selects chili for projectile and impact, `GREASE` selects grease for projectile, impact and field, and `INFERNO` selects the same field form with a chili fill and oily edge. A later beam could reuse chili's ramps and flecks by defining its own geometry and anchors once.

**Composition rule** — Start with the form's slots, fill them from the element, then apply confirmed reactions in their own slots. Keep one main silhouette and one footprint per source. Combine independent accents, and cap repeated accents per frame. A shock hit on a wet, frozen enemy can produce a yellow impact, cyan shards and outgoing arcs together. It should never play three full explosions. Let visual quality reduce decoration only. Keep range and active boundaries tied to combat values at every quality.

## How the renderer gets its facts

Add a session-owned `SpellFX` child to [Parade](parade.gd). Use its existing `draw_frame(dt)` path after [Director](director.gd) interpolates replicas. Feed transient cues through `Parade.burst()`. Migrate one family at a time, with exactly one renderer for each migrated cue. Leave enemies, loot, enemy shots, boss warnings, the wave gap, captions and unconverted effects in Parade. In particular, enemy slams also use `blast`, so check both kind and spell ID.

| Input | What to draw | Lifetime and missing data |
|---|---|---|
| Shots keyed by ID, with type, position and velocity | Orient a mesh head, sample a short tapered trail from the displayed position | Stop sampling on removal and let the tail die. Reset on discontinuity or ID reuse. A fast shot can land between snapshots, so an impact must work alone. |
| Fields keyed by ID, with type, position and radius | Draw the current footprint. On an observed `GREASE → INFERNO` change, keep the rim and flare once. | A first observation of `INFERNO` starts the loop directly. This also covers Flash Fry. Stop the active rim on removal. Clients have no remaining lifetime. |
| Enemy status bits | Anchor readable accents to the existing crowd pose and size. Preserve the white hit flash and frozen silhouette. | Check `> 0` on both host timers and client bit values. Preserve visible setup cues such as wet droplets on a frozen target. Never estimate damage ticks from a bit. |
| `blast`, `arc`, `shard` events | Play a short burst at the supplied position, a bolt between the supplied endpoints, or shards at the supplied victim position | These are expendable one-shots. Never infer hits from disappearing shots, retarget arcs locally or require a matching live victim. |

[Session FX delivery](../main.gd) is unreliable and separate from snapshots. Keep the 60 Hz host simulation and 15 Hz snapshots unchanged. The host decides reactions. A lost burst can remove a flourish, while the next snapshot restores persistent cues. Keep caption throttling separate from the graphics. Never parse combo text or use gameplay RNG for variation. Use a local seed and a clock advanced by the existing draw path so solo pause freezes animation. Clear histories and pools with the session.

## What each combination should communicate

| Play | What the player sees | Source of truth |
|---|---|---|
| Fryer Grease → Chili Blast | Amber slick, then a quick flare across the same footprint and low red-orange flames. An oiled target away from a slick can burn independently. | Field type change and enemy burn bit, independently |
| Hotdog Water → Shock Mustard | Round blue beads give way to angular yellow-white links. Each wet target takes triple damage. | Wet bit and individual `arc` events. Even a single dry target gets a bolt from the wand. |
| Hotdog Water → Snow Cone | Blue beads remain visible under a pale, angular ice shell. The shell lasts for the actual longer freeze. | Wet and ice bits. The host already handles duration. |
| Frozen → any non-snow hit | The incoming element stays legible as ice chips fly off the victim. | Independent `blast` and `shard` events |
| Expired Kraut | Green bubbles rise inside a quiet field edge. Smaller bubbles follow poisoned targets out of the cloud. | Gas field and toxic bit |

## Implementation order

### 1. Prove the handoff with the existing art

- Add the catalog and a small state tracker. Route player fire and grease through it using existing shapes first. Leave the other spells on the old path. Track field changes by ID, independent of array order. Treat first observations as current state.
- Add a reproducible FX preview alongside the [combat lineup](test_combat.gd). Drive real casts and impacts against a stationary target on the plaza and a ramp. Allow normal speed, slow playback and fixed-time captures. Include the actual over-the-shoulder view.
- **Exit test** — The host and a replica receiving snapshots without burst events both show the correct field. A repeated snapshot never retriggers ignition. A late join shows no historical flash. Restarting the run leaves no old trails.

### 2. Finish one combination and prove reuse

- Build a small, original kit. Start with a 256-pixel-wide ramp atlas with padded base/highlight rows per element, grayscale cloud, cell and streak noise, and glow, ring, star and droplet masks. Use the game's existing hues as anchors. Test in daylight with bloom off.
- Share ramp sampling, scrolling noise and erosion code across a rim-lit head, a tapered ribbon, a burst sprite and a ground surface. Use a short velocity-aligned tail first if needed. Batch camera-facing trail segments from bounded histories. Use pooled MultiMeshes for repeated heads, rings and fragments, with per-instance ramp, age and variation. No material or scene allocation per hit.
- Start with a flash under 0.08 s, an eased ring reaching the supplied radius by 0.25 s and flecks gone by 0.6 s. Check the first frame and the view during a close blast jump. At 36 m/s the guide's 0.3 s trail would stretch 10.8 m. Start near 0.08 s (2.9 m) and tune in motion.
- Use ground meshes with world XZ noise for GL Compatibility. Sample [park height](../arena/park.gd) when constructing a field footprint, cache the geometry, and check banked edges against the actual affected area. Avoid permanent marks that resemble live hazards.
- **Exit test** — Capture the two-player ignition sequence. Add Snow Cone by swapping ramp rows, cellular noise and shard shapes. No new renderer branch, shader or packet field for snow. Verify that silhouettes still distinguish spells in grayscale.

### 3. Complete the six spells and stress the combinations

- Add water, mustard and kraut profiles. Reuse trail geometry for segmented lightning with fixed endpoints. Add shatter fragments and body accents at the existing head, torso and feet positions. Replace old player FX paths as coverage lands. Preserve the crowd batches.
- Exercise every row above, including wet + frozen + shock, oil without a field, Twin Twists, Flash Fry and teammate follow-ups. Compare a solo run, a host and a joining client. Check the boss warning and safe wave gap through overlapping spells.
- **Exit test** — A new combination of known outcomes needs no pair-specific scene. Turning off decorative layers leaves the same gameplay, field footprints, status clues and hostile warnings.

## Performance and verification

Reserve capacity for shot heads, active boundaries and gameplay cues. Keep spell decoration out of the shared crowd and warning batches. Start from the existing limits of 96 shots, 30 fields and 88 enemies. Bound trail samples, active bursts and transparent screen coverage. Drop distant wisps and extra sparks first, then shorten trails. Count dropped layers and peak usage in the preview. Add flipbooks, smoke and lights only where captures show a readability benefit.

For each runtime change, take fresh three-trial CPU and rendered 1080p or 800p baselines before editing. Extend [combat tests](test_combat.gd) for the handoff cases, pool saturation, cleanup, and unchanged simulation results with FX enabled or disabled. Run `python3 tools/ww.py check --network` and repeat both profiles against their matching baselines. Follow the [benchmark guide](../../benchmarks/README.md) and keep the preview outside timed scenarios.

Inspect horde and squad frame p95/p99, draw calls, primitives, memory growth, tick time and snapshot size. Apply both [absolute and relative gates](../../benchmarks/policy.json), including 16.67 ms frame p95 and 4,320 bytes compressed snapshot p95. Report device, trial spread and artifact paths. The [Mac reference](../../benchmarks/baselines/m5-ultra/README.md) is historical. Measure Windows and Steam Deck separately when hardware is available.

**Later decisions** — The manual cast cue only carries a player ID, automatic shots lack that cue, and clients receive neither per-hit amounts nor exact status durations. Defer precise muzzle synchronization, damage numbers, crit feedback and timed damage pulses until there is a concrete need for more host data. Review any packet change independently and measure event traffic separately from snapshots. Keep screen shake and full-screen flashes out of this pass.
