# Developer notes: Kasper's original notes

This page preserves the project author's original notes **verbatim**, then checks
each claim against the current source. The notes were written against an earlier
build and are useful as design intent, not as a description of the current game.
Nothing in the quoted section has been corrected.

Source snapshot: current `Chest` worktree, `HEAD` `0c6134b`, Godot 4.7.2. The
working tree also contains the in-progress stat/cash migration described in
[Save and stats](save-and-stats.md).

---

## Original notes (verbatim)

> ## Changes to stuff other people made:
>
> * **Stun is gone:** I commented out the stun, it was 0.5 originally which is way too long and got stunlocked, changed to 0.12 but with the hitstop i removed from my gameplay experience
>   * Needs testing
>
> ## Idea:
>
> * **Isaac style health:** If this an infinite dungeon game, there could be increasing difficulty in a way that enemies damage scales with how far you have made it
>   * 1 bone would be 2 health and at the beginning enemies deal 1 damage and elites 2 damage, later after a given amount of rooms enemies damage would increase to 2 and elites to 4 and so on until you win
>   * Really good players can get further and others grind for upgrades 
> 	
> * **Rings:** Are the rings going to be either a static upgrades as a purchasable or do you also loot them. 
>   * If there is no looting of rings, the inventory backpack is not nessessary really in my opinion and you could only be able to have equipped items. Rings could be a tiered upgrade that you buy from the shopkeeper. 
>   * There could be up to ten permanent buffs that you grind with gold and theyre always active. 
>   * Or then theyre buyable/lootable in more of a collection style where you can choose your rings before the run 
>
> ## Bugs:
>
> * **Pause Destroyal:** Interesting one i found. if you attack and pause the game while the attack sprite is halway with the animation it will pause but get destroyed while the game is still paused and the engine is paused
> * **Inventory Sort button:** You cant close the inventory panel if you click it. Hiding it fixes things, and can be removed if unnessecary, i think it was left unfinished
>
> ## Features:
>
> * **HitStopManager Autoload:** 1 function `hit_stop(duration: float)` which pauses the engine called from healthcomponent with camera shake and a new `camera_3d.gd` script, could add character color flash later
> * **Inventory tooltip:** Shows details on the items

---

## What the source says now

### Stun is gone

**Note status: still true, with a different cause than the note implies.**

`Scripts/Characters/Player/player_hurt.gd` still declares `var stun: float` with no
initializer. The intended `stun = 0.12` is still commented out in `enter()`:

```text
#stun = 0.12
```

On the first physics frame, `stun` is `0.0`, so `stun >= 0` is true and the value
goes negative. On the next frame it transitions to idle. The hurt state therefore
lasts about one frame, not 0.12 seconds. This is
[NP-011](known-problems.md#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames).

The note's clause about "the hitstop i removed from my gameplay experience" is
ambiguous. In the current source, hit stop itself is **not** removed:
`HealthComponent.take_damage()` still calls `HitStopManager.hit_stop(0.08)`,
which briefly sets `Engine.time_scale = 0` and shakes the camera. What is missing
is the stun window and any i-frames. The `## TODO: i-frames on exit` comment
remains in `player_hurt.gd`.

### Isaac-style health

**Note status: not implemented. This is design intent.**

The current game has no depth-based damage scaling. Enemy damage is a fixed value
on each enemy's `CharacterStats` resource:

- bat: 1 damage, 5 health;
- ghost: 5 damage, 15 health, but the ghost is not placed in any room.

The run has `max_depth = 10`, but `_roll_weighted_type(depth)` ignores depth for
every reachable value; it rolls combat, treasure, or elite with fixed weights. The
boss repeats after depth 10 and there is no win state. Nothing increases enemy
damage, health, or count as the run goes deeper. See
[NP-002](known-problems.md#np-002-boss-repeats-forever-and-there-is-no-win-state)
and [NP-039](known-problems.md#np-039-boss-elite-and-shop-rooms-have-no-encounters).

The "1 bone = 2 health" idea is also not the current HUD rule. The HUD uses one
segment per point of `total.max_health`, and the player starts at 6. See
[UI](ui.md#hud).

### Rings

**Note status: still an open design question. Current code implements none of the
options.**

Both ring resources exist:

| Item | ID | Slot | Bonus | Obtainable |
| --- | --- | --- | --- | --- |
| Health Ring | `4` | Either ring slot | `+1` max health | No |
| Attack Ring | `5` | Either ring slot | `+1` attack | No |

They are not in the hub's 12 pickups, not in the treasure room's 11-entry loot
table, and not placed in any room. There is no shop and the shopkeeper only plays
dialogue. Their `model` is unset, so even a placed pickup would be invisible.

The current inventory does need the bag for the 12 non-ring items: a newly picked
up item auto-equips only when a matching slot is free, and unequipped items go to
the 16-slot bag. A gear-only design would need a different way to hold spare
items. The ten permanent buffs and the pre-run ring collection are both still
ideas. See [NP-019](known-problems.md#np-019-rings-are-unobtainable) and
[NP-025](known-problems.md#np-025-there-is-no-shop).

### Pause Destroyal

**Note status: still reproducible in the current source.**

`Attack._ready()` starts its lifetime with:

```text
get_tree().create_timer(lifetime)
```

`SceneTree.create_timer()` defaults to `process_always = true`, so the timer keeps
running while `SceneTree.paused` is true. An attack spawned just before pause can
be freed while the game is frozen; its sprite disappears on resume.
`Weapon.attack()` uses the same default for its cooldown, and `EnemyDeath` uses it
for the corpse despawn delay. This is
[NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).

### Inventory Sort button

**Note status: the button is hidden, so the trap is no longer reachable.**

`Scenes/UI/inventory_panel.tscn` sets the `Sort` button to `visible = false`.
`InventoryPanel` never connects a `pressed` signal to it, and the only sort code is
`InventoryManager.sort_in_place()`, which has no caller. Hiding it did remove the
"cannot close the inventory after clicking Sort" behaviour. The feature is dead
code, not a working button. This is
[NP-045](known-problems.md#np-045-inventory-sort-loadout-and-cooldown-ui-are-dead-code).

### HitStopManager autoload

**Note status: implemented as described. The colour flash was never added.**

`Scripts/Managers/hit_stop_manager.gd` is still an autoload with one public
function:

```text
hit_stop(duration: float)
```

It finds the player, turns on camera shake through `camera_3d.gd`, sets
`Engine.time_scale = 0`, awaits a real-time SceneTree timer, turns the shake off,
and restores `Engine.time_scale = 1`. `HealthComponent.take_damage()` calls it with
`0.08` seconds on every damage event that reaches the hurt signal.

Two current consequences:

- all gameplay and UI tweens that use scaled time freeze for the duration;
- the manager writes the global time scale directly, so it is not composable with
  another system that also changes `Engine.time_scale`.

There is no character colour flash. See
[Combat](combat.md#hit-stop-and-camera-shake) for the damage flow.

### Inventory tooltip

**Note status: implemented.**

Hovering a bag or gear slot shows the item tooltip with its name, description,
and stats. The tooltip's `show_for()` currently discards the comparison
`context`, so the promised comparison against the equipped item is **not**
rendered; the chest/shop guide changes that call. Stat formatting still includes
the misleading percentage treatment for move speed and crit chance. See
[NP-034](known-problems.md#np-034-stat-sheet-and-tooltip-labels-are-misleading),
[UI](ui.md#inventory-panel), and
[the chest/shop runbook](guides/shop-inventory-and-chest-loot.md#124-add-stat-preview-on-statscomponent).

---

## Notes that are now obsolete

These older claims from the notes no longer describe the build:

- The inventory is no longer optional in practice: it is the only way to equip or
  unequip items, and it renders the stat sheet.
- Hit stop was not removed; it still runs on damage.
- The Sort button is not clickable, so its bug cannot be triggered.

For the current planned item model behind the ring and stat ideas, see
[Stats, items and weapons: the plan](stats-plan.md).

*China #1*
