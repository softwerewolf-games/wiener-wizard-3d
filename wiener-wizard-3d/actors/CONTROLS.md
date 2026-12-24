# Wiener Wizard controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move and strafe | WASD | Left stick |
| Look | Mouse | Right stick |
| Jump, then double jump | Tap Space twice | Tap A twice |
| Dash in movement direction | Shift | B |
| Slide | Hold Ctrl or C | Hold LT |
| Fire aimed spells | Hold left / right mouse | Hold RT / RB |
| Choose a stat between waves | 1–4 or click | D-pad and A |
| Shop and ready up | Arrows and Enter or click | D-pad and A |
| Pause | Escape | Start |

Spells target enemies automatically. Select **Auto** under a spell in the shop or pause menu to aim it yourself, up to two at a time. The first takes the left button and the second the right. Aimed spells go where the crosshair points, including empty ground. Melee, auras, allies, traps and other spells centred on you stay automatic. Between waves everyone picks upgrades and shops. Select Next Wave to ready up. In co-op the pause menu leaves combat running.

A dash with no directional input goes forward. For a long hop, jump as you dash, then tap jump again at touchdown. Steer across your current path in the air to gain lateral speed. Slide downhill for extra speed and jump off the ramp to keep it. The dash recharges after 0.85 seconds.

## Verification

Run these commands from `wiener-wizard-3d/` with Godot 4.8.

```sh
godot --headless --path . --script res://actors/verify.gd --fixed-fps 60
godot --path . --script res://actors/verify.gd --fixed-fps 60 -- --portrait
```

The first command runs scripted checks against a floor, wall, ledge and incline. It exits with a nonzero code on failed assertions. The second needs a display and the arena module. It saves the menu and gameplay views to `/tmp/wizard_portrait.png` and `/tmp/wizard_trailing.png` on macOS. It omits the UI so the full character is visible. Gamepad button tests use synthetic input events. Stick sensitivity and trigger feel still need a physical controller.
