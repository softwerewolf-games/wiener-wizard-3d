# Six spells, four tomes, one chain reaction

Overnight implementation brief for the Godot game · December 26–27, 2026

**Build for this moment.** Wyatt fires a Pretzel Bite into a frozen group. The front row bursts into shards. A beat later the next frozen group breaks, then the group on the opposite side of the screen. Rewind that fight and remove the ice. The pretzel still earns a splash on a kill, but the crowd no longer erupts. The player should be able to explain why.

The six weapon slots, four dedicated per-wizard tome slots, recurring upgrades and visible interactions across spells are the design commitments. Names, numbers, offer frequencies and limits below are starting values for the playtest. Tune them with evidence. Aim for a playable run with the first big reaction possible **before** a tier 5 fusion.

## What changes a run

| Where | Decision | Payoff |
|---|---|---|
| Level | Take a spell, improve one, fuse, or take a tome | Spells set up and finish combinations. Each tome improves a whole class of actions across the loadout. |
| High-Striker | Choose from three tome cards | Pursue an upgrade without giving up a spell pick. Gold grants two ranks. |
| Prize chest | Receive a useful item immediately | A surprise that fits the build. No slot, extra choice screen or forced commitment. |
| Rush Bell, Bill, boss, duplicate gold power | Roll a rare item for each eligible recipient | A stronger reward, including broad offensive options for a brand-new wizard. Preserve first-time squad powers. |

The useful idea in [Megabonk's tome upgrades](https://steamcommunity.com/sharedfiles/filedetails/?id=3576905235) is that a stat you choose can keep improving as your weapons change. Here, the most exciting stats should change **where a spell goes next**. Let chests accent a combination the player can already make with level picks alone.

### Where the current deals miss

At revision `7f9e987`, [the card art already says TOME](../ui/board.gd), but [the dealer](build.gd) samples independent stats. No record of choosing a tome guides future upgrades. With two available spell cards, the one stat card has a **16.5%** chance to give Damage, AttackSpeed or CritChance. The calculation is `0.45 × 2/17 + 0.37 × 3/19 + 0.18 × 3/10`.

For solo Wyatt with only Pretzel Bite, none of the six keyed items match. Each still weighs 6, the other 21 weigh 24 each. Sharp Cheddar, Free Coffee and Perfect Sear get **72/540 = 13.3%** of normal rolls together. The rare price cutoff removes the first two and leaves **24/324 = 7.4%**. This measures three broadly offensive effects. A defensive or utility roll can also be excellent. It is not a measured player dissatisfaction rate.

Work on the live `level_choices`, `boon_choices`, `apply_choice`, `roll_item` and `receive` paths. [The host](../main.gd) deals three cards and [prizes](../arena/prizes.gd) grant a personal chest before showing it. Some older docs and wave shop functions describe a different loop. Tip Jar depends on `settle_wave`, which has no live caller here.

## The first eight tomes

Taking a new book occupies one of four spots for this run. Another copy raises its rank in place, to five. All four spots start available. Show the actual change on each card, including units, a short example from this loadout and how many slots remain. A rank 1 pick must be useful right away.

| Tome | Starting rule | What the player sees |
|---|---|---|
| **Family Size** | +8% reach per rank, additive | Wider blasts and pours, broader melee, longer jumps, bigger shatters. Separate groups and puddles come within reach. |
| **Chain Reaction** | A direct kill splashes nearby. A spell combo also jumps to 1, 1, 2, 2, 3 fresh groups by rank. Increase jump range each rank, starting at 8 m, +1 m per rank after the first. | A thrown spark, a running flame or a fan of shards crosses gaps. A combo can start the chain before anyone dies. |
| **Double Dip** | Direct spell hits within 2 s of the previous direct hit on that target gain +4% per rank. Double that bonus when the spell changes. | One weapon benefits on repeat hits. Alternating a fast attack and a heavy one hits harder. |
| **Quick Service** | +7% cast speed per rank | More chances to hit while a setup is still active. Respect cooldown floors. |
| **Extra Kick** | +8% spell power per rank | Stronger hits and power-scaled reactions. |
| **Bullseye** | +5 percentage points of crit chance per rank | More double-power casts. Respect the effective cap. |
| **Roller Skates** | +5% run speed per rank | Cover more ground with moving spells and escape the mob. |
| **Thick Bun** | +12 max HP per rank and restore the increase to a living wizard | More room to play close to a pack. Never revive someone through a card. |

Use the existing icons and stat plumbing where they match. Keep tome IDs and ranks separate from aggregate stats, chest loot and school sets. A +8% item cannot fill a slot or advance a tome. Preserve other bonuses through changes, stage gates and debug edits. Clear the books and transient effects on a new run. No permanent unlocks, replacement UI or save migration needed.

### Make the reactions different

| Setup → finisher | What Chain Reaction carries | Why Family Size matters |
|---|---|---|
| Fryer Grease → Chili Blast | The next flash lights a separate patch of prepared fuel. A line of fire fans out from there. | Larger pours connect lanes. Longer jumps can cross a dry gap. |
| Hotdog Water → Shock Mustard | A fork strikes a fresh soaked group and charges the pool under it. | Larger pools catch more feet. Arcs can cross to another group. |
| Snow Cone → Pretzel Bite or another heavy hit | Shards fly to a fresh chilled group and shatter it. | Wider cold catches a back row and a larger shard burst breaks it. |
| Cleave → Pretzel Bite, no elements | Double Dip rewards alternating hits. A kill still splashes and can clip the next row. | Wider swings and splash cover more bodies. |

Preserve oil, water, cold and their counters. A chain must earn its long jumps through real prepared targets, including a teammate's setup. Favor an eligible fresh cluster over the nearest unprepared enemy. Stop when none remain. A small, distinct launch, flight and impact spaced about 0.15 s apart should let the eye follow the screen-wide payoff. Avoid covering enemy telegraphs or filling the HUD with text. A player should see the route even with damage numbers hidden.

**A concrete test from the design sketch.** Place three prepared groups with eligible landing points 9 m and 11 m apart. At rank III, Chain Reaction allows two jumps of 10 m each. The first connects and the second falls short. Family Size III multiplies the jump distance by 1.24, making both possible. The opening attack hits one group. Size alone hits more enemies in that group, Chain alone reaches two groups and both together reach three. Space actual targets to avoid an ordinary arc or connected puddles solving the test. Use natural enemy packs as a second check. If these distances need tuning, preserve the visible interaction.

For the first pass, use a reduced-power burst at each destination, about 50% of the triggering hit with falloff. Keep the initial cast and real environmental interactions intact. Each combo starts at most one sequence per caster per 0.4 s. Prioritize a natural combo over a generic kill in the same cast. Limit jumps, skip visited targets and regions, and treat additional bursts as ineligible to start another sequence. Respect boss damage and control limits, kill and XP attribution, and friendly safety. Track the **finishing wizard's** tomes. Never copy their stats to the squad.

Implement at shared cast, impact and damage sites in [director](director.gd), [arsenal](arsenal.gd), [ground](ground.gd) and [fusion](fusion.gd). Use the existing spatial queries, delayed fusion patterns and visual events. Apply a radius multiplier once to the actual footprint and matching visual. Keep puddle indexing valid. Cover direct shots, areas, melee, chains, persistent attacks and masters. Give narrow attacks a meaningful reach or hit-width benefit. Audit the 61 spells and six masters for exceptions, including automatic and aimed ownership. Existing `BlastRadius` alone misses many paths. Attribute direct hits correctly for Double Dip, including changes of spell across players. Exclude damage ticks, self-damage and bonus bursts. No new per-frame scans of every spell against every enemy.

## Deal toward a build

1. **Three distinct cards.** Keep a legal fusion visible, an owned spell upgrade when possible and at least one useful tome while one is available. With no fusion and a free spell slot, leave room for discovery. Keep six normal weapon slots, two aim buttons, tier rules, current school sets, press upgrades and fusion slot recovery.
2. **Help the player find a partner.** Within the first two ordinary new-spell opportunities, show an unlocked, enabled complement to a held starter if available. For example, offer Snow Cone for Pretzel Bite. Use a small symmetric table of real interactions, including more than fusion recipes. Return to variety after showing the partner. Avoid forcing one route every run.
3. **Let the choice recur.** Show one of Family Size or Chain Reaction in the first two ordinary hands. After taking a new tome, offer its next rank within two fresh level deals if still legal. Alternate discoveries with upgrades while slots remain, rotating among owned books. Once full, only offer ranks of those four. A reroll is a replacement hand, not a new level. Skip duplicates, capped values, inactive effects and last-hand repeats where possible.
4. **Use shrines for control.** Mix at least one owned and one new tome whenever both are legal. Golden +2 stops at five. Clearly show any clipped gain and compensate a spare rank with a small immediate bonus. Fill exhausted hands with clearly labeled instant rewards, e.g. power, max HP or regeneration, separate from books. Avoid a fifth book, dead ends and unbounded rejection loops. Never charge for an identical reroll. Keep the existing costs, count and timer. Timeout prefers an owned spell upgrade, then an owned rank, then a safe instant bonus. Never auto-fill a slot or consume fusion ingredients.
5. **Keep chest surprises.** Give each rolled item a useful effect today. Use explicit rarity and eligibility independent of old shop price. Include power, haste, crit, survivability and movement across regular and rare rewards. Keep flavorful extras where the actual attack can use them. For example, Greasy Chili adds power and lets Chili Blast lay oil, Electric Pickle adds cast speed and rewards striking a charged enemy. Require working triggers for specialty drops. A second copy of a one-time targeting rule does nothing, so exclude it or give a meaningful stacking effect. Retire inactive rewards from live rolls, including wave interest. Preserve stable item IDs, art and debug access. Test the rare fallback with no matching specialty. Keep chest prices, who receives the roll, existing 3D reveal and gold squad powers.

## Overnight sequence

1. **Measure first.** Read root [AGENTS.md](../../AGENTS.md) and [benchmark instructions](../../benchmarks/README.md). Check the branch and status. Preserve other work. Record the starting revision, hardware, three CPU trials and a matching rendered baseline when a display is available. Use fresh paths. Capture at least one baseline reaction and starter offer sample. Use the same scenarios after editing.
2. **Play the smallest complete loop.** Build the catalog, rank state, deterministic dealer and host application. Connect Family Size and Chain Reaction to the three elemental pairings early. Finish the other books and chest pool. Keep six weapons independently usable with all four tomes.
3. **Show and sync it.** Update [board](../ui/board.gd) for a four-book strip, ranks, new vs upgrade, next values and one relevant combo hint. Keep ordinary items visually separate. Verify controller, mouse and keyboard on a crowded loadout. Replicate compact ranked IDs from the host to clients, including late join. Preserve 60 Hz simulation and 15 Hz replication. Exercise both snapshot directions, stale picks, interrupted shrines, personal rerolls and reconnects. Update the relevant player instructions.
4. **Prove the payoff and tune.** Extend [combat](test_combat.gd), [integration](../tests/integration.gd) and [UI](../ui/check.gd) checks. Extend [reaction captures](../tests/reactions.gd) or an equivalent fixture. Stress the actual proc-heavy build separately, since the stock benchmark disables leveling. Run full checks and paired benchmarks. Investigate red gates without changing budgets, workload or tracked baselines.

From the repository root, use a unique run directory. Run the rendered pair on the same visible display where available.

```sh
git status --short
run="artifacts/tomes-$(date +%Y%m%d-%H%M%S)"
python3 tools/ww.py bench --out "$run/before"
python3 tools/ww.py bench --profile 800p --out "$run/render-before"
# Implement, test and capture the new loop here.
python3 tools/ww.py check --network --out "$run/check"
python3 tools/ww.py bench --baseline "$run/before/report.json" --out "$run/after"
python3 tools/ww.py bench --profile 800p --baseline "$run/render-before/report.json" --out "$run/render-after"
```

### Morning acceptance

- **Draft quality.** Run fixed-seed deals through production code across all five starters, partner pairs, mixed builds, six filled weapons, four filled and capped tomes, and exhausted offers. Sample at least 1,000 seeds overall. Report first partner and repeat timing, unusable drops, and ordinary vs rare useful offense rates with a precise definition. Aim for zero unusable rewards. Verify the same seed reproduces the same choices.
- **Visible synergy.** In identical spaced crowds, compare no books, Size alone, Chain alone and both together for fire, lightning and shatter. Record unique enemies hurt, farthest hit from the initial impact, groups reached and elapsed time. Give the combined build a reachable third group that neither single book reaches, across a wide part of the player camera. Show the effect before tier 5. Include a dry or unprimed control and a two-player setup. Confirm the chain terminates and bosses remain playable. Capture paired frames from the gameplay camera where possible.
- **Handoff.** Leave reviewable local changes, run instructions, a recommended playtest route, screenshots where possible, checks and unresolved issues. Report device, CPU and rendered p95 before/after, trial spread, squad packet size, red gates, missing coverage and artifact paths. No publishing or Dropbox build. Keep any design tuning decisions visible in the report.
