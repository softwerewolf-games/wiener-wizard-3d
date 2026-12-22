# Wiener Wizard controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move and strafe | WASD | Left stick |
| Look | Mouse | Right stick |
| Jump, then double jump | Tap Space twice | Tap A twice |
| Dash in movement direction | Shift | B |
| Slide | Hold Ctrl or C | Hold LT |
| Choose a spell on level-up | 1–4 or click | D-pad and A |
| Open or close the spell shop | Tab | Y |
| Summon The Cook at the grill after 10 minutes | E | X |
| Pause | Escape | Start |

Spells target enemies automatically. Solo play pauses during level-up and shopping. Co-op keeps running.

A dash with no directional input goes forward. For a long hop, jump as you dash, then tap jump again at touchdown. Steer across your current path in the air to gain lateral speed. Slide downhill for extra speed and jump off the ramp to keep it. The dash recharges after 0.85 seconds.

## Verification

Run these commands from `wiener-wizard-3d/` with Godot 4.8.

```sh
godot --headless --path . --script res://actors/verify.gd --fixed-fps 60
godot --path . --script res://actors/verify.gd --fixed-fps 60 -- --portrait
```

The first command runs scripted checks against a floor, wall, ledge and incline. It exits with a nonzero code on failed assertions. The second needs a display and the arena module. It saves the menu and gameplay views to `/tmp/wizard_portrait.png` and `/tmp/wizard_trailing.png` on macOS. It omits the UI so the full character is visible. Gamepad button tests use synthetic input events. Stick sensitivity and trigger feel still need a physical controller.
