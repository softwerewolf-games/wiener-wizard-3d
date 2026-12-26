# Wiener Wizard controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move and strafe | WASD | Left stick |
| Look | Mouse | Right stick |
| Jump, then double jump | Tap Space twice | Tap A twice |
| Dash in movement direction | Shift | B |
| Slide | Hold Ctrl or C | Hold LT |
| Fire aimed spells | Hold left / right mouse | Hold RT / RB |
| Pick a level-up card | 1–3 or click | D-pad and A |
| Reroll level-up cards | R | Y |
| Shop and ready up | Arrows and Enter or click | D-pad and A |
| Pause | Escape | Start |

Spells target enemies automatically. Select **Auto** under a spell in the shop or pause menu to aim it yourself, up to two at a time. The first takes the left button and the second the right. Aimed spells go where the crosshair points, including empty ground. Melee, auras, allies, traps and other spells centred on you stay automatic. Between waves everyone picks upgrades and shops. Select Next Wave to ready up. In co-op the pause menu leaves combat running.

A dash with no directional input goes forward. Its burst fades even in midair. Hold slide downhill to build speed, steer to carve, then jump off the ramp and hop again at touchdown. You keep the speed you brought into a dash. Release slide on the ground to brake.

At 32 m/s or faster you can shove regular enemies aside without losing speed. Bosses still block you, and attacks can still hit you. At lower speeds, steer past the edge of the pack or jump early enough to clear the front row. Bigger enemies need more clearance.

Painted ridges are too steep to walk. Hold slide to surf them: steer up the face to stay on, down it to gain speed. Let go of the stick and you slip off the bottom. Holding slide as you land on a slope turns the fall into speed, and leaving a curved wall throws you the way it points. Jump as you hit a wall, just before or just after, to kick off it at the speed you came in with. Steer along the wall to bend the kick. Each spot works once until you land, so chain between walls. It does not use your double jump.

Wooden chutes with painted sides carry a slide round the bend by themselves.

The camera tilts with the slope and pulls back smoothly as you accelerate. Above 32 m/s, speed lines fade in around the edges of the screen. The dash recharges after 0.85 seconds.

## Wizard rigs

The `actors/dogs/*_rigged.glb` models are generated from the originals beside them. Edit the poses or shapes in `tools/build_wizards.py`, run it, then reimport. All five share one skeleton and one set of clips. Wyatt's bun is built from the `VEST` and `PAD` tables. The others keep their supplied buns, shortened by `SHORT` and hung from `HEM`.

`actors/rig.gd` blends the idle, walk, slide, air and down clips. The models also contain a `cast` clip that the game no longer plays. The bun has its own bones, so it bounces apart from the body.

`tests/rig_preview.gd` renders contact sheets to `artifacts/`. Add `-- --all` for every wizard side by side, `--hero=0..4` to pick one, or `--back` for larger chase camera views. After changing a model, run `tests/lineup.gd` to refresh the menu portraits in `ui/dogs.png`.

## Verification

Run these commands from `wiener-wizard-3d/` with Godot 4.8.

```sh
godot --headless --path . --script res://actors/verify.gd --fixed-fps 60
godot --path . --script res://actors/verify.gd --fixed-fps 60 -- --portrait
```

The first command runs scripted checks against a floor, wall, ledge and incline. It exits with a nonzero code on failed assertions. The second needs a display and the arena module. It saves the menu and gameplay views to `/tmp/wizard_portrait.png` and `/tmp/wizard_trailing.png` on macOS. It omits the UI so the full character is visible. Gamepad button tests use synthetic input events. Stick sensitivity and trigger feel still need a physical controller.
