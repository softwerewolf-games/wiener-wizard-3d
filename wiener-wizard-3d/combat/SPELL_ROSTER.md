# Spellbook

**Tab** and **Shift+Tab** turn pages. On a controller use **Y** and **X**. Number keys select an occupied slot on that page. Q/E, the wheel and the bumpers wrap within the page. The HUD gives a short hint for the selected spell.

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
| Wildcards | Blood Burst · Blood Price · Hot Streak · Ferment |

Choose an active spell before a level-up to get an equip card unless it is already automatic. Taking the card replaces that slot. Your first automatic spell stays the same. A long summon cooldown leaves other spells available after the usual short delay.

## Conditional spells

- Backsplash fires when you take damage while it is selected or equipped. Roller Grill requires movement and gains power with speed.
- Blood Sausage consumes a death within 14 metres from the last 12 seconds. Beefcake draws ordinary enemies toward itself.
- Blood Price requires at least 6 HP. It spends 4 HP and returns 3 on a hit. Hot Streak counts team kills since you took damage.
- Ferment needs two seconds between casts and a target within 14 metres. Its damage grows for up to ten seconds.

## Mobile comparison

The [mobile catalog](https://github.com/softwerewolf-games/wiener-wizard/blob/b9db8d3bceaa0e944550a06cc995cd095a6a12fa/sim/src/spell.rs) defines 66 entries. Its playable filter excludes Storm Thrust and Brine Beam (retired), plus Debug Soaker, Debug Oiler and Debug Fire. [spellbook.gd](spellbook.gd) retains the other 61 IDs without the shared spell prefix, their names, 25 classes, eight schools including secondary affiliations, and base cooldowns in ticks. The numeric indices are local to this game.

[Progression](../progression.gd) follows the mobile simulation’s required badges. The six Classics, Pretzel Bite, Cleave, Snap Trap, Tenderizer, Meat Grinder and Squeeze Bottle start unlocked. The other 49 require lifetime milestones. The 3D game keeps upgrade cards in place of the mobile spell shop, merges, tiers, ultimates and school bonuses.

Each minute starts a new wave, up to 20. XP pickups also count as tickets. Water uses pool area, a fire impact covering a pool’s center boils it, and each kill adds a blood circle with twice the enemy size as radius. Pool duration represents fluid depth. Each successful summon counts as an ally raised. Direct spell kills count toward that spell and its class. Lethal burn and poison ticks count separately.

The five Heat levels and 19 permanent prizes use mobile token payouts, base prices and rank limits. Hot raises XP requirements by 25%. Shop discounts, interest and resale bonuses apply to XP, open auto slots and spell replacement. Bite Back uses direct team damage. The Prizes tab describes each effect.

The six Classics keep their 3D casting cadence. Other spells use base cooldowns scaled by haste. Damage, ranges, summon lifetimes and knockback use 3D tuning.

[Arsenal](arsenal.gd) implements the new spells on the host. Ground pools stand in for simulated fluids. Recent kills supply blood, grease represents syrup, and molten cheese uses burning ground. Allies are temporary constructs with simple movement and no independent health. Onion Rings creates a temporary orbit. Auras pulse on cast. Effects share six elemental styles and the existing shot, field and burst limits.

Run the combat test for every entry and snapshot path, then the network suite for input and live co-op. The standard benchmark still cycles the original six spells.
