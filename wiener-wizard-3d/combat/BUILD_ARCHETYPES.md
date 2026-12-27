# Six builds and the first three tomes

Design spec, December 27, 2026. Follows [the itemization plan](ITEMIZATION_PLAN.md). Slice 1 is built: Roller Skates, Extra Staff and Loyalty Card. Slices 2 and 3 are not. All numbers are starting values for a playtest.

## Target builds

| Build | Fantasy | Spells | Engine tome | Status |
|---|---|---|---|---|
| Kitchen Fire | One hit clears the screen | Grease + Chili, Water + Mustard, Snow Cone + Pretzel | Chain Reaction | Works today |
| Drive-Thru | Damage from surfing | Roller Grill, Squeeze Bottle, cleaves, auras | Roller Skates, reworked | Built |
| Full Staff | A crowd of allies | Familiars, Beefcake, Blood Sausage, deployables | Extra Staff, new | Built |
| Free Samples | Hits set off more spells | Pinball Pretzel, Extra Chili, Jalapeño Popper, beams | Loyalty Card, new | Built |
| Food Poisoning | Infect everything and walk away | Kraut, The Stink, Rot Bomb, Chili Beam, The Vat | Leftovers, new | Slice 2 |
| Blood Buffet | Stand in the pack | Meat Sweats, Blood Cleave, Blood Price, Backsplash | Thick Bun, reworked, and Gravy Boat, new | Slice 3 |

Shared payoffs come with slice 2: **The Works** (damage per different status on a target) and Bullseye critting past 100%.

## Rules for every engine tome

1. Rank 1 changes how the wizard plays. Later ranks scale it.
2. It serves at least two builds.
3. The player can see it working with damage numbers hidden.
4. A triggered effect never triggers its own kind again.

## Pacing target

Estimated from the spawn director and `need()`, ignoring bosses, Rush Bells and overtime:

| XP collected | Level at 3 min | 10 min | 20 min | 30 min |
|---|---|---|---|---|
| 40% | 5 | 15 | 30 | 40 |
| 70% | 7 | 19 | 37 | 50 |

Bill arrives at 3 minutes. **The engine tome should be held by then, and rank 3 by the end of stage one.** Four full tomes take 20 picks before shrines, so a run can finish its tomes and still level spells. Replace this estimate with levels logged from real runs.

## Roller Skates: your speed is spell power

**Problem before this change.** Only Roller Grill read speed, and fast wizards were penalized:

- Shots fly at 36 m/s, while a good slide holds 38–42 m/s. A wizard can outrun their own Pretzel.
- An aura pulses every 0.4 s with a 4.6 m radius. At 38 m/s the wizard covers about 15 m between pulses, so most of the path is never hit.

**Rule**

- Per rank: +0.6% spell power for each m/s above 9 (base run speed), counted up to 42 m/s. Keep the existing +5% run speed.
- Use the best speed from the last 0.75 s, so a landing or a sharp turn does not drop the bonus.
- From rank 1, auras and cleaves hit everything passed since their last cast, up to 16 m back, for 60% damage.

| Speed | Rank 1 | Rank 3 | Rank 5 |
|---|---|---|---|
| 9 m/s, running | +0% | +0% | +0% |
| 26 m/s, dash | +10% | +31% | +51% |
| 38 m/s, good slide | +17% | +52% | +87% |

Extra Kick gives a constant +40% at rank 5, so Roller Skates wins only while moving fast.

**For everyone, without the tome:** the wizard's forward speed is added to their own shots.

**Implementation.** Multiply power in `_cast_step` and `_fuse_step`. Track recent speed on the host. Store the last cast position per slot for the swept hit, and test bodies against that segment. Adjust `_lead`, which assumes 36 m/s. Clients only use shot velocity for trail direction.

**Watch.** Roller Grill already gets 4.8× power at 38 m/s, so rank 5 makes it 9×. Reduce its own multiplier if it wins every Drive-Thru run.

## Extra Staff: hire a bigger crew

**Problem.** Familiars last 7 s at T1 on a 6 s cooldown and are capped at one per type, or two at T5. They already have full uptime, so cast speed and duration do almost nothing. Allies attack on a fixed timer that ignores cast speed. Raising the cap alone would barely help, because one cast calls one ally.

**Rule**

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Extra allies per spell | 1 | 1 | 2 | 2 | 3 |
| Ally attack speed | +15% | +30% | +45% | +60% | +75% |

- Covers the Summon and Deployable spells. Traps and Onion Rings are excluded.
- One cast calls the usual ally plus the extras. Each Blood Sausage still needs its own pool of blood.
- From rank 1, allies also inherit the wizard's cast speed, which makes Quick Service a real partner.

A T1 familiar deals about 23 damage a second and Pretzel Bite about 49, before power. Two familiars at rank 1 therefore match one basic attack, so extra allies start at full power.

**Implementation.** Change `room` and spawn in a loop in `Arsenal.cast`. Divide ally ticks by haste in `Arsenal.step`. Familiars of one type share a follow position today, so add an index offset or they will overlap.

**Limits.** All constructs and puddles share 96 fields, and familiars draw at most 16 in total. Extra allies stop once a wizard has 16 solo or 8 in co-op. The usual allies always come, so a co-op crew can pass 8 slightly. The familiar draw cap is 32. A cast never removes a teammate's ally.

## Loyalty Card: hits fill a punch card

**Problem.** Six spells fire independently. Outside of elemental setups, one spell's hit never matters to another.

**Rule.** Direct hits add punches. A full card casts another equipped spell for free where the last hit landed, at full power and that spell's own tier.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Punches needed | 8 | 6 | 5 | 4 | 3 |

| Hit from | Punches |
|---|---|
| Projectile, thrust, cleave, strike, explosion | 1 |
| Volley, bounce, pierce, boomerang, chain, on-hit shards | 0.5 |
| Aura, ally | 0.3 |
| Beam, orbit, grinder | 0.1 |
| Each further body in the same tick, up to five | a fifth of the above |
| Status, chain burst or free cast | 0 |

These weights do the job of Risk of Rain 2's proc coefficients. A filling card, unlike a random roll, is steady, easy to read and deterministic for tests.

- Rotate through eligible spells in slot order, skipping the one that filled the card.
- **Can be free:** the six Classics, volleys, bounces, pierces, thrusts, Croissant, explosives, on-hit shots, strikes, Sticky Situation, Nacho Pump, cleaves and auras. Cleaves and auras go off around the enemy that was hit.
- **Cannot:** allies, deployables, traps, beams, Onion Rings, Meat Grinder, Squeeze Bottle, Busted Keg, Backsplash, Flash Freeze, Roller Grill, Blood Price, Hot Streak, Ferment and master spells.
- With no eligible second spell, repeat the spell that filled the card.
- At most one free cast per wizard every 0.25 s. Extra punches carry over, up to one full card. With nobody alive within 9 m, the card waits for the next hit.
- Free casts can start Chain Reaction, which keeps its own 0.4 s limit.

**Look.** A paper ticket pops off the struck enemy just before the free cast.

**Implementation.** Count punches in `_damage`, which already receives the owner and spell of every direct hit. Queue the cast and release it after the hit loops, as `chain_reaction.gd` does. Mark free shots so later hits add no punches. Skip the cast above 72 of the 96 shot slots.

## Dealing toward a build

- Give each engine tome a list of matching spells. Before the third level hand, offer one that matches the starter or a held spell.
- Holding two matching spells guarantees that engine within two fresh level hands, if a slot is free.
- Keep the existing rule that a new tome's next rank returns within two hands.
- Card hints name a spell the wizard holds, for example "Your Shock Familiar gets a coworker."

## Shared plumbing

- `Tomes.packed()` now gives each book seven bits, four for its ID, which fits 16 books. Host and client builds must match.
- New tomes need icons from `tools/build_perks.py`, debug loadout entries and rows in [the spell roster](SPELL_ROSTER.md).

## Measured in the build matrix

`tests/tomes.gd` runs each build for eight seconds against 60 standing targets, with four T2 spells. The Drive-Thru wizard laps the crowd at 38 m/s without a break, so real runs will gain less.

| Build | Base damage | Rank 1 | Rank 3 | Rank 5 | Extra Kick III |
|---|---|---|---|---|---|
| Drive-Thru | 4,693 | 1.94× | 2.51× | 3.09× | 1.24× |
| Full Staff | 936 | 2.16× | 3.89× | 5.66× | 1.24× |
| Free Samples | 4,557 | 1.29× | 1.41× | 1.70× | 1.24× |

The first numbers in this spec gave Loyalty Card 1.18× at rank 3, so its card got shorter and its casts went to full power. Ally spells deal a fifth of the damage of the others before tomes, so Extra Staff got more attack speed. **Allies may still need a base damage increase.**

## Acceptance

1. **Different runs.** Three debug loadouts, one per build, with the same spell tiers. Each clears the same seeded crowd faster with its own engine tome than with either of the others.
2. **Conditions matter.** Roller Skates adds no power at running speed. Extra Staff does nothing without an ally spell.
3. **Bounded.** Free casts never fill the card. Ally, shot and field limits hold with four wizards.
4. **Dealt in time.** Over 1,000 seeds per hero, a matching engine appears by the second hand.
5. **Performance.** Paired `ww.py bench` runs, plus a four-wizard stress run with Extra Staff and Loyalty Card at rank 5. Record packet size.
6. **Playtest.** After ten minutes, can the player say what their build does in one sentence?
