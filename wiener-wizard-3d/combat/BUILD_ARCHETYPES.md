# Six builds and their tomes

Design spec, December 27, 2026. Follows [the itemization plan](ITEMIZATION_PLAN.md). Slice 1 is built: Roller Skates, Extra Staff and Loyalty Card. So are Leftovers and The Works from slice 2, and Thick Bun and Gravy Boat from slice 3. Bullseye past 100% is not. All numbers are starting values for a playtest.

## Target builds

| Build | Fantasy | Spells | Engine tome | Status |
|---|---|---|---|---|
| Kitchen Fire | One hit clears the screen | Grease + Chili, Water + Mustard, Snow Cone + Pretzel | Chain Reaction | Works today |
| Drive-Thru | Damage from surfing | Roller Grill, Squeeze Bottle, cleaves, auras | Roller Skates, reworked | Built |
| Full Staff | A crowd of allies | Familiars, Beefcake, Blood Sausage, deployables | Extra Staff, new | Built |
| Free Samples | Hits set off more spells | Pinball Pretzel, Extra Chili, Jalapeño Popper, beams | Loyalty Card, new | Built |
| Food Poisoning | Infect everything and walk away | Kraut, The Stink, Rot Bomb, Chili Beam, The Vat | Leftovers, new | Built |
| Blood Buffet | Stand in the pack | Meat Sweats, Blood Cleave, Blood Price, Backsplash | Gravy Boat, new, with Thick Bun, reworked | Built |

Shared payoffs: **The Works** (damage per different status on a target) is built. Bullseye critting past 100% is not.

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

- Per rank: +0.4% spell power for each m/s above 9 (base run speed), counted up to 42 m/s. Keep the existing +5% run speed.
- Use the best speed from the last 0.75 s, so a landing or a sharp turn does not drop the bonus.
- From rank 1, auras and cleaves hit everything passed since their last cast, up to 16 m back, for 60% damage.

| Speed | Rank 1 | Rank 3 | Rank 5 |
|---|---|---|---|
| 9 m/s, running | +0% | +0% | +0% |
| 26 m/s, dash | +7% | +20% | +34% |
| 38 m/s, good slide | +12% | +35% | +58% |

Extra Kick gives a constant +40% at rank 5, so Roller Skates wins only while moving fast.

**For everyone, without the tome:** the wizard's forward speed is added to their own shots.

**Implementation.** Multiply power in `_cast_step` and `_fuse_step`. Track recent speed on the host. Store the last cast position per slot for the swept hit, and test bodies against that segment. Adjust `_lead`, which assumes 36 m/s. Clients only use shot velocity for trail direction.

**Watch.** Roller Grill already gets 4.8× power at 38 m/s, so rank 5 makes it 7.6×. Its base damage is low to allow for that.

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

## Leftovers: infect one, lose the room

**Problem.** Burn, poison and shock had no owner. Their kills never counted for anyone's tomes, and only the spell's own numbers could make them stronger.

**Rule**

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Burn, poison and shock damage | +15% | +30% | +45% | +60% | +75% |
| Bodies that catch a dying one's burn and poison | 2 | 3 | 3 | 4 | 5 |
| Strength passed on | 60% | 65% | 70% | 75% | 80% |

- The nearest bodies within 5 m catch it for three seconds. Family Size widens the reach. A body that already has a stronger dose is skipped, and a wet one cannot catch fire.
- A kill by your status can start Chain Reaction's splash. It counts as a hit worth six seconds of that status.
- Status damage still adds no Loyalty Card punches and does not refresh Double Dip.

**Ownership.** The host tracks which wizard is acting (`culprit` in `director.gd`). Shots, puddles and constructs restore it when they act later. Burn, poison and shock each remember who applied the strongest dose. Lightning through a teammate's puddle belongs to whoever sent it. Enemy spit belongs to nobody.

**Bounded.** Ordinary contagion passes poison at full strength, so under this tome it fades by the same share. Handed-on fire ignores oil, so it never gets hotter. A top tier Kraut still passes poison on in full, as before.

**Look.** A thin streak of fire or poison runs from the dying body to those that catch it, at most six a tick.

**Watch.** Statuses drain at most 2% of a boss's health a second, so this tome does little against bosses. The Works fills that gap through direct hits.

## The Works: stack different statuses

- +6% damage per rank for each different status on the target, for direct hits and your own burn, poison and shock.
- Seven count: burn, poison, soak, oil, gum, shock and chill. Fire clears chill, and water clears burn and oil, so no loadout holds all seven at once.
- With one status it is weaker than Extra Kick. With two it is stronger.
- Offered only to wizards whose spells cause two different statuses. Acid is wet, so Kraut brings two by itself.
- Condiments circle a body struck with three or more, one for each status.

## Double Dip: stay on one enemy

**Problem.** The bonus used to double when the spell changed. Spells cast themselves, so nobody chooses when that happens.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Bonus for each earlier hit, up to five | 3% | 6% | 9% | 12% | 15% |
| Most it can reach | 15% | 30% | 45% | 60% | 75% |

- Counts direct hits from any wizard. Two seconds without one starts the count over.
- Burn, poison and shock gain nothing from it and do not keep the count alive.

**Measured at rank 5** with two tier 2 spells. Tough enemy: damage to one body that cannot die, over 15 s. Crowd: kills among 90 bodies with 100 health, average of three runs, which vary by several percent.

| Spells | Tough enemy, Double Dip | Tough enemy, Extra Kick | Crowd, Double Dip | Crowd, Extra Kick | Time at full bonus |
|---|---|---|---|---|---|
| Pretzel Bite, Cleave | 1.68× | 1.40× | 1.00× | 1.95× | 93% |
| Shock and Fire Familiars | 1.48× | 1.40× | 1.02× | 1.71× | 90% |
| The Stink, Onion Rings | 1.46× | 1.40× | 1.01× | 1.40× | 51% |
| Chili Bomb, Shock Strike | 1.44× | 1.40× | 0.96× | 1.53× | 77% |
| Chili Beam, Shock Beam | 1.40× | 1.40× | 0.97× | 1.05× | 69% |

**Watch.** This is a tome for bosses and elites. It does almost nothing against bodies that die in a few hits. Fast spells gain no more than slow ones, because five hits come quickly either way and much of a beam's damage is burn and shock.

## Thick Bun: your size is your strength

**Problem.** Max health added nothing but safety, so no build wanted it.

- Still +12 max health per rank, healed on pickup.
- Every point of max health above the hero's starting health adds 0.5% spell power. It counts health from items, level bonuses and permanent power-ups too, so All Beef is worth +7% to a wizard who holds this tome.
- By itself it stays behind Extra Kick, +30% to +40% at rank 5. It passes Extra Kick once a wizard finds more health.

## Gravy Boat: healing hurts

**Problem.** Healing comes one to three HP at a time and does nothing at full health, so a wizard who heals well has no reason to stand in the pack.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| HP healed per blast | 22 | 18 | 15 | 12 | 10 |
| Blast damage, share of max health | 40% | 46% | 52% | 58% | 64% |

- All healing counts, even at full health: blood spells, Bite Back, Bite, Mystery Meat, hearts and level-up heals. Revives and new max health do not.
- The blast reaches 6 m, wider with Family Size, and grows with spell power. It pushes bodies back.
- At most one blast every 0.4 seconds, with one spare helping saved. With nobody in reach, the boat stays full.
- **Bounded.** Healing from a blast's own damage or kills heals the wizard but never fills the boat. A blast adds no Loyalty Card punches. It can start Chain Reaction, which keeps its own limit.
- Offered only with Meat Sweats, Blood Cleave, Blood Burst or Blood Price.

**Look.** A brown wave rolls out from the wizard and throws globs over the crowd.

**Watch.** Backsplash needs the wizard to be hit and heals nothing, so it suits the fantasy but does not feed the boat. Blood Price costs 4 HP and heals 3, so it feeds the boat slowly.

## Dealing toward a build

- Give each engine tome a list of matching spells. Before the third level hand, offer one that matches the starter or a held spell.
- Holding two matching spells guarantees that engine within two fresh level hands, if a slot is free.
- Keep the existing rule that a new tome's next rank returns within two hands.
- Card text says in plain English what the tome does.

## Shared plumbing

- `Tomes.packed()` now gives each book seven bits, four for its ID, which fits 16 books. Host and client builds must match.
- New tomes need icons from `tools/build_perks.py`, debug loadout entries and rows in [the spell roster](SPELL_ROSTER.md).

## First tuning pass

Numbers now live in [the balance tables](../balance/README.md). `ww.py balance` measured this pass with a simple bot, at 3, 10 and 20 minutes.

| Build | Boss time before | After | Kills as a share of arrivals before | After |
|---|---|---|---|---|
| Kitchen Fire | 33 / 39 / 17 s | 45 / 75 / 27 s | 145% / 149% / 271% | 139% / 141% / 296% |
| Drive-Thru | 5 / 6 / 5 s | 8 / 10 / 8 s | 130% / 236% / 268% | 123% / 215% / 269% |
| Full Staff | 8 / 29 / 15 s | 13 / 39 / 20 s | 105% / 95% / 131% | 107% / 101% / 136% |
| Free Samples | 21 / 34 / 15 s | 31 / 58 / 27 s | 107% / 95% / 111% | 103% / 94% / 111% |
| Food Poisoning | 13 / 20 / 21 s | 22 / 35 / 36 s | 202% / 316% / 384% | 184% / 256% / 309% |
| Blood Buffet | 11 / 15 / 16 s | 11 / 16 / 19 s | 81% / 52% / 53% | 123% / 88% / 83% |

- Bill has 1,100 base health, up from 680. The Cook has 1,500, up from 850.
- Leftovers is weaker and Gravy Boat stronger. The best tome now differs across most builds.
- Blood spells deal more damage. Chill Cleave, Flame Cleave, Chili Blast, Chili Pot and Ice Box deal less. Familiars, pierces and Croissant deal more.

### Drive-Thru, second pass

Drive-Thru still beat bosses in 8 to 10 seconds. Even at 14 m/s it took only 11 to 15. Roller Grill hit one enemy about three times as hard as most spells, Cleave did most of the boss damage, and Roller Skates multiplied both.

- Roller Grill damage 17 to 8, Cleave 29 to 20, Flame Cleave 24 to 20.
- Roller Skates power 0.6% to 0.4% a rank for each m/s.

| Drive-Thru | Boss time before | After | Kills as a share of arrivals before | After |
|---|---|---|---|---|
| 26 m/s | 8 / 10 / 8 s | 13 / 15 / 14 s | 123% / 215% / 269% | 118% / 222% / 240% |
| 14 m/s | 11 / 15 / 15 s | 17 / 23 / 21 s | 105% / 96% / 141% | 85% / 98% / 125% |

Blood Buffet may be strong early and fall behind later. That is intended, so the report's warnings about its later crowds can stand.

### Squads

Before this pass only boss health grew with the squad. Four wizards met the same crowd as one. Each extra wizard now adds 50% more enemies and 80% boss health, up from 62%. Enemy health stays the same, because a grunt has 19 and Chili Blast deals 21. Even 10% for each wizard turned one-hit kills into two for a full squad. Each pickup pays XP and tickets divided by the same growth in numbers, so levels come about as fast as alone.

Average of squads with mixed builds, at 3, 10 and 20 minutes. Alone, bosses last 17 / 28 / 22 s and kills are 129% / 150% / 196% of arrivals.

| Wizards | Boss time before | After | Kills as a share of arrivals before | After |
|---|---|---|---|---|
| 2 | 13 / 20 / 17 s | 16 / 25 / 19 s | 192% / 239% / 349% | 176% / 230% / 309% |
| 4 | 11 / 16 / 14 s | 15 / 23 / 19 s | 277% / 341% / 492% | 195% / 260% / 328% |

### Bosses you have to earn

**Goal.** Build something strong enough to beat The Cook before the ten-minute timer runs out. Ringing the bell early with a loose build should lose.

The first recorded run rang it at 2:21 with a level 8 mixed build and no permanent prizes. The Cook died in 54 s and hit once. Health never went below 70%. The recording showed why:

- Enemy damage never grew with time.
- Enemies arrived at about a third of the usual rate while a boss lived, so the crowd fell from 163 to 21. A slow fight got easier.
- Nothing punished a slow fight.

What changed:

- The Cook has 2,400 base health, up from 1,500, and Bill 1,800, up from 1,100.
- Enemy damage grows by 5% a minute. The stage multipliers drop from 1.25 and 1.5 to 1.1 and 1.2 to make room.
- The Cook hits as hard as he would at 11 minutes, however early he is called. His floor rises by 400 s for each later stage.
- Packs keep their pace during boss fights. The far reinforcements are still halved.
- After 75 s a boss turns furious. Its damage and attack speed rise by 1.5% a second. Its warnings stay as long.

The bot played the recorded build against the old Cook in 38 s and lost 36 health, close to the real 54 s and 51. With these numbers the same fight takes 108 s and costs 359.

**Watch.** Kitchen Fire, Full Staff and Free Samples need 166 to 229 s for the ten-minute Cook in the bot's hands. It shoots at the crowd instead of the boss and carries only four items, so a player should be much faster. If not, raise `boss_spawn_slow` toward 1.3 for a smaller crowd.

### Damage that sticks

**Goal.** A weak build should be in danger, not just slow.

The second recorded run rang the bell at 2:26 with a scattered build. The Cook still had 67% of his health when the player quit after 207 s, but the player never felt threatened. The recording showed why:

- Hits took 441 health and hearts gave 436 back. A heart drops every 19 kills, and after 8 s it flew to a hurt wizard from anywhere in the park.
- The Cook landed three pans, then nothing for the last two minutes. He could only attack within 45 m, and the wizard moves at about 15 m/s to his 5 to 6.

What changed:

- Hearts stay where they fall and fade after 24 s. Walk within 8 m to pull one in. `heart_fly` brings the old behaviour back.
- Regular enemies start with about 50% more damage. Bill and The Cook rise by less, and The Cook's leap drops from 30 to 28, because growth lifts them too.
- Enemy damage grows by 7% a minute, up from 5%.
- The Cook leaps at a wizard from any distance, 36 m at a time.

Replaying the recorded hits, 1.75 times the damage was still survivable while hearts flew. With hearts that stay, 1.5 times the damage ends the run at 3:52, during The Cook's fury. That replay guesses that a third of the hearts get picked up, so the next recording has to confirm it. It also cannot know how a player would react.

The bot takes 1.5 to 1.8 times as much damage as before and its boss times barely move.

**Watch.** If good builds die too, lower `damage_growth` first for late deaths, or enemy damage for early ones. Raise `heart_health` if hearts feel pointless.

### Enemies that reach you

**Goal.** Moving should be a skill, not a way to switch the enemies off.

The third recorded run, on the numbers above, beat The Cook at 4:52 in 53 s without dropping below 70% health. Damage was not the problem. Usually 0 or 1 enemies were within 12 m, and seven hits landed in five minutes. A wizard averages 10 to 15 m/s, and grunts walked at about 4. Spit and pans flew at 16 m/s toward where the wizard had stood.

What changed:

- Enemies move about twice as fast. Grunts start at 8 m/s, just under a wizard's 9 m/s run, and pass it later through the usual growth.
- Spit, pans, charges and The Cook's leap aim ahead of the wizard (`aim_lead`). Shots fly at 24 m/s (`shot_speed`). Turning or stopping still dodges them.
- 70% of nearby packs arrive in front of a moving wizard, further out so they can be seen (`spawn_ahead`).
- Enemy health grows about twice as fast (`growth_seconds` 230 to 120), which also raises The Cook. His base health is 3,000, up from 2,400.
- Damage starts lower than in the previous pass, at 10 for a grunt instead of 12, and grows by 15% a minute instead of 7%. The stage damage multipliers are gone because growth covers them.

Replaying the recorded route and picks: about three times as many enemies close by, two to three times the damage, and The Cook takes about 105 s instead of 40. The replay cannot dodge and overstates damage by several times, so only compare its numbers with each other.

**Watch.** The bot now falls far more often than the report's targets, and weak boss killers such as Full Staff need many minutes for The Cook. Four network bots die within 39 s on these numbers, so co-op may be too hard. If it is too much, lower enemy speed first, then `aim_lead`, then raise `growth_seconds`. The network test runs on the fixed sample numbers so that tuning cannot cut it short.

### Enemies with momentum

In the first playtest of faster enemies, the crowd mirrored every step the wizard took, which felt uncanny. Each enemy read the wizard's exact velocity every tick and aimed again at the moment it fired.

- Chasing enemies run at where the wizard is, not where they will be. They turn at a limited rate (`enemy_turn`), slow down in hard turns and overshoot. Each keeps a little to its own side, so a crowd spreads out.
- Attacks aim by how the wizard moved over about the last half second, and commit when the wind-up starts. Each one misjudges the lead by its own amount. Running straight on gets hit some of the time, and a late turn dodges.

On the replayed route about as many enemies come close as before, and damage is roughly 25 to 40% lower. Lower `enemy_turn` for more overshoot.

### Later stages that keep up

**Goal.** A strong build should have to work for stages 2 and 3.

A recorded victory at 17:33 felt right early and easy later. Health never went below 62%, and the bosses of stages 2 and 3 died in 44 s and 42 s. Between the first Cook and stage 3 the build's damage grew about 13 times while enemy health grew about 6 times. Hearts follow kills, so 1,300 kills a minute offered about 70 hearts.

| | Stage 1 | Stage 2 | Stage 3 |
|---|---|---|---|
| Enemy health | 1 | 2.25 (was 1.5) | 4.5 (was 2.25) |
| Enemy damage | 1 | 1.15 (was 1) | 1.3 (was 1) |
| Kills for a heart | 19 | 38 (was 19) | 57 (was 19) |

Stage 1 is unchanged. Replaying the recorded route and picks matches the real boss times on the old numbers, at 47 s and 44 s. On the new ones they take about 75 s and 110 s, long enough for the bosses to turn furious.

**Watch.** That was a strong build with a fusion and four full tomes. Weaker builds may need most of each stage's ten minutes before ringing the bell. If stage 2 opens too hard, lower `stage_2_health` first.

The sections below were measured before these passes.

## Measured in the build matrix

`tests/tomes.gd` runs each build for eight seconds against 60 standing targets, with four T2 spells. The Drive-Thru wizard laps the crowd at 38 m/s without a break, so real runs will gain less.

| Build | Base damage | Rank 1 | Rank 3 | Rank 5 | Extra Kick III |
|---|---|---|---|---|---|
| Drive-Thru | 4,693 | 1.94× | 2.51× | 3.09× | 1.24× |
| Full Staff | 936 | 2.16× | 3.89× | 5.66× | 1.24× |
| Free Samples | 4,557 | 1.29× | 1.41× | 1.70× | 1.24× |

Food Poisoning needs bodies that die, so it counts kills in 10 seconds among 90 enemies that keep coming back, averaged over four seeds. Differences under about 10% are noise.

| Food Poisoning | Kills against 60 without tomes |
|---|---|
| Leftovers, rank 1 / 3 / 5 | 1.21× / 1.64× / 3.56× |
| Leftovers III with The Works III | 2.57× |
| Leftovers III with Chain Reaction III | 1.82× |
| Extra Kick III, Loyalty Card III, The Works III | 1.19×, 1.23×, 1.13× |

The Works, by total damage including statuses:

| Loadout | Rank 1 | Rank 3 | Rank 5 | Extra Kick 1 / 3 / 5 |
|---|---|---|---|---|
| Kraut, Gum Ball, Shock Mustard, Snow Cone | 1.18× | 1.54× | 1.90× | 1.08× / 1.24× / 1.40× |
| Pretzel Bite, Cleave, Shish Kebab, The Stink | 1.05× | 1.14× | 1.24× | 1.08× / 1.24× / 1.40× |

Blood Buffet stands among 60 bodies with Meat Sweats, Blood Cleave, Blood Burst and Blood Price, measured by total damage:

| Blood Buffet | Damage against no tomes |
|---|---|
| Gravy Boat, rank 1 / 3 / 5 | 1.30× / 1.52× / 1.88× |
| Thick Bun, rank 1 / 3 / 5 | 1.06× / 1.18× / 1.30× |
| Both at rank 3 | 1.89× |
| Both at rank 3 with five All Beef | 2.60× |
| Extra Kick III, Loyalty Card III | 1.24×, 1.32× |

The first numbers in this spec gave Loyalty Card 1.18× at rank 3, so its card got shorter and its casts went to full power. Ally spells deal a fifth of the damage of the others before tomes, so Extra Staff got more attack speed. **Allies may still need a base damage increase.**

## Acceptance

1. **Different runs.** Three debug loadouts, one per build, with the same spell tiers. Each clears the same seeded crowd faster with its own engine tome than with either of the others.
2. **Conditions matter.** Roller Skates adds no power at running speed. Extra Staff does nothing without an ally spell.
3. **Bounded.** Free casts never fill the card. Ally, shot and field limits hold with four wizards.
4. **Dealt in time.** Over 1,000 seeds per hero, a matching engine appears by the second hand.
5. **Performance.** Paired `ww.py bench` runs, plus a four-wizard stress run with Extra Staff and Loyalty Card at rank 5. Record packet size.
6. **Playtest.** After ten minutes, can the player say what their build does in one sentence?
