# Conditions

A condition is something a character has for a while: a buff, a slow, a bleed, an
aura. Conditions replaced the buffs on 2026-11-30. They are for effects that are not
on-hit effects: a timer that does something when it ticks or runs out, and items
that make timers run faster or longer.

| File | Job |
| --- | --- |
| `Scripts/Resources/condition_data.gd` | `ConditionData`: what a condition is. Shared, keeps no state |
| `Scripts/Conditions/condition_text.gd` | `ConditionText`: finds conditions by name in `Resources/Conditions/`; colours and links them in item text, or adds their definitions under it |
| `Scripts/Conditions/condition.gd` | `Condition`: one running on one character |
| `Scripts/Components/condition_component.gd` | `ConditionComponent`: a character's list. Added by `Character` the first time it is needed, so no scene has one |
| `Scripts/Conditions/*_effect.gd` | `ConditionEffect`s: what a tick or an expiry does |
| `Scripts/Strategies/trigger_effect_strategy.gd` | `TriggerEffectStrategy`: on a trigger (see [Triggers](#triggers)), by `chance`, gives a condition to the holder or the other one involved, and runs effects on the holder |
| `Scripts/Strategies/on_hit_condition_strategy.gd` | The older on-hit-only form, still used by the Ghetto Bludgeon's weapon |
| `Scripts/Strategies/keep_condition_strategy.gd` | Gives the holder a condition and keeps it going |
| `Scripts/Strategies/take_crits_strategy.gd` | Held by a condition: every attack hit the holder takes is a critical hit ("Vulnerable") |

## ConditionData

| Field | Meaning |
| --- | --- |
| `condition_name` | What it is. Conditions with the same name count as the same one, whatever item they came from. Empty: only the same resource does |
| `duration` | Seconds it lasts, at least 0.05 |
| `stacking` | What applying it again does. **Stack**: another one, each on its own timer. **Refresh**: the running one starts over. **Ignore**: nothing |
| `strategies` | Held while it lasts, such as a stat bonus |
| `blocks_damage` | While it lasts every hit is ignored, as in invincibility frames (`HealthComponent.take_damage`, through `ConditionComponent.blocks_damage()`). On-hurt does not fire. `kill()` still goes through |
| `tick_interval`, `on_tick` | Effects every so many seconds. 0 for no ticks |
| `on_expire` | Effects when the time is up |
| `visual` | A scene shown on the character while it lasts, at its feet |
| `visual_fits_body` | Puts it in the middle of the model instead, emitting from the character's `area_radius` |

## Time

- **A tick never lands on the end.** 5 seconds with a tick every second ticks 4
  times, then expires. Put an effect in `on_expire` too for a fifth.
- **Count down** (`Character.count_down_conditions(seconds)`) makes time pass for
  *every* condition on the character, and every tick passed on the way happens. A
  condition that expires loses what is left over; if it is kept going it starts from
  the beginning.
- **Extend** (`Character.extend_conditions(seconds)`) makes *every* condition last
  longer. For an aura that means a later pulse, for a bleed more ticks. A boss's
  attack cycles (`CycleData`) are skipped (2026-12-16): the Staff's on-hit extend
  kept pushing the boss's next attack back.
- Both are all or nothing, good and bad conditions alike, so items that use them need
  thought. Neither is "reducing" a timer: that would change how long it lasts.
- Inside an effect, a count down waits for the next physics frame. Otherwise two kept
  conditions that count each other down would never stop.

## Expiring

1. `on_expire` runs.
2. If any strategy the character holds keeps a condition of this name, it starts over.
3. Otherwise it ends, its strategies come off and its visual goes.

The check is by name, not by source, so swapping one item for another with the same
aura keeps it going. Taking the item off does nothing at once: the condition runs out
one last time.

Death ends everything without `on_expire`. A room change keeps conditions; returning
to the hub makes a new player without any. A condition outlives whoever applied it
(`Condition.get_applier()` is then null).

## Triggers

`TriggerEffectStrategy.trigger` (built 2026-12-09):

| Trigger | When | `apply_to_target` gives the condition to |
| --- | --- | --- |
| `ON_HIT` | Every body an attack of the holder hits | The one hit |
| `ON_CRIT` | Every critical hit | The one hit |
| `ON_ATTACK` | Every attack the holder's weapon spawns | Nobody (holder only) |
| `ON_DASH` | Every dash the player starts (`PlayerDash.enter`) | Nobody |
| `ON_HURT` | Every hit the holder takes that does not kill it (`HealthComponent.take_damage`), bleeds included | Who dealt it |
| `ON_CASH` | Every cash gain of the player (`Player.add_cash`): once per gain, however much (a coin that arrives, every coin collected at once when leaving a room, a reward) | Nobody |
| `ON_KILL` | Every character the holder kills, bleeds included (`HealthComponent.take_damage`, before `died`, so the one killed still has its conditions) | The one killed |

`effects_on_other` run on the other one involved (the Blade of Dark-Rites counts the target's
"Curse" down), through `ConditionEffect.run_on_other(other, by)`: by default `run(other)`; an effect
that needs to know who it came from overrides it (`SpawnAttackEffect`, below). **Only if:** `only_if` fires the strategy only when the holder (or, with
`only_if_on_other`, the other one) has a condition of that name; `only_if_missing` only when it
doesn't. Two strategies with the same check, one of them missing, make an if/else; put the one
without `only_if_missing` first, since the check runs before each gives its condition.

Hits, crits and attacks run through the attack's strategies; dash, hurt and cash call
`Character.fire_trigger(trigger, other, times)`, which runs every matching strategy the
character holds. The effects run with no condition of their own (`condition` is null in
`run()`), so an effect must not need one; `ApplyConditionEffect` then credits the holder.

## Effects

| Effect | What it does |
| --- | --- |
| `DamageHolderEffect` | Damages the character that has it (a bleed). No stagger by default |
| `SweepAttackEffect` | A boss's sweep (on_tick): one swing at reach per tick, each a few degrees round from the last, starting away from the player. See [Enemies](enemies.md#boss-variant-and-cycles) |
| `KillHolderEffect` | Kills the holder the normal way (`HealthComponent.kill()`): the boss skulls' lifetime |
| `SpawnEnemiesEffect` | Spawns `count` of `enemy_scene` evenly round the holder, `radius` out, on the navmesh, in the current level, each with `give_conditions`: the boss's skull summon |
| `ShootBoltEffect` | Fires one moving attack (default the wizard's red swirl) from the holder along the ground toward where the player is now |
| `SpawnAttackEffect` | Spawns an [attack](combat.md#the-attack-node) round it, which stays there unless `inherit_velocity` is on. No strategies, no crits, no stagger, no props by default |
| `DamageAreaEffect` | On a player holder, damages every enemy (and `aura_target` prop) in a radius directly, without an attack; on an enemy holder it damages the player instead. Ignores height and walls |
| `ApplyConditionEffect` | Applies another condition to it |
| `CountDownConditionsEffect`, `ExtendConditionsEffect` | See [Time](#time). The count down can be limited to one condition's name (`only`), such as the Shorts' "Speedy" |
| `HealEffect` | Heals the holder by `amount` |
| `RandomEffect` | Runs one of its `effects`, picked at random each time (the camo Sleeveless) |

`ConditionData.on_death` runs when the holder dies while it has the condition, once per name
however many stacks (Curse). `SpawnAttackEffect.from_applier` makes the attack the applier's, so a
dying enemy's wave hits the other enemies; `hits_give_condition` gives what it hits the condition
that spawned it.

`SpawnAttackEffect` can also add a percent of one of the holder's stats to its damage
(`damage_stat`, `damage_stat_percent`: the Fire Beanie's 10% of move speed), fly in a random
direction at `speed` (the Pirate hat's slash), and carry attack `strategies` (the Pirate shoes'
`CashOnHitStrategy`). It crits only on a target that takes crits. Every such attack deals at least
1 damage (`MIN_DAMAGE`, user 2026-12-10), so waves set to 0 (Frost, Curse) still hurt a little.
`gives_condition` (and `gives_duration`) makes every hit give a condition, also when a trigger runs
it (the brown Jacket's Frost wave, the Grunge pants' Curse wave); `damage_taken_percent` adds a
percent of the last damage the holder took (`HealthComponent.LAST_DAMAGE_META`, set just before
On-hurt fires: the Spiky shield). `copies_holder_conditions` makes every hit give a copy of each
condition the holder has as the attack spawns, for the time it has left. Run from
`effects_on_other`, a `SpawnAttackEffect` is the hitter's attack spawned round the one hit, which
it does not hit, so it reaches the one hit's allies: the Reverberation-blade's 6 m wave passes the
target's conditions to the enemies round it. Its attack has none of the hitter's on-hit
strategies, so waves never set off more waves.

Other pieces added 2026-12-10:

- `EscalateConditionStrategy` (a `TriggerEffectStrategy`): moves the other one involved one step
  along `steps`, the furthest it qualifies for, with `step_durations` (the Utility belt).
- `PerItemWornStrategy`: `per_item` added to one `stat` for every worn item, counted by
  `StatsComponent.count_items()` (sources that are items) and set on the sheet as meta; the equip
  preview sets the count after the swap. The Backpacks. `WeaponComponent` keeps the attack size
  multiplier at 0.25 or more, since the brown Backpack can push it under 0.
- `RandomStatStrategy` with `Strategy.for_instance()`: ConditionComponent asks each condition
  strategy for its own copy, and this one returns a `StatBonusStrategy` with one stat rolled
  (`scales` per stat, attack-speed in percent). "Chaos".
- `HomeOnHitStrategy`: on a hit, forgets the bodies the attack no longer touches and turns it
  towards the closest enemy it hasn't hit (the Enchanted Tome). Attacks standing still don't turn.
- `DamageHolderEffect` works without a condition (an item's trigger): nobody is credited.

Auras and pulses also hit props in the `aura_target` group: the training dummy, not
pots.

A new effect extends `ConditionEffect` and overrides `run(holder, condition)`. It keeps
no state.

`Strategy.keeps_condition()` takes a `Resource` on purpose. Naming `ConditionData` in
`Strategy` ties every item to `Character` and the autoloads, and the game stops
compiling.

## In use

Every named condition is one file in `Resources/Conditions/`, shared by every item that uses it:
what it does, its `description` and its default `duration` are all there. An item that wants a
different length sets `duration` on its `TriggerEffectStrategy` (or `ApplyConditionEffect`); 0
keeps the condition's own. A refresh starts the condition over at the new length, or at the time
it has left if that is longer. Keep one file per name: two files with the same `condition_name`
still count as the same condition, but the text lookup warns and uses the first.

| Condition | File | What it is | Items |
| --- | --- | --- | --- |
| **Bleed** | `bleed.tres` | 5 s, 1 damage every second, stacks | Ghetto Bludgeon (25% on hit; always crits bleeding enemies), Blade of Dark-Rites (target if you bleed, else you), Impaling blades (you, on hit) |
| **Rapid** | `rapid.tres` | 5 s, +3% attack speed, stacks | Skirt (on hit) |
| **Speedy** | `speedy.tres` | 5 s, +1.5 move speed, stacks | Shorts (on hit; each dash counts every Speedy down by 5 s) |
| **Soaked** | `soaked.tres` | 5 s, −2 move speed, stacks | Boots (target, on hit) |
| **Frost** | `frost.tres` | 2 s, −1 move speed, refreshes | Trapper hat (target, on hit) |
| **Vulnerable** | `vulnerable.tres` | 5 s, every hit taken crits, refreshes | Cowboy Belt (target, on hit), Fancy Shirt (self, on hurt) |
| **Sluggish** | `sluggish.tres` | 2 s, −20% attack speed, stacks | Cowboy Belt (on attack) |
| **Rush** | `rush.tres` | 5 s, +10 move speed and attack velocity, refreshes | Chainmail (5 s, on hurt), Sailor hat (1 s, on dash) |
| **Heat** | `heat.tres` | 2 s, stacks; when it ends, a 6 m fire wave for 5 damage | Legwarmers (2 s) and Legwarmers 2 (5 s) on dash, Hoodie (2 s) on hurt |
| **Curse** | `curse.tres` | 10 s, −5 move speed, stacks; when it ends, 3 damage to the holder; when the holder dies (also from that damage), a 6 m purple wave from the applier deals 1 damage to the holder's allies and curses them. Dark purple crackle smoke (`Scenes/Dynamics/curse_smoke.tscn`) | Blade of Dark-Rites counts it down 1 s per hit; Dark Tome (target, 10 s, on crit), Grunge pants (dash wave), Utility belt (5 s, after Bleed) |
| **Whimsy** | `whimsy.tres` | 5 s, does nothing, refreshes | Childhood Joy (on dash) |
| **Crit-cultivation** | `crit_cultivation.tres` | 3 s, +5% crit chance, stacks | Farmers hat (on hit) |
| **Keen** | `keen.tres` | 5 s, +5% crit chance, stacks | Jacket (camo) (on hurt) |
| **Sanguine Strength** | `sanguine_strength.tres` | 3 s, +1 strength, stacks | Impaling blades (on hurt) |
| **Allure** | `allure.tres` | 2 s, refreshes, kept going; each expiry gives "Heat" for 2 s | Bikini top |
| **Shiny** | `shiny.tres` | 3 s, refreshes; every second a 3 m wave, 1 damage at 50 times stance | High-vis vest (on hurt) |
| **Regenerate** | `regenerate.tres` | 3 s, heal 1 every second, refreshes | Love-potion (5% on hit), Impaling blades (5 s, on kill) |
| **Chaos** | `chaos.tres` | 3 s, stacks; one of strength (-1 to +1.5), attack speed (-10% to +15%), attack velocity (-1 to +1.5) or attack duration (-0.1 to +0.15 s, an `AttackShapeStrategy`), rolled per stack | Luminous Tome (on hit) |
| **Stinky** | `stinky.tres` | 0.5 s, kept going; each expiry a 12 m pulse for 1 damage | Stinky Shirt |
| Invulnerable | `invulnerable.tres` | 1 s, takes no damage (`blocks_damage`), refreshes; pale blue sparkles | Greater camo jacket (you, on hurt) |

Items that use a trigger without a condition: Leather Armor (on crit, heal 1), Hard hat (on
hurt, 10%: heal 5), Hard hat but blue (on hurt, 5%: heal 10), Plain Shirt (on hurt, count
down all by 1 s), Fancy Shirt (on hit, count down all by 0.5 s), Newsboy hat (on dash, count
down all by 0.5 s), Chestplate (on hurt, extend all by 0.5 s), Fire Beanie (on dash, flame
burst), Pirate shoes (on dash, coin wave), Pirate hat (on cash, 20%: a slash).

The fire, flame and coin waves are placeholder looks: the aura sprite, tinted.

### How item text describes them

The writing rules (wording, numbers, one line per trigger) are in
[Item text style](guides/item-text-style.md).

Every item's `effects` follows one format (2026-12-09), one line per trigger, naming each
condition in quotes:

```text
[color=red]On-hit[/color]: Target gains "Soaked" for 5 seconds.
```

The definition is not written in the item. It comes from the condition's file:
`Soaked: -2 move-speed. (Stacks)`. The name comes from `condition_name`, the middle from
`description`, and `(Stacks)` or `(Does not stack)` from `stacking`
(`ConditionData.get_definition()`). Two ways to show it (`Scripts/Conditions/condition_text.gd`):

- `ConditionText.with_links()` (since 2026-12-10): the text exactly as written, each condition name
  coloured with its file's `text_color` and made a link. `ConditionHover`
  (`Scripts/UI/condition_hover.gd`, `ConditionHover.attach(label)`) shows the definition in a small
  panel by the mouse while it is over the name. Used where the text stays still under the mouse:
  the inventory's equipment panel (effects above the stat bonuses), the chest's reward cards, and
  the weapon rack that reuses them.
- `ConditionText.with_definitions()`: adds one `[Soaked: ...]` line per condition under the text.
  Still used by the item tooltip, which follows the cursor.

Condition colours (`text_color`, Look group): Allure pink, Bleed dark red, Chaos violet, Curse
purple, Frost ice blue, Heat orange, Keen and Crit-cultivation amber, Rapid and Rush yellow,
Regenerate green, Sanguine Strength crimson, Shiny gold, Sluggish brown, Soaked blue, Speedy teal,
Stinky olive, Vulnerable rose, Whimsy lilac. They read on both the light cards and the dark
inventory. Call it from UI scripts only: a
resource or character script that uses it closes a compile cycle through the `RunManager` autoload,
and every room fails to load.

- Triggers, in red: `On-hit`, `On-crit`, `On-attack`, `On-dash`, `On-hurt`,
  `On-gold-gained`, `On-kill`, and `When-worn` for anything always on.
- A condition is named in quotes, exactly as its `condition_name`; write what it does in the
  condition's `description` ("-2 move-speed."), never in the item.
- Stat names in text are written with hyphens: move-speed, attack-speed,
  attack-velocity, crit-chance. Stat bonuses and rolls are not written in the text: the
  UI lists them.

## Planned, not built

- **More triggers:** after-damage, for effects such as "if one hit deals X damage,
  count all conditions down by N seconds".
- **Showing conditions.** The player's are listed by name at the bottom of the
  screen, an enemy's as text above it. The text is its own timer in two colours: all
  red when it has just started, red on the left half and white on the right half way
  through, all white at the end. `Condition.elapsed / duration` is the fraction.
  Another option, already built: a `TimerRing` arc round the character's feet, fed with
  `set_time_left(index, duration - elapsed)` (see [effects](effects.md#timer-ring)).

## Condition particles

Every condition shows small particles while it runs: `visual` on its ConditionData, with
`visual_fits_body` on (placed at the body's centre, as wide as the body). The scenes are in
`Scenes/Dynamics/Conditions/` (ParticleEmitter presets, the sparkle and crackle sheets); Bleed
and Curse keep their own scenes; Stinky has none (its tinted pulse shows the area; the old
8 m `damage_circle` ring was removed 2026-12-10). Colour, amount and size are on each scene.

| Condition | Particles |
|---|---|
| Frost | icy blue sparkles |
| Heat | orange embers rising |
| Soaked | small bubbles rising |
| Vulnerable | red crackle |
| Crit-cultivation | small gold crackle |
| Rush | yellow sparks at the feet |
| Speedy | green sparkles at the legs |
| Rapid | yellow sparks, upper body |
| Sluggish | slow grey-green drips |
| Whimsy | rainbow sparkles |
| Keen | gold crackle (Crit-cultivation's scene) |
| Shiny | pale yellow sparkles (`shiny_sparkles.tscn`) |
| Regenerate | green sparkles (Speedy's scene) |
| Invulnerable | pale blue sparkles, more of them (`invulnerable_sparkles.tscn`) |
| Chaos | rainbow sparkles (Whimsy's scene) |
