# Wiener Wizard 3D

A third-person, one-to-four-player survival game. Outrun a crowd of hungry fairgoers, mix food spells and defeat The Cook at last call. Survive 20 waves of 30 seconds each. Bill appears at the end of wave 10 and The Cook at the end of wave 20. The host can continue into endless mode.

For procedural VFX masks, flipbooks and an offline preview gallery, see the [vfxgen guide](vfxgen/README.md).
Use the separate [Spell Stage](vfxlab/README.md) Godot project to preview six spell effects and compare post-processing.
To rebuild the in-game atlas or capture all 63 spells from the player camera, see [spell effects](wiener-wizard-3d/combat/SPELL_ROSTER.md#spell-effects).

## Start playing

The local development builds live in `build/`. On this Mac, open **build/mac/Wiener Wizard.app**. Use **Play Wiener Wizard.command** to launch the latest source with the local Godot editor binary. Open `wiener-wizard-3d/project.godot` to edit the game.

| Platform | Local development build |
|---|---|
| macOS universal | `build/mac/Wiener Wizard.app` |
| Windows x64 | `build/windows/Wiener Wizard.exe` |
| Linux x64 | `build/linux/WienerWizard.x86_64` |

The binaries, tools and screenshots are local artifacts excluded from Git. This project is separate from the mobile prototype.

## Remote Windows playtests

**On Windows**, close the old game and wait for Dropbox to finish syncing `ww-builds`. Open `BUILD.txt` to check the revision and UTC build time. Run `Wiener Wizard.exe` directly with `wizard_steam.dll` and `steam_api64.dll` beside it. For a separate copy, extract all of `Wiener-Wizard-Windows.zip` into a fresh folder. Use the same build for everyone in a co-op test.

**On the development Mac**, publish from the repository root with one command.

```sh
python3 tools/ship.py
```

The command rebuilds the normal Steam extension, runs the game and network checks, exports the Windows x64 release into a clean temporary directory, refreshes the local Windows build and copies the playable files and ZIP to `~/Dropbox/ww-builds/`. It replaces only the named files, writes `BUILD.txt` last and verifies SHA-256 hashes locally. Dropbox handles syncing to other devices. Uncommitted work is included and marked in the build record.

These builds record each run into a `runs` folder beside the game. Read the latest one with `python3 tools/ww.py runs`. See [run recordings](wiener-wizard-3d/RUN_LOG.md).

On a new Mac, install Python 3.9+, rustup, Xcode command line tools and MinGW-w64. Run `python3 tools/setup_godot.py --templates` to install the editor and matching desktop release templates. From the `steam/` directory run `rustup target add aarch64-apple-darwin x86_64-apple-darwin x86_64-pc-windows-gnu`. See [Steam setup](steam/README.md) for details.

Use `--dest artifacts/ship-preview` to exercise the workflow locally, or set `WW_SHIP_DIR` to a different synced playtest folder. The command stops if the default Dropbox root is missing.

## Play together

Use the same build on all devices. Unzip the entire package so the Steam libraries stay with the game.

1. Sign in to Steam on each computer. Choose **Co-op → Host co-op**, optionally set a room password, then choose **Create Steam party**.
2. Use **Copy code** to share the 13-character code with up to three friends. They select **Co-op → Join co-op**, paste or type the code and choose **Connect**. Share any password separately. **Invite friends** also works when the Steam overlay is available.
3. On the party screen each wizard stands on one of four circles, with their name and whether they are ready. Use **Change wizard** to switch. Each player can bring any wizard they have unlocked, even if their teammates haven’t earned that wizard yet. The host chooses **Start run**, or **Start anyway** if someone is not ready.
4. After a win or a loss the host chooses **Back to party**. Everyone returns to the same room, with the same code, for another run. The host can also do this from the pause menu to abandon a run.

Friends can join at any time if a seat is open. The pause menu shows the code again. The party ends when the host leaves, and a new one gets a new code.

This development build uses Steam test App ID 480. For playtests, have everyone launch Wiener Wizard first and use the code. See [Steam setup and testing](steam/README.md) for the native build and invite limitations.

**Without Steam**, choose **Co-op → Host co-op → Host on LAN** for immediate play. On a trusted local network, enter the displayed IPv4 address in **Join co-op**. Use `127.0.0.1` for additional instances on the same computer. LAN uses UDP 28462 and has no password.

The host runs the simulation. Leaving as host ends the session. Pausing or gaining a level stops combat for the squad. Collect XP as a team and choose upgrades individually. Chest reveals and High-Striker picks are personal in co-op. Stand within four metres of a downed teammate for about 2.5 seconds to revive them.

## Wizards & badges

Choose Frank with Pretzel Bite or The Brat with Expired Kraut from the start. Frank is selected by default. Earn badges to unlock the other 35 wizards. Your spell pool starts with 12 active spells. Choose **Start Run** to select a character and Heat, or **Quick Play** to use your selection. **Grimoire** shows lifetime badges and lets you toggle unlocked spells. Spend tokens on permanent upgrades under **Power Ups**. Keep at least 12 spells active. Each wizard has a unique starter. It is always equipped, even if you have yet to unlock it for other wizards or have disabled it in the Grimoire. New unlocks take effect next run.

The picker has 37 wizards across three pages. Use the arrows or Page Up and Page Down to browse. Each card shows the starting spell and passive gains per level. Existing badges count immediately. The five mobile wizards keep their original perks.

Raw Dog also leaves a short trail of water while moving on the ground. Shock Mustard can electrify those drops. Each has a half-metre radius and dries up in 1.2 seconds.

Every squad level automatically grants each wizard their own bonuses before card selection. These stack additively with items and tomes for the current run. For example, Frank gains 1.5% damage per level, for a total of 15% at level 10. Joining mid-run grants all levels already earned. Rerolling, picking cards and opening chests never grant extra levels.

| Wizard | Requirement | Starting spell | Per level |
|---|---|---|---|
| Frank | Available immediately | Pretzel Bite | +1.5% damage |
| The Brat | Available immediately | Expired Kraut | +2% poison power, +1% pool depth |
| Hot Dog | 500 kills by fire | Chili Blast | +0.25 burn damage, +0.75% damage |
| Chilly Dog | 150 kills with ice | Snow Cone | +1% spell size, +0.75% cast speed |
| Raw Dog | Cover 4 m² of ground with water at once | Shock Mustard | +0.25 shock damage, +0.25% move speed |
| Corndog | Kill 300 enemies | Shish Kebab | +1 max HP, +0.75% damage |
| Foot Long | Travel 12 km | Roller Grill | +0.5% move speed |
| Texas Tommy | Boil away 10 m² of water | Nacho Pump | +1% spell size, +0.25 burn damage |
| Danger Dog | Kill 200 enemies with the Chili Blast | Chili Bomb | +1% spell size, +0.5% crit chance |
| Pylsur | Kill 80 enemies with Cleave, Chill Cleave, Blood Cleave, or Flame Cleave | Chill Cleave | +1 max HP, +1% spell size |
| Sled Dog | Travel 4 km | Icicle | +0.25% move speed, +0.75% cast speed |
| Hipster | Stand still for a total of 3 minutes | Double Shot | +1.5% cast speed |
| KC | Kill your first enemy | Tenderizer | +0.75% damage, +1% spell size |
| Coney | Earn 5000 tickets over a lifetime | Condiment Cart | +2% duration, +0.75% cast speed |
| Lil’ Smokie | Survive 4 min 30 s | Fire Familiar | +2% duration, +0.25% move speed |
| Detroit | Kill 100 enemies with the Condiment Cart | Chili Pot | +2% duration, +0.25 burn damage |
| The Michigan | Kill 80 enemies with Condiment Cart or Chili Pot | Ice Box | +2% duration, +1% spell size |
| Sonoran | Kill 100 enemies with Chili Blast | Jalapeño Popper | +0.75% cast speed, +0.25 burn damage |
| Dodger Dog | Kill 250 enemies with the Pretzel Bite | Pinball Pretzel | +0.5% crit chance, +0.25% move speed |
| K-Dog | Kill 150 enemies with Condiment Cart | Chili Beam | +0.75% cast speed, +0.75% damage |
| Ina Pickle | Kill 80 enemies with a bounce | Brine Ball | +2% spell size |
| The Big Kielbowski | Take 300 hits | Gutter Ball | +0.75% damage, +0.5% crit chance |
| The Wurst | Kill 1,200 enemies | Blood Price | +1 max HP, +0.5 HP per 10s |
| Ash Ketchup | Kill 150 enemies with the Chili Blast | Shock Familiar | +2% duration, +0.25 shock damage |
| Barbie Q | Kill 320 enemies with a cleave | Flame Cleave | +0.25 burn damage, +0.25% move speed |
| Anne Chovie | Bring down a boss | Ice Bomb | +1% spell size, +0.25% move speed |
| The Dogfather | Soak 30,000 m² of ground in blood | Meat Grinder | +2% duration, +0.75% damage |
| Old Dog | Start ten runs | Rot Familiar | +0.5 HP per 10s, +2% poison power |
| Top Dog | Defeat The Cook | Shock Strike | +1% crit chance |
| Paul Bunyan | Kill 160 enemies with Cleave, Chill Cleave, Blood Cleave, or Flame Cleave | Blood Cleave | +2 max HP |
| Sir Linksalot | Kill 120 enemies with the Pretzel Bite | Pretzel Pierce | +1 max HP, +0.75% cast speed |
| Bun DMC | 250 kills by lightning and shock | Shock Spear | +0.25 shock damage, +0.75% cast speed |
| Attila the Bun | Kill 100 enemies with the Blood Sausage | Cleave | +0.25% move speed, +0.75% damage |
| Chili con Carnage | Kill 120 enemies with the Expired Kraut | Extra Chili | +0.5% crit chance, +0.25 burn damage |
| Frank N. Furter | Kill 160 enemies with Chili Beam | Shock Bomb | +0.25 shock damage, +1% spell size |
| Moldy Wizard | Kill 200 enemies with the Expired Kraut | The Stink | +2% poison power, +1% spell size |
| Jerky Jerome | Survive 3 min 30 s | Hot Streak | +0.5% crit chance, +0.75% cast speed |

Finish a run to earn tokens. A first clear awards 100 extra tokens and opens the next Heat level. Select a pepper on the wizard screen to change difficulty. The host chooses Heat. Endless play continues the winning run without a second payout.

Progress saves locally in `user://progress.cfg`. Co-op shares kills, environmental deeds and pickups. Each player keeps their own character, prizes, movement and hits. The host checks selections against the profile reported at join and handles combat and rewards. Local saves are trusted. Use the same build on all peers.

### Debug loadout

Start a **solo** run, press **Esc** or **Start** on a controller, then choose **Debug loadout**. The menu is available in Windows releases (including Dropbox builds), the editor, debug builds and exports tagged `internal`.

Changes apply immediately to the paused wizard. The first edit stops further badge progress, records and payouts for that run. Starting a new run restores normal play.

- **Spells** sets any spell to tier 1–5, including locked spells. Use 0 to remove it. You can exceed six spells. Cycle through the pages beside **Loadout** on the pause screen to assign aim buttons.
- **Master spells** adds or removes each fusion at fixed power without needing or consuming its ingredients.
- **Items** adjusts each chest item stack from 0 to 9. The debug-only Tip Jar stack adds one ticket per elite on top of your permanent rank.
- **Tomes** raises or lowers a book by one rank. Rank zero frees a slot. Try Snow Cone and Pretzel Bite, then add Chain Reaction III and Family Size III to see how far the shards travel.

Use the mouse wheel, Page Up / Page Down or the controller bumpers to change pages. Escape or B returns to pause.

**Settings → Debug → Reset unlock progress** clears this profile’s badges, wizard and spell unlocks, and Heat levels after confirmation. You return to Frank, The Brat, the 12 starting spells and Mild difficulty. Tokens, purchased power-ups, wizard records and display settings stay intact.

## Display settings

**Settings** has fullscreen, window size, 3D resolution, VSync, and music volume. Choices save in `user://display.cfg`.

- **Window size** steps through common sizes that fit your screen, then **Maximized**. You can also resize or maximize the window yourself.
- **3D resolution** defaults to **Native**, which draws every pixel of the window at any size. Choose **1440p**, **1080p** or **720p** to draw fewer pixels on a slower GPU. **Retro** draws about 450 lines in chunky square pixels. The HUD stays sharp in every mode.

## First run

Move with **WASD** and turn the camera with the mouse. Spells cast automatically at the nearest enemy. Switch up to two of your six spells to aimed in the pause menu, then hold the **left** or **right mouse button** to fire them at the crosshair. Aimed spells keep the same power and cooldown. Pick up XP to earn tickets and level up. Each level pauses the run while everyone picks one of three cards with **1–3**, a click, or the D-pad and A. Press **R** or **Y** to reroll your cards. Each wizard has five rerolls a run, costing 5, 10, 15, 20 and 25 of their own tickets before discounts. When the 20-second timer runs out, you get an owned spell upgrade, an owned tome rank or an instant bonus, in that order. Play resumes after a one second countdown, and nobody can be hurt for a second after that.

Grunts arrive in groups with reinforcements farther out. Each group shares a limited number of XP drops. The first grunts you kill in the group drop XP, including reinforcements. Every kill counts toward unlocks. Lifesteal rolls when an enemy drops XP.

### Building a loadout

Each wizard has **six spell slots and four tome slots**. Choose new spells, upgrade them to tier 5 or [fuse a compatible pair](#master-spells) to free a slot.

A new tome stays with you for this run. Its next rank comes back in a future hand. At four books you can still raise them to rank 5. Chest items stack separately. See the [spellbook and tome rules](wiener-wizard-3d/combat/SPELL_ROSTER.md).

Try **Hotdog Water + Shock Mustard**. Soak several groups, then hit one with lightning. **Chain Reaction** lets the strike jump to another wet group. **Family Size** widens pools and increases the gap each spark can cross. The same books carry fire across oil or shards between frozen packs. A teammate can lay the trail.

Follow the **Loot** marker to find chests. Press **E** (**X** on a controller) to open one. The base price starts at 12 tickets and rises by half with each chest you open. On Hot or higher, chests cost 25% more before your Coupon Book discount. Discounted prices round down to whole tickets. Teal Prize Chests give you an item suited to your current loadout. Gold chests grant a unique power to the squad for the rest of the run. If the squad already has that power, the opener gets a rare item.

Every boss, and the last elite of a Rush Bell horde, drops a **free Gold Chest** where it falls. Each wizard can open it once for their own rare item. It costs no tickets and does not raise the price of your next chest. Look for the **Free** marker or the yellow square on the minimap. Chests you leave behind are gone when the squad takes the gate.

### Permanent power-ups

Spend tokens on **Power Ups** between runs. Your existing purchases carry over. Each of these effects stacks up to five ranks.

| Power-up | Effect per rank |
|---|---|
| Tip Jar | Gain 1 ticket whenever anyone in the squad defeats a skull-marked Rush Bell elite |
| Coupon Book | Pay 5% less for Prize and Gold Chests |
| Regulars | Pay 1 fewer ticket per reroll. At rank five your first reroll is free and still counts toward the five per run |
| Good Scraps | Add 5 percentage points to the chance of a second, different item from a Prize or Gold Chest. Only the opener gets the bonus, even when the main reward is a squad power |
| Warm Bun | Recover 2% of maximum health per level gained while alive |

### Stages and objectives

A run has three stages, each in a new fairground. Find the **Last Call Bell** and ring it whenever you feel ready. Beat the boss and a gate opens in its place. Stay and loot, or take the gate and bring the whole squad with you. Levels, spells, items, powers, tickets and prices carry over. Clear stage three to win, then play on in overtime.

| Stage clock | Event |
|---|---|
| 3:00 and 8:00 | Bill crashes the party. He drops tickets and a free Gold Chest |
| 4:00 and 7:00 | A 30 second swarm |
| 10:00 | Last Call. Enemies pour in and toughen quickly until you leave |

Enemies have 1×, 1.5× and 2.25× health and deal 1×, 1.25× and 1.5× damage in stages one to three. XP and tickets are worth 1×, 2× and 3×. Stage one ends with The Cook, stage two with a Cook and Bill, stage three with two Cooks.

| Objective | Per stage | What it does |
|---|---|---|
| High-Striker | up to 10 | Stand close to charge it. Each charger chooses from three cards. Gold grants two tome ranks. An unused second rank gives +6% spell power |
| Rush Bell | up to 5 | Calls a tough horde, each marked with a skull. Clear it and the last one drops a free Gold Chest |
| Sizzle Press | up to 3 | Requires two different items. Pick one to duplicate and lose one random copy of another item. One trade per press, no tickets |
| Ghost Pepper | up to 4 | For the rest of the run, 8% more enemy health, 4% more damage, 5% faster spawns and 10% more tickets |
| Double Order | up to 2 | Adds a Cook to this stage's boss fight, who drops a free Gold Chest too |

The minimap uses an overhead view of the current fairground. It turns with your camera and shows 140 metres around you. The cream arrow is you. Mint squares mark chests, purple dots mark shrines, red dots mark Rush Bells, orange dots mark Sizzle Presses, pink dots mark Ghost Peppers and cream dots mark Double Orders. A plus marks a downed teammate.

When any living wizard gets within 42 metres of the **Last Call Bell**, everyone sees a skull and their own distance to the bell. When the bell is off the map, a gold pointer on the rim shows which way to go. Wizards who join later see it too. When The Cook arrives, follow the boss marker instead.

Dash with **Shift**, tap **Space** twice for a double jump, and hold **C** or **Ctrl** to slide. Use a dash to dodge, then slide downhill to build speed. Hop as you land to carry that speed along the next stretch. At 32 m/s or faster you can push through crowds, but bosses still block you. At lower speeds, skirt the crowd, jump over grunts or clear a lane with spells before you hit the front row. See [full controls including gamepad](wiener-wizard-3d/actors/CONTROLS.md).

| Cast | Result |
|---|---|
| Fryer Grease → Chili Blast | Light the slick. Fire creeps through every linked puddle and burns greasy enemies twice as hot |
| Squeeze Bottle → Chili Blast | Syrup slows a crowd to a crawl, then burns too, slower and cooler than grease |
| Hotdog Water → Shock Mustard | Current runs through every linked puddle, roots enemies and hits three times as hard while they are soaked |
| Hotdog Water on fire | Puts it out. Soaked enemies steam dry before they catch, and fire boils water away |
| Hotdog Water → Snow Cone | Water turns to ice, and soaked enemies stay cold longer |
| Snow Cone → Pretzel Bite | Shatter frozen enemies. Chilled ones take double damage. Encased ones take triple and throw shards into the crowd |
| Expired Kraut | Acid that corrodes and soaks enemies, eats other liquids and gives off poison. It conducts Shock Mustard, which makes it fume faster |
| Nacho Pump | Molten cheese. It lights grease on contact and burns straight through a soaking. Water, acid and snow set it |
| Chili Blast igniting nearby grease | Launch yourself and nearby allies without friendly damage. An aimed Chili Blast launches you without grease too |

**Shock Mustard** casts instant chain lightning. It starts at the nearest enemy within 27 metres unless a targeting item changes its priority. When aimed, it starts at the enemy under the crosshair and waits if there is none. It strikes up to six different enemies, jumping up to eight metres to the nearest fresh target each time. Each jump keeps 80% of the previous link’s base damage, down to a 35% minimum. Dry enemies conduct too. Each strike also sends a charge into the ground.

### Tiers

Two matching spells merge into a higher tier. Tier 2 melee swings cover both flanks and tier 3 Chili Blasts hit a wider area. Tier 5 changes how a spell works. For example, Hotdog Water floods the area, Fryer Grease keeps seeping, Shock Mustard strikes 14 enemies, Snow Cone and Ice Strike leave a sheet of ice, Pinball Pretzel hits up to 24 times and Blood Price is free while you are badly hurt.

Some spells carry the ground with them. Condiment Cart squirts whatever puddle it stands in, Croissant trails it, and Meat Grinder drinks it up and flings it around. If the grinder crosses fire, everything it catches burns. Busted Keg keeps flowing after it lands.

### Master spells

Fusing two tier 5 spells frees a slot and replaces both with one bigger effect.

- **Triple Fried** pours grease and lights it. **Shatter Platter** freezes a crowd solid and smashes it. If either kills something, it jumps to the next crowd, up to three bursts.
- **Mustard Monsoon** floods a crowd and electrifies it, then always splits into two more along a live stream of brine.
- **Frankensausage** drops a giant grinder that pulls enemies in and turns fresh blood into biting sausages.
- **Rotten Candy** bounces through a crowd and coats it. Coated enemies pop into smaller candies when they die.
- **Dijon Dynamo** sends out three rings that trade lightning, burst and send smaller rings onward.

### Enemies

- **Spitters** leave a little acid where their shot lands, and a hit corrodes you for a moment.
- **Bill** lunges when you are more than 15 metres away. Up close he raises a sheet of flame behind him that rolls over the arena. Stand in a gap or jump it. It sets you alight if it hits.
- **The Cook** keeps his distance and throws five spatulas. He leaps at anyone far away, and sometimes at closer range. A ring marks where he will land, so move out of it or jump.

Ice can hold a boss for at most 0.4 seconds out of every second.

### Ground

Splashes land as several small puddles. Puddles that touch are linked, and a charge jumps from one to the next, losing a little strength each time. Aim Shock Mustard at open water to set it off with nobody standing there. Enemies killed while shocked discharge into whatever they fall in. Pouring on the same spot makes a puddle last longer, and different liquids thin or displace each other.

Burning enemies light any fuel they walk through and pass the fire on when they die. Bill's sheet of flame lights fuel everywhere except its gaps.

You and your squad can run through your own spell combinations unharmed. Friendly grease won't oil you, and friendly fire, lightning, acid, fumes and molten cheese won't hurt you. Watch for enemy spit, its acid and fumes, and fires started by Bill's flame wall. Jump over those hazards or use water to put yourself out. Icons above your health bar show active effects.

Flames, blue running water and green acid blisters show who's burning, soaked or corroded. Look for amber grease, yellow lightning and pink gum on enemies. Frost whitens a chilled enemy, and a frozen one stands in a block of ice that breaks into pieces when you shatter it.

Bodies leave blood. It conducts poorly, burns briefly, dissolves in other liquids and feeds Blood Sausage. Corroded enemies pass their corrosion on when they die. Blood and fumes give up their space first when the ground is crowded.

Cold slows enemies to a crawl. Keep them cold for about three seconds, less on ice, and they freeze solid for two and a half. Bosses break out four times sooner. Only heavy hits shatter: Pretzel Bite and Pierce, Pinball Pretzel, Croissant, Onion Rings, Tenderizer, Snap Trap, Shish Kebab, Cleave and Chill Cleave. Fire thaws.

Ice stops current and carries you: you keep your speed, slide further and steer less. Fire melts it, and it thaws back into water by itself. Frosted grease and syrup will not light for a few seconds. Bosses lose at most 2% of their health a second to ground and status damage.

Teammates can complete each other's combinations.

The fairground spans 500 metres of flat ground, raised platforms, rounded ramps and long curved runs. Four stands surround the plaza: the Big Top at 24 metres, the Big Wheel at 20, and the Coaster and Helter Skelter at 15. Step on a high striker plate beside the plaza to be thrown onto a stand, then hold slide and ride back down. Banked chutes join every stand to the next, dipping to the ground halfway so you can cut in or out. Others run from the stands to the outer ring road, which has hills and jump ramps to ride in either direction. A slide loses less speed going up than it gains coming down, so a good line never has to stop. Painted surf ridges are too steep to walk: hold slide and steer up the face to stay on. One winds off the Big Top and one off the Big Wheel. Star pads give a quick lift anywhere else. Three stands hold a chest that grants the entire squad a new ability for the rest of that run. Twin Twists adds a second projectile or a second chain to unstruck enemies, Soda Pop gives you a third jump, and Flash Fry makes dashes leave burning grease.

## Development

Read [AGENTS.md](AGENTS.md) for the iteration loop and [Performance checks](benchmarks/README.md) for device profiles and failure thresholds. Run these commands from the repository root with Python 3.9+.

```sh
# First checkout only, if Godot 4.8 is missing
python3 tools/setup_godot.py

# Optional for solo and LAN. Required for Steam co-op.
python3 tools/build_steam.py

python3 tools/ww.py check
python3 tools/ww.py bench
python3 tools/ww.py bench --profile 1080p
```

Each benchmark saves a Markdown summary, raw samples, device details and a JSON report in `artifacts/`. Add `--baseline path/to/report.json` to check for regressions on matching hardware. See [local reference measurements](benchmarks/baselines/m5-ultra/README.md). The [CI workflow](.github/workflows/game.yml) runs headless checks on Linux, Windows and macOS.

The game uses Godot 4.8 and GDScript. From a fresh checkout, open the project once in Godot to import assets or run `godot --headless --import` inside `wiener-wizard-3d`. Run `python3 tools/setup_godot.py --templates` before exporting. Export presets reference the matching official release templates in `.tools/godot-4.8/templates` at repository root. See the [development log](wiener-wizard-3d/DEVLOG.md) for verification and limitations.

### Midway UI

[Midway](wiener-wizard-3d/ui/midway.gd) draws shared controls for the title screen, menus and HUD. It extends [Ink](wiener-wizard-3d/ui/ink.gd), which handles text, textures and drawing primitives. [Board](wiener-wizard-3d/ui/board.gd) assembles screens and supplies game values. Keep input and focus in [Interface](wiener-wizard-3d/ui/interface.gd).

To preview components without starting a run, set `GODOT` to the Godot 4.8 executable and run this from the repository root with a display available.

```sh
mkdir -p artifacts
"$GODOT" --path wiener-wizard-3d --script tests/midway_preview.gd -- "$PWD/artifacts/midway.png"
```

Use logical board coordinates in `_draw()`. For a new interactive control, register its rectangle in Board and pass the current focus and press states to `action_button`. For a resource with a numeric readout, use `gauge` with a normalized fill ratio. HUD plates use a fixed dark backing for contrast over the park. Menus and overlays follow the player's dark mode setting.
