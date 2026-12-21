# Wiener Wizard 3D

A third-person, one-to-four-player survival game. Outrun a crowd of hungry fairgoers, mix food spells and defeat The Cook at last call. Each run lasts 20 minutes plus the final boss. The host can continue into endless mode.

## Start playing

The local development builds live in `build/`. On this Mac, open **build/mac/Wiener Wizard.app**. Use **Play Wiener Wizard.command** to launch the latest source with the local Godot editor binary. Open `wiener-wizard-3d/project.godot` to edit the game.

| Platform | Local development build |
|---|---|
| macOS universal | `build/mac/Wiener Wizard.app` |
| Windows x64 | `build/windows/Wiener Wizard.exe` |
| Linux x64 | `build/linux/WienerWizard.x86_64` |

The binaries, tools and screenshots are local artifacts excluded from Git. This project is separate from the mobile prototype.

## Play together

1. On one computer, choose **Host co-op** and note the LAN address. Select **Start hosting**. The run starts immediately.
2. On up to three other computers on the same network, choose **Join co-op**, enter the host address, then select **Connect**. Use the same build on all devices. For additional instances on the host machine, use `127.0.0.1`.
3. Collect XP as a team. Each wizard gets a separate choice of upgrades. Stand within four metres of a downed teammate for about 2.5 seconds to revive them.

The host runs the simulation on UDP 28462. Leaving as host ends the session. Co-op keeps running through menus. Play on a trusted local network. This prototype has no authentication, Steam relay, invites, host migration or split screen. Steam is the intended distribution platform.

## First run

Move with **WASD**, aim with the mouse and hold **left click** to cast. Use **1–6**, **Q/E** or the wheel to switch spells. Auto spells target nearby enemies independently. After leveling up, pick a card with **1–3** or click it.

Dash with **Shift**, tap **Space** twice for a double jump, and hold **C** or **Ctrl** to slide. Dash into a jump and hop again just as you land to carry your speed. Slide down the banked ramps and look for launch pads. See [full controls including gamepad](wiener-wizard-3d/actors/CONTROLS.md).

| Cast | Result |
|---|---|
| Fryer Grease → Chili Blast | Ignite the slick and burn the crowd |
| Hotdog Water → Shock Mustard | Triple damage on soaked targets and chain lightning |
| Hotdog Water → Snow Cone | A longer freeze |
| Snow Cone → a different spell | Shatter frozen enemies for extra damage |
| Expired Kraut | Poison gas that lingers on the ground |
| Chili Blast at your feet | Launch yourself and nearby allies without friendly damage |

Teammates can complete each other's combinations. Hunt for three chests marked with spinning stars on the ramps. Each grants the entire squad a new ability for the rest of that run. Twin Twists adds a second manual projectile, Soda Pop gives you a third jump, and Flash Fry makes dashes leave burning grease.

## Development

Read [AGENTS.md](AGENTS.md) for the iteration loop and [Performance checks](benchmarks/README.md) for device profiles and failure thresholds. Run these commands from the repository root with Python 3.9+.

```sh
# First checkout only, if Godot 4.6.1 is missing
python3 tools/setup_godot.py

python3 tools/ww.py check
python3 tools/ww.py bench
python3 tools/ww.py bench --profile 1080p
```

Each benchmark saves a Markdown summary, raw samples, device details and a JSON report in `artifacts/`. Add `--baseline path/to/report.json` to check for regressions on matching hardware. See [local reference measurements](benchmarks/baselines/m5-ultra/README.md). The [CI workflow](.github/workflows/game.yml) runs headless checks on Linux, Windows and macOS.

The game uses Godot 4.6.1 and GDScript. From a fresh checkout, open the project once in Godot to import assets or run `godot --headless --import` inside `wiener-wizard-3d`. Export presets reference the matching official release templates in `.tools/templates` at repository root. See the [development log](wiener-wizard-3d/DEVLOG.md) for verification and limitations.
