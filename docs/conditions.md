# Conditions

A condition is something a character has for a while: a buff, a slow, a bleed, an
aura. Conditions replaced the buffs on 2026-11-30. They are for effects that are not
on-hit effects: a timer that does something when it ticks or runs out, and items
that make timers run faster or longer.

| File | Job |
| --- | --- |
| `Scripts/Resources/condition_data.gd` | `ConditionData`: what a condition is. Shared, keeps no state |
| `Scripts/Conditions/condition.gd` | `Condition`: one running on one character |
| `Scripts/Components/condition_component.gd` | `ConditionComponent`: a character's list. Added by `Character` the first time it is needed, so no scene has one |
| `Scripts/Conditions/*_effect.gd` | `ConditionEffect`s: what a tick or an expiry does |
| `Scripts/Strategies/on_hit_condition_strategy.gd` | Applies a condition on hit, by `chance`, to the attacker or the target |
| `Scripts/Strategies/keep_condition_strategy.gd` | Gives the holder a condition and keeps it going |

## ConditionData

| Field | Meaning |
| --- | --- |
| `condition_name` | What it is. Conditions with the same name count as the same one, whatever item they came from. Empty: only the same resource does |
| `duration` | Seconds it lasts, at least 0.05 |
| `stacking` | What applying it again does. **Stack**: another one, each on its own timer. **Refresh**: the running one starts over. **Ignore**: nothing |
| `strategies` | Held while it lasts, such as a stat bonus |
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
  longer. For an aura that means a later pulse, for a bleed more ticks.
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

## Effects

| Effect | What it does |
| --- | --- |
| `DamageHolderEffect` | Damages the character that has it (a bleed). No stagger by default |
| `SpawnAttackEffect` | Spawns an [attack](combat.md#the-attack-node) round it, which stays there unless `inherit_velocity` is on. No strategies, no crits, no stagger, no props by default |
| `DamageAreaEffect` | On a player holder, damages every enemy (and `aura_target` prop) in a radius directly, without an attack; on an enemy holder it damages the player instead. Ignores height and walls |
| `ApplyConditionEffect` | Applies another condition to it |
| `CountDownConditionsEffect`, `ExtendConditionsEffect` | See [Time](#time) |

Auras and pulses also hit props in the `aura_target` group: the training dummy, not
pots.

A new effect extends `ConditionEffect` and overrides `run(holder, condition)`. It keeps
no state.

`Strategy.keeps_condition()` takes a `Resource` on purpose. Naming `ConditionData` in
`Strategy` ties every item to `Character` and the autoloads, and the game stops
compiling.

## In use

Conditions shared by several items are files in `Resources/Conditions/`.

| Item | Condition |
| --- | --- |
| Ghetto Bludgeon | **Bleed** (`bleed.tres`) on 25% of hits, 5 s, 1 damage every second (4 in all), stacks. Always crits bleeding enemies (`ConditionCritStrategy`) |
| Stinky Shirt | **Stink aura**, 0.5 s, kept going. Expiring spawns an 8 m pulse for 1 damage |
| Stinky Shirt (cloud) | **Stink cloud**, 0.25 s, kept going. The old aura, for comparing: 1 damage to every enemy within 4 m |
| Skirt | **Twirling**, 5 s, attack speed, stacks |
| Shorts | **Shorts speed**, 5 s, move speed, stacks |
| Boots | **Slowed** on the enemy hit, 3 s, stacks |
| Farmers hat | **Farmer crit**, 3 s, crit chance, stacks |

## Planned, not built

- **More triggers:** on-crit, on-hurt (`HealthComponent.hurt` already names the
  attacker) and after-damage, for effects such as "if one hit deals X damage, count
  all conditions down by N seconds". A bleed may set off on-hurt effects only.
- **Showing conditions.** The player's are listed by name at the bottom of the
  screen, an enemy's as text above it. The text is its own timer in two colours: all
  red when it has just started, red on the left half and white on the right half way
  through, all white at the end. `Condition.elapsed / duration` is the fraction.
  Another option, already built: a `TimerRing` arc round the character's feet, fed with
  `set_time_left(index, duration - elapsed)` (see [effects](effects.md#timer-ring)).
