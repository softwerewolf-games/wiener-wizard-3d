# Wiener Wizard · Spell Stage

A standalone Godot 4 Compatibility scene for judging the six classic spell styles before committing to character or environment art. The grid is one world unit per cell. The fine circle uses the spell's radius from the game at the time of this study. All motion runs from the same clock so a paused impact can be compared across styles.

## Run

Import [project.godot](project.godot) into Godot and press F5, or use the following from the repository root with the local editor.

```powershell
$godot = 'C:\Godot_v4.8-stable_win64.exe'
& $godot --path vfxlab
```

All 20 grayscale masks are included. The scene reads the PNGs directly, so it works without Python or a prior texture import. The masks directory uses `.gdignore` only in this lab. Copy PNGs without that file if you want Godot to import them into a game.

| Key | Control |
| --- | --- |
| 1–6 | Change spell. While paused, preserve the current instant. |
| Space, R, S | Pause or resume, replay, toggle quarter speed |
| Left / right arrows, click | Step by 1/60 second or seek by horizontal position |
| P, minus / plus, W | Toggle post, adjust bloom, toggle the refraction pulse |
| D, F, X | Toggle daylight, distant camera, three overlapping casts |
| M, V, H | Show grayscale values, toggle fragments, hide controls |

## Art direction

Give each element a shape that survives desaturation. Use hard bands inside the main silhouette, a short bright contact, then softer motion that clears the center. Limit white to thin accents and short peaks. The weakest distinction in this pass is between the residual water and oil pools. Judge them again with the projectile and spray out of frame.

| Spell | Motion and layer choices |
| --- | --- |
| Chili Blast | Bright core, expanding lobes, ground-hugging flames, a broken heat patch and drifting ash |
| Fryer Grease | Heavy arcing globs, an amber slick and slowly turning streaks |
| Hotdog Water | Forked splash, fast droplets, outward rings and a caustic pool |
| Shock Mustard | Violet-edged yellow links, staggered contact stars and short radial fragments |
| Snow Cone | Faceted shards, a growing frost fracture and glints that travel between tips |
| Expired Kraut | A green slick, rising irregular vapor and open bubble outlines |

Start with post off, check distance, then check overlap and daylight. Look for a clear direction of travel, a readable contact point and distinct lingering effects. Use the first 90 ms to judge white clipping and the 260 ms pose to judge silhouette. In [finish.gdshader](finish.gdshader) the screen-space glow uses a thresholded approximation from the LDR screen mip chain. The contact refraction lasts 320 ms and the grade is applied before the HUD. The lab's reaction light is a radial floor tint. It does not illuminate other objects.

## Iteration

[spells.gd](spells.gd) controls timings and placement. [sprites.gd](sprites.gd) holds independent ramp swatches in the game's element order and reuses sprite nodes. [ink.gdshader](ink.gdshader) maps the masks through those ramps, with erosion driven by a second grayscale texture. The lab uses one ramp per element plus ash. The game has separate base and highlight ramps. Color, timing and radius changes here do not change the game.

To try new bakes, generate into a fresh directory. Copy selected PNG/JSON pairs into `vfxlab/masks` under their existing names. The lab expects one mask per role and square flipbook grids. Keep [spells.yaml](../presets/spells.yaml) in sync with committed assets.

```powershell
vfxgen batch presets/spells.yaml --out artifacts/vfx/candidates
vfxgen sheet artifacts/vfx/candidates
python -m unittest discover -s tests
```

For a portable HTML review, capture the scene on a machine with a display and run the bundler. The browser shows captured frames. The Godot project provides live parameter changes.

```powershell
$dest = Join-Path $PWD 'artifacts/vfx'
& $godot --path vfxlab --resolution 960x540 --disable-vsync -- stills "$dest/compare"
& $godot --path vfxlab --resolution 960x540 --disable-vsync -- sequence "$dest/motion"
python vfxlab/review.py "$dest/compare" "$dest/motion" "$dest/Spell-Stage.html"
```

## In-game effects

The game packs these masks into one atlas and combines them with terrain-aware pools and 3D lightning. The lab uses individual materials and fixed test arcs for inspection. Its full-screen controls stay in this project. The game uses a dusk grade, three bloom radii and a localized pulse on nearby heavy impacts. See the [in-game capture instructions](../wiener-wizard-3d/combat/SPELL_ROSTER.md#spell-effects) for the full roster and the six-spell comparison camera.
