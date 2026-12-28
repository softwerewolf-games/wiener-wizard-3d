# Spellbook

Spells cast automatically with independent cooldowns. Up to two can be aimed instead, with the same power and cooldown. Melee, auras, Onion Rings, allies, traps, deployables, Squeeze Bottle, Flash Freeze and Backsplash always cast themselves. A master spell can be aimed if either ingredient can. The catalog groups the 63 playable spells by type.

| Page | Spells in slot order |
|---|---|
| Classics | Chili Blast · Fryer Grease · Hotdog Water · Shock Mustard · Snow Cone · Expired Kraut |
| Melee | Cleave · Flame Cleave · Chill Cleave · Blood Cleave · Shish Kebab · Taffy Pull |
| Piercing | Pretzel Bite · Pretzel Pierce · Shock Spear · Icicle · Chili Beam · Shock Beam |
| Rebounds | Pinball Pretzel · Brine Ball · Gum Ball · Croissant · Extra Chili |
| Explosives | Chili Bomb · Ice Bomb · Rot Bomb · Shock Bomb · Jalapeño Popper · Chill Burst |
| Traps | Snap Trap · Chili Trap · Sticky Trap · Condiment Cart · Chili Pot · Ice Box |
| Control | Tenderizer · Shock Strike · Ice Strike · Flash Freeze · Sticky Situation · Meat Grinder |
| Ground | Squeeze Bottle · Nacho Pump · Busted Keg · Backsplash · Roller Grill |
| Auras | The Vat · The Walk-In · The Stink · Meat Sweats · Onion Rings |
| Allies | Beefcake · Blood Sausage · Shock Familiar · Fire Familiar · Chill Familiar · Rot Familiar |
| Wildcards | Blood Burst · Blood Price · Hot Streak · Ferment · Double Shot · Gutter Ball |

## Six spells and four tomes

Each wizard chooses one of three cards on a level. The first two spell discoveries include a compatible partner when one is enabled. A new tome fills one slot until the run ends. The next rank returns within two fresh level deals. With all four slots full, only those books can level up. High-Strikers offer tome choices, with two ranks on gold. A clipped second rank gives +6% spell power. When options run out, instant bonuses use no slot.

| Tome | Per rank, up to five |
|---|---|
| Family Size | +8% to attack reach, area radii and jump distance |
| Chain Reaction | Direct kills splash. Combos can jump 1, 1, 2, 2 or 3 times, starting at 8 m and gaining 1 m per rank after the first |
| Double Dip | +3% damage for each earlier direct hit on the target, up to five. Starts over after two seconds without a hit. Any wizard's hits count |
| Quick Service | +7% cast speed |
| Extra Kick | +8% spell power |
| Bullseye | +5 percentage points of critical chance, effective cap 100% |
| Roller Skates | +5% move speed. +0.4% spell power for each m/s above 9, up to 42 m/s, held for 0.75 seconds. Cleaves and auras also hit bodies passed since the last cast for 60% damage |
| Thick Bun | +12 max HP, restoring that amount while alive. Every point of max health above the hero's starting health, from any source, adds 0.5% spell power |
| Extra Staff | 1, 1, 2, 2 or 3 more allies and devices for each ally spell. They share the wizard's cast speed and attack 15% faster per rank |
| Loyalty Card | Direct hits punch a card. After 8, 6, 5, 4 or 3 punches, another equipped spell is cast where the hit landed |
| Leftovers | +15% damage from your burn, poison and shock. A dying body passes your burn and poison to the 2, 3, 3, 4 or 5 nearest bodies within 5 m, at 60% strength plus 5 points per rank after the first. Kills by your statuses can set off Chain Reaction's splash |
| The Works | +6% damage for each different status on the target: burn, poison, soak, oil, gum, shock and chill. Chilled and frozen count once |
| Gravy Boat | Healing fills the boat, even at full health. Every 22, 18, 15, 12 or 10 HP healed sets off a blast around the wizard with a 6 m radius, for 40% of max health plus 6 points per rank after the first |

The first hand offers a tome that suits the starter, and two spells that suit the same one bring it within two hands. [Six builds](BUILD_ARCHETYPES.md) explains what each tome is for. Free casts add no punches. Auras and allies punch less than shots, and beams least. Leftovers needs a spell that burns or poisons, and The Works needs spells with two different statuses. Gravy Boat needs Meat Sweats, Blood Cleave, Blood Burst or Blood Price.

Ignite Fryer Grease with Chili Blast, electrify Hotdog Water with Shock Mustard or shatter Snow Cone's ice with Pretzel Bite. Chain Reaction seeks a fresh prepared group or pool every 0.15 seconds. The first burst deals half power and later jumps retain 72% of the previous burst. Each wizard can start one sequence every 0.4 seconds. The finishing wizard supplies the books, even when a teammate prepared the targets.

Chest items grant their effects immediately and stack independently of tomes. Specialty drops require a usable effect. A duplicate gold power gives the opener a rare drop. Good Scraps can add one different, eligible item for the opener. Tip Jar is a permanent power-up that pays tickets for elite kills. Its old item ID works in debug loadouts and stays out of the drop pool.

## Master spells

Spell upgrades raise an owned spell by a tier. Each tier above the first adds 45% base power and 10% casting speed. A level card can fuse two compatible tier 5 spells. [Fusion](fusion.gd) runs the fused spells on the host, with the mobile game's rules and 3D numbers. Their moving parts are ordinary constructs, so clients draw them without extra packet fields.

| Master | Ingredients |
|---|---|
| Triple Fried | Fryer Grease and Chili Blast |
| Mustard Monsoon | Hotdog Water and Shock Mustard |
| Shatter Platter | Snow Cone and Pretzel Bite |
| Frankensausage | Meat Grinder and Blood Sausage |
| Rotten Candy | Gum Ball and Expired Kraut |
| Dijon Dynamo | Onion Rings and Shock Familiar |

## Conditional spells

- Backsplash fires when you take damage while equipped. Roller Grill requires movement and gains power with speed.
- Blood Sausage needs two grunts' worth of blood within 14 metres. It rises from the nearest pool that has enough and drinks everything within 5 metres. Its own kills leave no blood. Beefcake draws ordinary enemies toward itself.
- Blood Price requires at least 6 HP. It spends 4 HP and returns 3 on a hit. Hot Streak counts team kills since you took damage.
- Double Shot fires two espresso beans from opposite sides of the wand toward one target. Tier 5 adds a third shot down the middle.
- Gutter Ball levels out after the first hit. Each of the first four enemies it passes adds 25% of the original damage to later hits. Tier 5 removes the target limit.
- Ferment needs two seconds between casts and a target within 14 metres. Its damage grows for up to ten seconds.

## Mobile comparison

The [mobile catalog](https://github.com/softwerewolf-games/wiener-wizard/blob/b9db8d3bceaa0e944550a06cc995cd095a6a12fa/sim/src/spell.rs) defines 66 entries. Its playable filter excludes Storm Thrust and Brine Beam (retired), plus Debug Soaker, Debug Oiler and Debug Fire. [spellbook.gd](spellbook.gd) retains the other 61 IDs without the shared spell prefix, their names, 25 classes, eight schools including secondary affiliations, and base cooldowns in ticks. Double Shot and Gutter Ball occupy the next two IDs. The numeric indices are local to this game.

[Progression](../progression.gd) follows the mobile simulation’s required badges. The six Classics, Pretzel Bite, Cleave, Snap Trap, Tenderizer, Meat Grinder and Squeeze Bottle start unlocked. The other 49 require lifetime milestones.

XP pickups also earn tickets. Water uses pool area, a fire impact covering a pool’s center boils it, and each kill adds a blood circle with twice the enemy size as radius, unless it lands in water or a sausage ate it. Pool duration represents fluid depth. Each successful summon counts as an ally raised. Direct spell kills count toward that spell and its class. Lethal burn and poison ticks count separately.

The five Heat levels and 19 permanent prizes use mobile token payouts, base prices and rank limits. Bite Back rolls on XP drops. Power Ups describes each effect.

The six Classics keep their 3D casting cadence. Other spells use base cooldowns scaled by haste. Damage, ranges, summon lifetimes and knockback use 3D tuning.

[Arsenal](arsenal.gd) implements the new spells on the host. [Ground](ground.gd) keeps liquids as small linked puddles that react with the ones they touch. Kills leave blood puddles, Squeeze Bottle pours syrup, sticky spells gum enemies up without oiling them, and Nacho Pump pours molten cheese. Every shot and construct carries the tier it was cast at, so tier 5 effects apply when it lands. Deployables stack to three and traps to four before the oldest gives way. Springs from Busted Keg and tier 5 Fryer Grease stop at the end of a wave. Allies are temporary constructs with simple movement and no independent health. Onion Rings creates a temporary orbit. Auras pulse on cast.

## Spell effects

Each spell has its own look. [Plates](fx/plates.gd) stages it: tables name the missile, its motion and wake, the pieces that fly from a hit and the piece that stands on the ground, and custom blasts, swings, beams and pours follow. No two spells share a missile, and `test_combat.gd` checks that. The spell ID in the existing shot tags, field types and effect events picks the look, so nothing extra is replicated.

[Props](props/props.gd) draws the food and kitchenware, with one MultiMesh for each model and no draw call for a model that is not on screen. [build_props.py](../../tools/build_props.py) writes them to `props/props.glb`. After changing a model, run it from the repository root, then view the result with [prop_preview.gd](../tests/prop_preview.gd).

[Brush](fx/brush.gd) combines grayscale silhouettes and flipbooks. It draws the looks shared by a school when a spell has none of its own. [Kit](fx/kit.gd) supplies the color ramps. A single [post pass](fx/impact_post.gdshader) applies a tight stepped glow and color grading below the HUD, on the same chunky pixels as the 3D view. Nearby explosions and strikes briefly distort the image around the impact. The [fragment mesh](fx/fragments.gd) animates sparks, droplets and ice chips in the vertex shader. When the burst pool fills, a new contact can replace residue older than 0.55 seconds. The six gameplay styles and the shot, field and burst limits stay the same.

Every effect follows the low-resolution look of the arena. [pixel.gdshaderinc](fx/pixel.gdshaderinc) holds the shared rules:

- Puddles use the ground's eight texels to the metre, on the same grid. Sprites use about 18, rounded to a power of two between 16 and 128 a side, and read the matching atlas mip. Keep mipmaps on in the import settings of `spells.png`.
- `paint` rounds every color to six flat tones with a little ordered dither between them. Fades use `fade_steps` instead of smooth alpha.
- Surface patterns move at 12 frames a second. Blood lies still unless it is electrified. Sprites, shots and hit timing still move every frame.

Kills also leave a [coat of blood](fx/gore.gd) that lasts two and a half minutes and carries over between waves. Each peer draws its own from the deaths it sees, up to 768 pools and 768 splashes, and the oldest dry up first. Kills close together spread one pool. On the host these pools are what Blood Sausage and the Frankensausage grinder drink. Peers dry theirs when a sausage appears in a snapshot. Blood poured by a spell lies in an ordinary puddle and feeds them too. Only puddles burn, and blood never conducts.

Blood that falls in standing water leaves no pool. It [clouds the water](fx/blots.gdshaderinc) for eight seconds, up to 32 clouds at once, and the water still conducts, freezes and boils. To add another kind of water, answer for it in `Ground.standing`, then have its shader include that file and call `bloodied`, and pass its material to `gore.gd` along with the puddles'.

Statuses are painted on the body by [status.gdshaderinc](fx/status.gdshaderinc). The crowd shader and the [wizard overlay](fx/coat.gdshader) share it, and `SpellFx.mask` picks the layers. The film shows at any range. Flames, drips, gum and arcs are extra stamps within 32 metres, capped at about 420 a frame. Each frozen body adds one instance of the [ice block](crowd/ice.gdshader), and pieces of broken blocks use the same batch. To see them all together, run [reactions.gd](../tests/reactions.gd) with the `status` scene. Gum replicates in the top bit of the wind-up byte, which a leap in flight still uses for its height.

Use matching host and client builds. A shot still takes 11 bytes, but its six-bit tag now identifies the spell. The two sweeps at indices 6 and 7 never fire projectiles, leaving those values for hostile missiles. Transient effects can carry a sixth field with the spell ID. Backsplash still uses grease for gameplay.

The game ships with the atlas. After changing masks in `vfxlab/masks`, run `python -m vfxgen.game` from the repository root with the [generator](../../vfxgen/README.md) installed. Keep atlas order synchronized with the constants in Brush and the UV calculation in [paint.gdshaderinc](fx/paint.gdshaderinc). The generator tests compare the baked pixels and check the gutters around animated frames.

To inspect the roster in Godot 4.8, import the game once, then run this from the repository root with a display and `GODOT` set to the editor executable. The [capture script](../tests/spell_gallery.gd) uses a temporary session with all spells available and stationary targets. It saves four WebP images per spell without changing the player profile.

```powershell
& $env:GODOT --path wiener-wizard-3d --audio-driver Dummy --fixed-fps 60 --resolution 960x540 --script tests/spell_gallery.gd -- "$PWD/artifacts/spells/gallery"
```

For comparison with Spell Stage, use a separate capture folder and append `--lineup` after its path. This hides the HUD and player and stages six impacts on the actual arena floor. Add `--motion` to save 48 frames at 30 fps per spell. The capture uses a fixed camera and synthetic lightning endpoints. The default mode above casts at enemies through the player camera.

Run the combat test for every entry and snapshot path, then the network suite for input and live co-op. The standard benchmark still cycles the original six spells.

## Familiar models

The Chill, Shock, Fire and Rot Familiars are a popsicle, a mustard jar, a chili and a fish skeleton. `tools/build_familiars.py` generates their `.glb` files in `combat/familiars/`. Edit the shapes there, run it, then reimport. `familiars.gd` draws and animates them on every peer. `tests/familiar_preview.gd` renders each one from five angles to `artifacts/familiars.png`.

## Walking summons

Beefcake follows his spell icon: one wide eye, one tooth, a boulder of a fist and a coiled sausage for a shield. Blood Sausage walks upright with its claws out. `tools/build_props.py` builds each as a body and separate limbs in `combat/props/props.glb`. `_beefcake` and `_sausage` in `combat/fx/plates.gd` hold the joints and swing them from the ground covered, on every peer. Run `tests/reactions.gd` with `-- <folder> summons` to see both from five sides, standing and walking.
