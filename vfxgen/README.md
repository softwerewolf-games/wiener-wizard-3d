# vfxgen

Make grayscale masks for shader gradient ramps. This standalone Python package uses NumPy to generate fields, Pillow for rasterization and PNGs, and PyYAML for batch recipes. It runs outside Godot.

![Generated noise, shape and flipbook samples](samples.png)

## Install

Run from the repository root with Python 3.10 or newer. In PowerShell, use a virtual environment.

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -e ".[dev]"
```

On macOS or Linux, create the environment with `python3 -m venv .venv` and activate it with `source .venv/bin/activate`. Use `python -m pip install -e .` to skip the development tools. All commands also accept `python -m vfxgen` in place of `vfxgen`.

## Browse the starter library

```sh
vfxgen batch presets/library.yaml
vfxgen sheet out/
```

Open `out/index.html` directly in a browser. The starter set contains 51 noises, 50 shapes and 10 flipbooks. The sheet embeds thumbnails, plays flipbooks at 12 fps and works offline. Click a thumbnail to open the full PNG or its name to open the JSON recipe. Hover for parameters. Use **Tile 2 × 2** to inspect seams. Fire, Ice and Acid affect only the preview. For packed RGB, choose one channel to preview as a mask.

The sheet is a snapshot. Run `vfxgen sheet out/` again after adding files. Keep the PNG and JSON pairs beside the HTML to preserve the full-size links.

## Generate variants

```sh
vfxgen noise --preset voronoi --count 20 --size 512 --seed 1
vfxgen shape --preset star --count 30
vfxgen flipbook --preset lightning --grid 4x4 --size 1024
vfxgen noise --preset fiery --bits 16 --set warp=0.15 --set contrast=1.5
vfxgen shape --preset ring --rgba --set thickness=0.08 --set breakup=0.14
vfxgen shape --preset star --set points=6 --set inner=0.22 --set outline=true
vfxgen flipbook --preset smoke --grid 4x5 --stylize 5 --threshold 0.12
```

- Generate into a different directory with `--out PATH`. Each run takes the next available numbers and leaves existing PNG/JSON pairs intact. The filename index and random seed are independent.
- Seed 1 uses the base geometry. Subsequent seeds vary shape proportions and orientations as well as random details. `--count` increments the seed. Repeated `--set key=value` options override preset values using YAML scalar syntax.
- Sizes are 256, 512 and 1024. Noise and shape masks default to 512. Flipbooks default to 1024 with a 4×4 grid.
- Outputs default to 8-bit grayscale. `--bits 16` preserves 16 bits per sample. `--rgba` writes white RGB and the mask in alpha. Use linear sampling for mask data when mapping values through a shader ramp.

## Presets and controls

| Family | Presets |
| --- | --- |
| Gradient noise | `perlin`, `clouds`, `fiery`, `wispy`, `smoke`, `swirl`, `anisotropic`, `directional`, `grunge` |
| Cellular noise | `voronoi` (inverted F1), `f1`, `f2`, `crackle` (shaped F2 − F1), `cells`, `cracks`, `caustics`, `stars` |
| Shape | `circle`, `ring`, `star`, `starburst`, `polygon`, `cross`, `flare`, `glow`, `claw`, `triangle` |
| Spell shapes | `splat`, `crown`, `drop`, `bubble`, `shard`, `ribbon`, `spark` |
| Flipbook | `lightning`, `burst`, `flame`, `smoke`, `detonation` |

The [Spell Stage](../vfxlab/README.md) uses a separate [20-mask recipe list](../presets/spells.yaml). The splat and splash crown use `points` to control fingers and jets. The ribbon runs from the projectile at the left to the trailing tip at the right.

**Noise.** The gradient lattice, cellular feature points and displacement fields wrap. The first and last sample positions represent the same phase. Set `scale` for cells per tile, `warp` for displacement, and `contrast`, `bias` and `invert` for levels. Fractal fields also use `octaves`, `lacunarity`, `gain` and `stretch`. Each octave rounds its frequency to whole cycles. The generator skips higher octaves above half the resolution.

**Shapes.** Radii, thickness and displacement use half the image width as one unit. Set `radius`, `inner`, `points`, `thickness` and `rotation` in degrees as appropriate. `points` counts rays, sides or claw strokes. `hardness` ranges from 0 for soft to 1 for crisp. Use `outline=true` for an inner outline and `breakup` to perturb the signed distance field. Glow and flare accept `curve=linear`, `smoothstep` or `exponential`. Masks use 3× supersampling by default, adjustable with `samples=2` through `4`, followed by a Lanczos downsample and a three-pixel clear border.

**Flipbooks.** Grids are columns × rows, packed left-to-right then top-to-bottom. Choose `3x3`, `3x4`, `4x4`, `4x5` or `5x5`. Size caps the longest sheet dimension. Square frame width is `floor(size / max(cols, rows))`. For example, 1024 at 4×5 gives 204 px frames on an 816×1020 sheet. Each frame has a two-pixel empty border. The grid is included in the filename, such as `T_Flipbook_Lightning_01_4x4.png`.

Use `--stylize N` for 2–256 levels including black and white. `--threshold` removes low values before quantization and defaults to 0.09. With stylization off, masks retain continuous falloff.

| Animation | Controls and motion |
| --- | --- |
| Lightning | `branches`, `roughness`, `thickness`. Recursive displacement, a persistent spine, changing branches and a fading glow. |
| Burst | `erosion`, `thickness`. An expanding wave decelerates and breaks apart. |
| Detonation | `lobes`, `turbulence`. A hot center opens into an irregular shell before disintegrating. Defaults to six levels. |
| Flame | `width`, `warp`. Periodic advection samples one cycle without duplicating its first frame. Play on repeat. |
| Smoke | `buoyancy`, `confinement`, `impulse`. A 112×112 grid advects density and velocity with vorticity confinement and pressure projection over 48 steps. |

## Save, replay and pack

Every PNG has a JSON recipe containing the resolved parameters. Replaying uses the recipe, so the original PNG can be absent. For byte-for-byte reproduction, keep the same generator revision and dependency versions.

```sh
vfxgen regen out/T_Shape_Star_01.json --out selected
vfxgen pack out/T_Shape_Star_01.png out/T_Noise_Clouds_01.png out/T_Shape_Glow_01.png --bits 16
```

Packing expects three equal-size generated masks with sidecars, in R, G, B order. It renders the recipes at full precision before encoding. The packed sidecar embeds all three recipes. PNG edits made outside this tool are ignored.

For a custom batch, copy [library.yaml](../presets/library.yaml) and edit the jobs. Each job accepts generator options plus a `params` mapping.

```yaml
- family: shape
  preset: starburst
  count: 12
  seed: 41
  size: 512
  params: {points: 18, inner: 0.14}
- family: flipbook
  preset: flame
  grid: 5x5
  params: {stylize: 4, threshold: 0.14}
```

## Verify

```sh
python -m pytest tests/test_vfxgen.py
python -m ruff check vfxgen tests/test_vfxgen.py
```

The same tests can run with `python -m unittest discover -s tests`. They check all supported noise sizes, continuous periodicity, shape borders and antialiasing, deterministic recipe replay, grid order, loop continuity, quantization and PNG channel precision.
