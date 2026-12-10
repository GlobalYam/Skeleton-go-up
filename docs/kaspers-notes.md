# Developer notes: Kasper's original notes

This page preserves the project author's original notes **verbatim**, then checks
each claim against the current source. The notes were written against an earlier
build and are useful as design intent, not as a description of the current game.
Nothing in the quoted section has been corrected.

Source snapshot: current `Loading` merge, `HEAD` `d136da0`, Godot 4.7.2. The
working tree also contains audio tweaks in `Scenes/Managers/audio_manager.tscn`
and `Scripts/Audio/sound_effect_settings.gd`.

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
`HealthComponent.take_damage()` calls `HitStopManager.hit_stop(0.02)` on the
damage paths that reach it, which briefly sets `Engine.time_scale = 0` and shakes
the camera. What is missing is the stun window and any i-frames. The
`## TODO: i-frames on exit` comment remains in `player_hurt.gd`.

### Isaac-style health

**Note status: partially implemented, but not with the "health per bone" idea.**

The game now scales enemy power and encounter size as a run goes on:

- `BaseRoom` spawns `current_depth * current_floor` regular enemies, so count
  grows with both depth and floor. Doors pick a room of a size that fits the
  count (see run-generation.md).
- `Resources/Run/enemy_scaling.tres` gives every enemy on floors after the first
  +40 % max health, +30 % damage, +5 attack speed, +0.5 attack velocity, and
  +0.25 move speed per floor.
- Boss rooms use half the regular count and `4 × floor` elites.
- Every fifth floor's boss room spawns the big boss placeholder instead of its
  usual enemies.

Scaling is per **floor**, not per room/depth. Nothing raises enemy damage or
health for deeper rooms on the same floor; only the count does. The original
"1 bone = 2 health" rule is not used: the player starts at 6 max health, and the
HUD draws one segment per point of `stats.total.max_health`. There is also still
no terminal win state. See
[NP-002](known-problems.md#np-002-no-terminal-win-state),
[NP-039](known-problems.md#np-039-boss-and-elite-rooms-lack-unique-encounters), and
[Run generation](run-generation.md#encounters-and-room-clear).

### Rings

**Note status: mostly answered by the current ring shop; the collection idea is
still open.**

Rings are no longer item drops with IDs in `Resources/Items/`. They are
persistent `RingData` resources in `Resources/Rings/`, owned by `RingComponent`
and saved in `PlayerStats.ring_levels` / `equipped_rings`.

| Ring | ID | Effect per level | Base price | Price growth |
| --- | --- | --- | --- | --- |
| Ring of Strength | `strength` | `+1` strength | 5 | 1.15× |
| Ring of Vitality | `vitality` | `+1` max health | 5 | 1.15× |
| Ring of Dexterity | `dexterity` | `+5 %` attack speed | 5 | 1.15× |
| Ring of Haste | `haste` | `+0.5` move speed | 5 | 1.15× |
| Ring of Greed | `greed` | `+1` cash gain | 10 | 1.5× |

The hub's ring shop buys the first level, upgrades existing rings without a
level cap, and equips them in five slots. This is the "tiered upgrade bought from
the shopkeeper" option. Rings are not lootable, and there is no per-run ring
collection screen.

The note's premise that the backpack may be unnecessary now matches the build:
`InventoryManager.backpack_enabled` is `false`, and the current inventory screen
has no bag. Non-ring items auto-equip, and replacing one drops the old item. See
[UI](ui.md#inventory-panel) and [Rings](rings.md).

### Pause Destroyal

**Note status: mostly fixed; one corpse-despawn timer still runs while paused.**

The old attack path used `SceneTree.create_timer(lifetime)`, which defaults to
running while paused. `Attack` now advances `age` in `_process()` and expires
itself, and `WeaponComponent` counts cooldown down in `_physics_process()`, so
neither the attack sprite nor the weapon cooldown is consumed while the tree is
paused. The specific "attack sprite disappears while paused" bug is no longer
in the current code.

`EnemyDeath` still calls `get_tree().create_timer(despawn_time)` with the default
`process_always = true`, so a corpse can be freed while the game is paused. Other
effect cleanup can also finish during pause. This is
[NP-020](known-problems.md#np-020-death-and-effect-timers-expire-while-paused).

### Inventory Sort button

**Note status: obsolete. The current inventory has no bag, sort button, or
loadout label.**

`Scenes/UI/inventory_UI.tscn` is the scene used by `game_ui.tscn`. It contains
the character preview, selected-equipment panel, and stat sheet, with no bag
grid or Sort button. The old `Scenes/UI/inventory_panel.tscn` still contains a
hidden Sort button and dead bag code, but nothing instantiates it. The
"cannot close the inventory after clicking Sort" trap is not reachable in normal
play.

### HitStopManager autoload

**Note status: implemented as described. The colour flash was never added.**

`Scripts/Managers/hit_stop_manager.gd` is still an autoload with one public
function:

```text
hit_stop(duration: float)
```

It finds the player, turns on camera shake through `camera_3d.gd`, sets
`Engine.time_scale = 0`, awaits a real-time SceneTree timer, turns the shake off,
and restores `Engine.time_scale = 1`. `HealthComponent.take_damage()` calls it
with `0.02` seconds on the damage paths that reach it (the note said 0.08 from an
older build).

Two current consequences:

- all gameplay and UI tweens that use scaled time freeze for the duration;
- the manager writes the global time scale directly, so it is not composable with
  another system that also changes `Engine.time_scale`.

There is no character colour flash. See
[Combat](combat.md#hit-stop-and-camera-shake) for the damage flow.

### Inventory tooltip

**Note status: changed. There is no hover tooltip on inventory slots any more.**

The current inventory shows the selected item's name, model, description, and
stat bonuses directly in `EquipmentPanel`; it does not attach an `ItemTooltip` to
slots. `ItemTooltip` is now used inside `ItemComparisonView`, which appears in the
shop and interaction prompt. The chest reward cards, and the weapon rack built
from them, use their own equipped-difference box.

Those comparison tooltips show the item name, slot/stack, icon, description,
non-zero effective stats, and hints. `show_for()` accepts a `delta` context, but
`_build_stats()` still ignores it; the comparison view instead draws a separate
tooltip for the candidate and the equipped item. Stat formatting now uses `%` for
attack speed, crit chance, and damage percent, while move speed is shown as a
flat value. See [NP-034](known-problems.md#np-034-some-stats-are-missing-or-misformatted-in-the-ui)
and [UI](ui.md#tooltip).

---

## Notes that are now obsolete

These older claims from the notes no longer describe the build:

- The inventory is no longer optional in practice, but the reason changed: the
  backpack is disabled, so there is no bag to manage. Items auto-equip and the
  old item drops.
- Hit stop was not removed; it still runs on damage, now for 0.02 s.
- The Sort button is not part of the current inventory, so its bug cannot be
  triggered.
- Rings are no longer item IDs 4 and 5 with no shop. Five ring types are bought
  and upgraded in the hub ring shop and saved across runs.
- The ghost is no longer unplaced: it is one of the elite-room extra enemies.
- Enemy damage/health now scale per floor, although not per room depth as the
  original idea described.

For the current planned item model behind the ring and stat ideas, see
[Stats, items and weapons: the plan](stats-plan.md).

*China #1*
