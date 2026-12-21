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

Use the same build on all devices. Unzip the entire package so the Steam libraries stay with the game.

1. Sign in to Steam on each computer. Choose **Host co-op**, optionally set a room password, then choose **Create Steam lobby**.
2. Use **Copy code** to share the 13-character code with up to three friends. They select **Join co-op**, paste or type the code and choose **Connect**. Share any password separately. **Invite friends** also works when the Steam overlay is available.
3. Choose **Start run** when everyone is ready. Friends can join mid-run if a seat is open. The pause menu shows the code again. A new lobby gets a new code.

This development build uses Steam test App ID 480. For playtests, have everyone launch Wiener Wizard first and use the code. See [Steam setup and testing](steam/README.md) for the native build and invite limitations.

**Without Steam**, choose **Host co-op → Host on LAN** for immediate play. On a trusted local network, enter the displayed IPv4 address in **Join co-op**. Use `127.0.0.1` for additional instances on the same computer. LAN uses UDP 28462 and has no password.

The host runs the simulation. Leaving as host ends the session. Co-op keeps running through menus. Collect XP as a team and choose upgrades individually. Stand within four metres of a downed teammate for about 2.5 seconds to revive them.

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

# Optional for solo and LAN. Required for Steam co-op.
python3 tools/build_steam.py

python3 tools/ww.py check
python3 tools/ww.py bench
python3 tools/ww.py bench --profile 1080p
```

Each benchmark saves a Markdown summary, raw samples, device details and a JSON report in `artifacts/`. Add `--baseline path/to/report.json` to check for regressions on matching hardware. See [local reference measurements](benchmarks/baselines/m5-ultra/README.md). The [CI workflow](.github/workflows/game.yml) runs headless checks on Linux, Windows and macOS.

The game uses Godot 4.6.1 and GDScript. From a fresh checkout, open the project once in Godot to import assets or run `godot --headless --import` inside `wiener-wizard-3d`. Export presets reference the matching official release templates in `.tools/templates` at repository root. See the [development log](wiener-wizard-3d/DEVLOG.md) for verification and limitations.
