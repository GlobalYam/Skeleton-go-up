# Known problems

Everything currently broken, ordered by how likely you are to trip over it.
Verified against `4a71fd0` (Godot 4.7.2). Runtime items were confirmed by headless
runs rather than by reading alone; those are marked **verified**.

> **How to read the numbering.** These are stable identifiers, not a sequence.
> They were inherited from an earlier register, so the order jumps (P1–P5, then
> P38, then P7…). Where an ID was reused across passes, the old one is noted.
> Grouped by area rather than by severity within each group.

> **The enemy AI was rewritten in `9bb0f8a`.** Seven enemy files were deleted and
> five added, and the ability system is gone entirely. That introduced the three
> new blockers [P38](known-problems.md#p38--enemycombat-throws-twice-per-frame-missing-speed-and-a-degenerate-look_at)
> (missing `speed`), [P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere)
> (no navmesh in any run room) and
> [P40](known-problems.md#p40--the-enemy-state-machine-has-no-way-back-to-combat)
> (no transition back to combat). See
> [The enemy AI rewrite](#the-enemy-ai-rewrite).

Items fixed since the last documentation pass have moved to
[Resolved problems](#resolved-problems).

---

## The seven that will bite you first

| ID | Problem | Impact |
| --- | --- | --- |
| [P38](known-problems.md#p38--enemycombat-throws-twice-per-frame-missing-speed-and-a-degenerate-look_at) | `EnemyCombat` throws twice per frame | ~97 script errors/second; the enemy never moves |
| [P1](#p1--01_combat_room-is-a-dead-end) | `01_combat_room` can never be cleared | ~1/3 of combat rooms are dead ends — the run is unfinishable |
| [P2](#p2--room-enemy-counting-counts-the-room-being-freed) | Room enemy count is global, not per-room | An empty room can inherit a count and never spawn doors |
| [P3](#p3--the-save-system-never-writes-player-stats) | Player stats are never written to a save | Every stat is lost on a fresh install |
| [P4](#p4--equipping-an-item-changes-no-stats) | Equipping changes nothing | The equipment system has no effect on gameplay |
| [P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere) | No run room has a navigation mesh | Enemies cannot path even after P38 is fixed |
| [P5](#p5--the-dash-writes-to-a-read-only-getter) | The dash writes to a read-only getter | Dash never changes speed |

A step-by-step fix for P3 is in
[**Fixing the save system**](fixing-saving.md).

---

## Gameplay blockers

### P1 — `01_combat_room` is a dead end

`01_combat_room.tscn` is the only room with an enemy: a `Slime` instance. The
slime's root **is** in the `enemy` group, so `BaseRoom._ready()` counts it
correctly:

```
[S2] room = CombatRoom  enemies_remaining = 1  enemy group = 1  DOORS = 0
```

`BaseRoom.on_room_cleared()` is only called when `enemies_remaining <= 0`, so
**no doors spawn**. The only path to `enemies_remaining == 0` is
`on_enemy_killed()`, and nothing calls it.

**Verified:** `Enemy.killed` has **zero** signal connections:

```
[S7] -- who is connected to slime.killed? 0
[S7] after killed signal: enemies_remaining = 1
[S7] after killed signal: doors = 0
```

The one thing that *does* remove the enemy is the debug block in
`enemy_base._physics_process` — press `E` and it `emit`s `killed` and
`queue_free()`s itself. But since nothing is connected to `killed`, even that
does not decrement the count.

**Net effect: entering `01_combat_room` ends the run.** You cannot clear it, so
doors never appear and there is no way out. `01Combat` is one of three combat
rooms and is in the pool from depth 1, so roughly a third of early doors lead
here.

**Fix — two lines in `BaseRoom._ready()`, both halves matter:**

```gdscript
func _ready() -> void:
    for i in door_spawn_markers.get_children():
        if i is Marker3D:
            door_spawners.append(i)

    # Scope to this room, and connect the kill signal.
    var enemies := find_children("*", "Enemy", true, false)
    enemies_remaining = enemies.size()
    for enemy in enemies:
        if not enemy.killed.is_connected(on_enemy_killed):
            enemy.killed.connect(on_enemy_killed)

    DebugUI.print(name)
    if enemies_remaining <= 0:
        on_room_cleared()
```

Scope the query to `self` (the `find_children` call) or you inherit P2. Connect
the signal or the room still cannot clear.

### P2 — Room enemy counting counts the room being freed

`BaseRoom._ready()` queries the **whole tree**:

```gdscript
var enemies = get_tree().get_nodes_in_group("enemy")
```

`GameManager._on_room_change_requested` calls `queue_free()` on the outgoing room
and `add_child()` on the incoming one **in the same frame**. `queue_free()` is
deferred to the end of the frame; `add_child()` is immediate. So the incoming
room's `_ready()` runs while the outgoing room's enemies are still in the tree.

**Verified** — request `01_combat_room` (1 Slime) and then `01_treasure_room`
(0 enemies) in the same frame:

```
[S3] room = TreasureRoom  enemies_remaining = 1  enemy group = 0  DOORS = 0
[S4] next frame: room = TreasureRoom  enemies_remaining = 1  DOORS = 0
```

The treasure room inherited the combat room's slime. The group had already
drained to `0` by the time it was measured, but the count had already been
captured. And nothing ever re-evaluates it, so **the room never spawns doors and
never clears** — a permanent softlock in a room with no enemies in it.

A *later* room change, once the previous room is fully gone, works fine:

```
[S5] room = CombatRoom2  enemies_remaining = 0  DOORS = 2
```

So this only fires on back-to-back transitions, which is exactly what a run does
when rooms are entered in quick succession.

**Fix**, as in P1: scope the query with `find_children("*", "Enemy", true, false)`.
Additionally, in `GameManager`, call `remove_child()` before `queue_free()` to
close the one-frame window where both rooms are live.

### P3 — The save system never writes player stats

*(was P17)*

Both halves of the player bridge are commented out:

```gdscript
# save_manager.gd
# I think this is not needed as the stats change straight in the PlayerStats
##Populate Player Data
#var player = get_first_node_in_group("player")
#if player and player.has_method("populate_save_data"):
    ##player.populate_save_data(current_save.player_stats)
    #print("Saved player stats")
```

```gdscript
# player_script.gd
#func populate_save_data(stats: PlayerStats) -> void:
    #stats = player_stats
```

**Verified:** `player.has_method("populate_save_data")` returns **`false`**, and on
a fresh install a save writes an empty stat block:

```
[S2] set base_max_health=55 base_attack=12 on the PLAYER's stats
Game Saved to user://save_slot_98.tres
[S2] saving to slot 98 ... true
[S3] contains base_max_health? false
[S3] contains base_attack?    false
```

`save_game()` returns `true` and prints a reassuring message. Every stat is lost.

The comment's reasoning is wrong: `SaveManager` does not hand the player its own
resource back, it passes `current_save.player_stats`, which on a fresh install is
a different object from `average_skeleton.tres`.

This is **worse** than the previous version of this bug. Previously the method
existed and was a no-op, which meant that on any machine with an existing save the
aliasing bug cancelled it out and stats *appeared* to persist. With the call site
gone, that accident can no longer happen.

**Fix:** see
[What a working bridge should look like](save-and-stats.md#what-a-working-bridge-should-look-like).
It must be fixed together with P8.

### P4 — Equipping an item changes no stats

`InventoryManager.equip_item()` assigns the item and emits `stats_changed`.
**Nothing calls `PlayerStats.update_equipment_bonuses()`, and nothing listens to
`stats_changed`.**

**Verified:**

```
[T] equip a -> RING_1: true
[T] equip b -> RING_1: true
[T] was 'a' put into storage? false
[T] PlayerStats.total_attack still = 5.0
```

`update_equipment_bonuses()` itself **works** correctly now — `EquipmentData`
declares all nine matching `bonus_*` fields, which was fixed in `a38d196`. This
is purely a missing connection.

There is a related data-loss bug: `equip_item()` **silently overwrites** the
target slot without returning the displaced item to storage. In the verified run
above, ring `a` was equipped, then ring `b` was equipped over it, and `a` was
gone — not in storage, not equipped.

**Fix:** see [Wiring `update_equipment_bonuses()`](equipment-bonuses.md) and
[Finishing the inventory system](inventory.md#finishing-the-inventory-system).

### P5 — The dash writes to a read-only getter

*(was P16; the failure mode has changed twice)*

**One bug.** The speed write is silently discarded.

`total_move_speed` is a getter-only property on `PlayerStats`
(`get: return base_move_speed + bonus_move_speed`). GDScript has no setter for
it, and assigning to it — with dot syntax or with `set()` — is **silently
ignored**: no error, no warning.

```gdscript
func enter():
    stats = player.player_stats
    normal_speed = stats.total_move_speed   # 10.0, correct read
    stats.total_move_speed = dash_speed     # silently does nothing
```

**Verified** by driving the real state machine with `W` held:

```
[C] state=PlayerMove (W still held)
[C] Shift pressed, W STILL HELD -> state=PlayerMove
[D] DURING dash: normal_speed =10.0  dash_timer =2.0/ dash_time =2.0
[D]   total_move_speed =10.0 (dash_speed =30.0)
[D]   base_move_speed  =10.0 (SAVED field - must stay 10.0)
[E] after dash: state=PlayerMove  total_move_speed=10.0
```

`normal_speed = 10.0` proves the state is entered and the getter is read
correctly. `total_move_speed` staying at `10.0` for the whole dash is the no-op.

The state machine itself is fine: the transition, the 0.2 s timer
(`dash_timer += 10 * delta` against `dash_time = 2`) and the return transition all
work. What the dash does today is spin the skeleton 20 rad/s. It is a cosmetic
no-op.

`base_move_speed` is correctly left untouched, which matters — it is a **saved**
field, so a dash that wrote to it would permanently upgrade the character on
every dash.

> **Not a bug: dashing requires momentum.** `PlayerIdle` has no `dash` check, and
> that is intentional — pressing `Shift` at a standstill is meant to do nothing.
> `dash_speed = 30` and `dash_time = 2` are placeholder tuning and were never the
> problem.

**Fix:** do **not** write to `total_move_speed`, and do **not** write to
`base_move_speed`. Give `Player` a `speed_multiplier` that `get_input()` applies,
and have `PlayerDash` set and clear it. See
[Player → PlayerDash](player.md#playerdash).

### P20 — There is no win condition; the boss room repeats forever

`RunManager.get_next_choices()` has one special case:

```gdscript
if next_depth >= max_depth:
    return [_get_rooms_by_type(RoomData.RoomType.BOSS).pick_random()]
```

There is no matching case for *"the player has reached the top"*. `max_depth` is
10, so from depth 9 onward **every** room offered is a boss room, and clearing the
boss room just offers another one. Walking the generator to depth 12 gives
`[01Boss]` at 9, 10, 11 and 12.

This is the gap that stops the project being a game rather than a tech demo. The
premise is *escape the catacombs* and there is no escape. It also means
`GameData.runs_beaten` can never be incremented, there is no victory screen, and
there is no save-worthy event. `RunManager` would need a `run_completed` signal,
and something needs to own the actual boss fight — the boss room currently
contains a red floor and two door markers.

### P19 — Nothing can kill anything

There is no health, no damage and no death anywhere in the project.

- `Enemy` has no health, no damage intake. `MeleeAttack.damage` (10.0) is
  exported and never used, and `melee_visual_scene` is unassigned in
  `Slime.tscn`, so `execute()` returns after logging. The attack has no visual and
  no effect.
- `PlayerStats.current_health` is written by nothing and there is no health system.
- Nothing applies damage anywhere.
- Enemies are never removed, which is what makes P1 happen.

Even with P1 fixed, a combat room is currently a room with an indestructible slime
in it. This is the single largest gap between "prototype" and "game".

---

## Save system

### P6 — `SettingsManager` is entirely inert

`save_settings()` takes no parameters and unconditionally writes hardcoded `0.8`
and `true`. `load_settings()` reads both into locals and then stops at the
comment `# Apply loaded values to AudioServer / DisplayServer here`. Nothing is
ever applied, and no menu button calls it — both menus print `"No Settings Yet"`.

The values it writes also contradict the fallbacks it reads (`1.0` / `false`), so
any future "apply on boot" code must not trust the file's contents. Collapse the
two default sets into one constant.

### P7 — `version` is never validated, and never even written

`@export var version: int = 1` on `SaveGame` is never read back, so there is no
migration hook and no compatibility gate.

It is also **absent from the files entirely**. The value equals the default, and
Godot omits default-valued properties from `.tres` output, so a real save contains
no version marker, no timestamp and no build identifier.

This matters more now that saves are being written. Two incompatible format
changes have already shipped (`PlayerData` → `PlayerStats`, `max_health` →
`base_max_health`), and an existing save from either deserialises into the
current class without complaint, resets every renamed field to its default, and
makes `load_game()` report success.

**Fix is two lines:** set `version` to a value that differs from the default so it
is serialised, and compare it in `load_game()` before applying the data.

### P8 — Player and `SaveManager` share one `PlayerStats` object after a load

```gdscript
func load_from_save_data(stats: PlayerStats) -> void:
    player_stats = stats
```

This one *does* work, but by **aliasing** rather than copying. After a successful
load, `player.player_stats` and `SaveManager.current_save.player_stats` are the
same instance. Consequences:

- **`save_game(2)` after `load_game(1)` writes slot 1's values into slot 2.**
  **Verified** — loading slot 1, mutating, then saving to slot 99 produced a file
  containing the mutated values.
- The object is the one `ResourceLoader` returned under `CACHE_MODE_REPLACE`, so
  it is also **in the resource cache**. Mutating it mutates the cached resource.
- `player_stats` is `@export`ed and points at an on-disk `.tres` in the scene.
  After a load it points somewhere else entirely, and nothing records the
  divergence.

**Fix:** `duplicate()` on load rather than alias. Must be fixed together with P3 —
the two are the same mistake in opposite directions.

### P9 — The duck-typed bridge cannot tell a no-op from a no-op that works

Every bridge call is wrapped in a `has_method` guard:

```gdscript
if player and player.has_method("populate_save_data"):
    player.populate_save_data(current_save.player_stats)
```

A `has_method` check can tell you whether a method **exists**. It cannot tell you
whether it **does anything**. P3 is the third distinct failure of this contract:
the method was misspelled, then emptied, then removed. Each time `save_game()`
reported success.

There is no way for a caller to distinguish "wrote the stats" from "wrote nothing".
Once the contract settles, assert it in debug builds.

### P10 — A corrupt save fails almost silently

`load_game()` ends with `push_warning("Something failed")` if the file exists but
does not deserialise into a `SaveGame` (hand-edited, truncated, or from an
incompatible version). The message names neither the path nor the reason, and a
*missing* file produces a completely different warning
(`"Savefile doesnt exist at: …"`). A user staring at a refused load gets no usable
diagnostic.

### P13 — `GameData` is never populated

`SaveManager` looks for `populate_save_data` / `load_from_save_data` on the node
in the `game_manager` group. The group **is** on the `GameManager` scene root, so
the lookup succeeds — but `Scripts/Managers/game_manager.gd` defines neither
method. Both `has_method` checks fail and `GameData` stays at its defaults
forever.

Consequently `play_time`, `runs_beaten` and `killed_enemies` are pure
declarations, and the `game_data` sub-resource in every save file is empty. This
is the largest remaining gap in the save layer and it is what would make the
pause menu's Quit button meaningful across sessions.

`runs_beaten` is doubly unreachable: there is no code path that completes a run
at all, because the boss room loops forever. See
[P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever). Fix the win
condition before wiring the counter, or there will be nothing to count.

### P15 — The player hardcodes a save slot and autoloads on every `_ready`

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    SaveManager.load_game(1)
```

Three consequences:

- **There is no "new game" path.** Every session reads `user://save_slot_1.tres`
  before the player touches an input, so a first-time player and a returning
  player are indistinguishable. A brand-new install logs a warning on every boot
  and carries on.
- **The slot is hardcoded to `1`,** and the pause menu's Quit writes to hardcoded
  `1` too. They agree by coincidence, not by design.
- **It fires on *every* `_ready()`,** including the `R` reload key (P23) and any
  future scene that instances a player.

There is also an ordering hazard: `Player._ready()` calls into `SaveManager`,
which does `get_tree().get_first_node_in_group("player")`. That resolves because
the player is already in the tree at its own `_ready`, but it means the save is
applied *before* `GameManager._ready()` has wired anything up.

### P18 — Run progress is not part of the save

A **design** gap, so adding the `GameManager` bridge methods will not fix it.

`RunManager.current_depth` and `RunManager.current_room` are not in `GameData`,
and `RunManager` has no save bridge. A loaded save restores your stats but **not
your position in the dungeon**: `current_depth` falls back to `1` and
`LevelContainer` keeps the hub.

There is now a visible symptom: the pause menu *does* attempt a save on Quit, so a
player who quits at depth 7 gets a valid-looking save file that silently puts them
back in the hub at depth 1. Persisting this needs a room **identifier** (path or
key), not a `RoomData` resource reference, or you will bake absolute `res://`
paths into every save.

The `R` reload key makes the same class of confusion worse mid-run: it
re-instantiates the player and shows the hub but does not touch `RunManager`, so
the run state silently disagrees with what is on screen.

### P22 — `PlayerStats.current_health` and `stats_changed` are orphaned

Two members of the stat block with nothing behind them:

- **`current_health: float = 10.0`** is a plain `var` — not `@export`ed, never
  saved, and **initialised to a hardcoded `10.0` rather than from
  `base_max_health`**. If `base_max_health` is 166 or a `+40` armour item is
  equipped, `current_health` is still `10.0`. Any real health work has to decide
  whether this is the source of truth or a cache of nothing.
- **`signal stats_changed` is declared on `PlayerStats` and never emitted.**
  `InventoryManager` declares its own identically named signal which *is* emitted
  but has no listeners, and nothing connects the two.

If a HUD stat readout is planned, one of these should be the one that exists. Emit
`PlayerStats.stats_changed` from `update_equipment_bonuses()` — then it covers both
equipment changes and `base_*` upgrades.

Related: `total_iframes` is typed `float` while `base_iframes` and `bonus_iframes`
are `int`. **Verified:** `typeof` reports `int`, `int`, `float`. Harmless today, a
latent type bug when i-frames are frame counts.

### P14 — Debug stat mutation shipped in the interact handler

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    if DebugUI.visible:
        player_stats.base_max_health += 5
        DebugUI.print(str(player_stats.base_max_health))
```

Every `E` press permanently raises max health by 5 and prints the running total.

**The guard does not gate it.** `DebugUI` is a `CanvasLayer`, visible by default,
and `debug_ui.tscn` never sets `visible = false`, so the condition is always true
in a normal build.

Because the pause menu saves on Quit, this writes into the save file. There is
real evidence: a `user://save_slot_1.tres` on the development machine reads
`base_max_health = 166.0` against a default of `10.0`.

**The same pattern appears a second time** in `enemy_base._physics_process`, where
it kills any enemy in the room on `E` with no range check — see
[P11](#p11--enemies-apply-gravity-only-in-the-idle-state).

### P23 — `R` reloads the scene in a shipped build

```gdscript
if Input.is_action_just_pressed("reset"):
    get_tree().reload_current_scene()
```

Added in `9839d5a` alongside the stat refactor. Not in any menu, not gated behind
a debug flag, live in a release build and undocumented in-game.

It is also destructive in a way that is easy to miss while testing: reloading
re-instantiates the `Player`, whose `_ready()` calls `SaveManager.load_game(1)`
(P15), so it silently discards unsaved stat changes — and it resets
`RunManager.current_depth` *visually* without touching `RunManager`'s state, so the
hub comes back while the run still thinks you are at depth 7.

Gate it behind `OS.is_debug_build()` or remove it.

### P24 — `Input.is_action_just_pressed` inside `_unhandled_input` fires more than once

All three checks in `Player._unhandled_input` take an `event` parameter and then
ignore it:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
    if Input.is_action_just_pressed("interact"):
        ...
```

`is_action_just_pressed()` is a global query about the *current input state*, not
about the event you were handed. Inside `_unhandled_input` it re-fires on **any**
unhandled event that arrives while the action is held or buffered — mouse motion
included. The correct form is `if event.is_action_pressed("interact"):`.

Measured: four logical presses of `interact` produced **five** increments of
`base_max_health` (10.0 → 35.0, not 30.0). With the interact handler on its
normal path, dialogue and the shopkeeper's animation can double-fire, and `Esc`
can pause and immediately unpause.

The same idiom is used in `enemy_base._physics_process`, where it will kill an
enemy more than once per press.

---

## Inventory & equipment

### P16 — `get_total_stat_bonuses()` is a redundant dead stub

```gdscript
func get_total_stat_bonuses():
    var totals = {
        "bonus_max_health": 0.0,
        # ... eight more ...
        "bonus_iframes": 0.0,
    }
    # <-- no return, no accumulation
```

The local is never read and the function returns `null`. **Verified.**

It is now **redundant**: `PlayerStats.update_equipment_bonuses()` does exactly this
job with real types instead of string keys. Earlier versions of this dictionary
contained both `"health"` and `"bonus_health"` as separate keys, which is not a
decomposition of anything.

**Delete it rather than finishing it.** Wiring it up as-is would silently produce
`null` where a stat block is expected.

### P17 — Equipment cannot be saved

`InventoryManager.storage` and `InventoryManager.equipment` are plain variables,
**not `@export`ed**, so Godot never serialises them.

`PlayerStats.inventory` *is* `@export`ed and therefore would be written — but
nothing ever populates it, so it is always `[]`. **Verified:** the mechanism works
when populated; item resources serialise as `ext_resource` path references, which
is the right behaviour but means moving an item `.tres` breaks every save that
referenced it.

`equipment` is a `Dictionary` keyed by enum ints and will not serialise as itself;
it needs flattening to a save-friendly shape.

The save bridge is commented out on both sides anyway (P3), so none of this
reaches disk today. See
[Inventory → Persistence](inventory.md#6-persistence).

### P37 — Four unbridged inventory containers

Four places hold "the player's stuff", and nothing copies between them:

| Container | Type | Saved? | Used by |
| --- | --- | --- | --- |
| `Player.inventory` | `Array[EquipmentData]` | no | **nothing** — dead field |
| `PlayerStats.inventory` | `Array[EquipmentData]` | yes (`@export`) | nothing — never written |
| `InventoryManager.storage` | `Array[ItemData]` | no | `unequip_slot` only |
| `InventoryManager.equipment` | `Dictionary` (7 slots) | no | `equip_item`, `unequip_slot` |

Pick one before adding any item — the full analysis is in
[Inventory → The four-container problem](inventory.md#the-four-container-problem).
`Player.inventory` should be deleted outright; it is a third never-read copy of a
concept that already has three other homes.

### P30 — There is no way to put an item into storage

**This is the core gap in the inventory system.** `InventoryManager` has no
`add_item`, no pickup path, and no drop path. **Verified:** its entire public
method list is `equip_item`, `unequip_slot`, `_is_valid_slot_for_item`,
`_unequip_to_storage` and `get_total_stat_bonuses`.

`storage` can therefore only ever be written by `unequip_slot()` — the backpack
can only contain items the player was already wearing. There is no way to pick
anything up, so there is no gameplay source for equipment at all.

`ItemData.is_stackable` and `max_stack_size` are declared and unused, and
`description` is set on the sword but never displayed.

Full plan: [Finishing the inventory system](inventory.md#finishing-the-inventory-system).

### P31 — No inventory UI and no item icons

There is no inventory screen, no stat readout, and no way to equip by hand.
`GameUI` is the obvious host and already has the show/hide helpers to copy.

Separately, **there are no item icons in the project.** `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas
source, but nothing imports or slices it. That is a prerequisite task, not a
polish task.

---

## Enemies & rooms

### P38 — `EnemyCombat` throws twice per frame: missing `speed` and a degenerate `look_at`

**The worst live bug in the project, and a two-line fix.** New in `9bb0f8a`.

```gdscript
# Scripts/Characters/Enemies/enemy_combat.gd:21
enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.speed
```

`Enemy` (`enemy_base.gd`) has no `speed` property, and `enemy` is declared
`var enemy: Node`, so the access is dynamic and the failure is a runtime error
rather than a parse error.

**Verified** — entering `01_combat_room` produced **97 identical errors in about
1.6 seconds**, one per physics frame:

```
SCRIPT ERROR: Invalid access to property or key 'speed' on a base object of type
'CharacterBody3D (Enemy)'.
```

Because the failing line is the last statement in the function, the two lines
above it do run — but **line 20 fails too**, with its own error, every frame:

```
ERROR: Node origin and target are in the same position, look_at() failed.
   at: look_at_from_position (scene/3d/node_3d.cpp:1260)
   GDScript backtrace (most recent call last):
       [0] physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:20)
```

`get_next_path_position()` returns the agent's own position wherever there is no
mesh to path on, so `look_at()` is called with the enemy's own location and
refuses. **This is a second, independent defect in the same function**, and it
fires even in `devroom.tscn` — the one scene that *does* have a baked navmesh.

So the enemy logs **two** distinct errors per physics frame, not one. Only the
velocity assignment being lost is what keeps it stationary: `velocity` remains
`Vector3.ZERO` from line 16, so `move_and_slide()` moves it nowhere.

**Verified:** the slime's `global_position` was byte-identical 1.6 s apart:
`(-10.73259, 0.500856, -0.979675)`.

**Fix — both lines.** Add the export, and guard the `look_at`:

```gdscript
# enemy_base.gd
@export var speed: float = 8.0
```

```gdscript
# enemy_combat.gd
enemy.nav_agent.set_target_position(player.global_position)
var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
var to_next := next_nav_point - enemy.global_position
to_next.y = 0.0
if to_next.length() > 0.01:                       # guard both look_at and the divide
    enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
    enemy.velocity = to_next.normalized() * enemy.speed
```

Note that fixing `speed` alone will **not** make the enemy move — without a
navmesh the normalised direction is zero anyway. See P39.

### P39 — No run room has a navigation mesh, so enemies cannot path anywhere

`Slime.tscn` has a `NavigationAgent3D` with **every setting at its default** — no
radius, height, avoidance, `path_desired_distance` or `target_desired_distance`,
and no `NavigationObstacle3D`.

A `NavigationRegion3D` with a baked `NavigationMesh` exists in exactly one place:
**`devroom.tscn`.** **Verified** across all six room resources:

```
Combat/01Combat      NavigationRegion=false enemies=1
Combat/02Combat      NavigationRegion=false enemies=0
Treasure/01Treasure  NavigationRegion=false enemies=0
Elite/01Elite        NavigationRegion=false enemies=0
Boss/01Boss          NavigationRegion=false enemies=0
```

So the only room with an enemy has no navigable surface. `get_navigation_map()`
returns the default world map (non-null), which is why the calls do not throw —
but there is no mesh in it. `get_next_path_position()` returns the agent's own
position, so `next_nav_point - enemy.global_position` is zero and the normalised
velocity is `Vector3.ZERO` **even once P38 is fixed**.

**Fix:** add a `NavigationRegion3D` on each room's floor with a baked
`NavigationMesh`, and set `target_desired_distance` so the enemy stops at the
player rather than trying to reach their exact position.

`devroom.tscn` is the working reference — it has the region, the baked mesh, and
the geometry to bake from. `Scenes/Levels/Rooms/Combat/01_combat_room.tscn` and
its five siblings have none of the three.

### P40 — The enemy state machine has no way back to combat

`Slime.tscn` sets `initial_state = NodePath("EnemyCombat")`. The **only**
`state_transitioned.emit` in the entire codebase is `EnemyCombat` → `"enemyidle"`,
triggered when the enemy is airborne.

Nothing ever emits `"enemycombat"`. Once the enemy lands and `EnemyIdle` zeroes
its velocity, it stays idle forever — and `EnemyIdle` never checks for the player,
it does not even use the `player` variable it assigns.

**Verified:** the slime entered in `EnemyCombat` and stayed there through 1.6 s of
simulation, leaving only if it walked off a ledge.

Both deleted states had logic the rewrite did not carry over:

| Old behaviour | Old file | Still present? |
| --- | --- | --- |
| Detect the player within `detect_range` (10) → follow | `EnemyIdle` | **no** |
| Give up past `max_follow_range` (15) → idle | `EnemyFollow` | **no** |
| Re-acquire the player → follow | `EnemyFollow` | **no** |
| Stop past `min_attack_range` (2) → attack | `EnemyFollow` | **no** |

`EnemyCombat` also has **no `exit()`** and no range check, so it chases forever.

**Fix:** add a detection check to `EnemyIdle` that emits `"enemycombat"`, and a
give-up condition in `EnemyCombat` that emits `"enemyidle"`.

### P41 — The Slime scene is a grey box placeholder

`Slime.tscn` no longer instances the slime model. The whole scene is now:

```
Slime (CharacterBody3D, Enemy script, groups=["enemy"])
├── MeshInstance3D          ← default 1×1×1 BoxMesh, no material
├── CollisionShape3D        ← default 1×1×1 BoxShape3D
├── StateMachine (initial_state = EnemyCombat)
│   ├── EnemyIdle
│   └── EnemyCombat
└── NavigationAgent3D       ← all defaults
```

Deleted: the `Slime_fbx.fbx` instance, the concave trimesh collision generated
from its mesh, the root `AnimationPlayer`, and the `AbilityContainer`. The
`Assets/Slime/` art is now referenced by **no scene in the project**.

The commit messages (`nuked the slime`, `slime fix`) indicate this is deliberate
scratch work rather than an accident — but nothing in the game is shippable until
the model comes back, and the enemy has no animations to drive.

### P42 — A committed editor temp file

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is a 30-line editor scratch
file that was committed. It is a stale pre-rename copy of `Slime.tscn` and
references two paths that do not exist:

- `res://Scenes/Characters/Enemies/enemy_idle.gd` (wrong directory)
- `res://Scripts/Characters/Enemies/enemy_fight.gd` (never existed — the state
  was renamed to `enemy_combat.gd`)

Nothing loads or imports it, so it is harmless at runtime. It is confusing to
read, it duplicates a real scene, and it will mislead the next person grepping for
the enemy setup. `git rm` it.

### P43 — `Scripts/Utility/state.gd` is orphaned

`class_name State` is referenced by **nothing** after the enemy rewrite. It is a
byte-for-byte duplicate of `enemy_state.gd` (`class_name EnemyState`), which
replaced it.

There are now two near-identical enemy state bases plus the player's:

| Class | File | Used by |
| --- | --- | --- |
| `PlayerState` | `Scripts/Characters/Player/player_state.gd` | the 3 player states |
| `EnemyState` | `Scripts/Characters/Enemies/enemy_state.gd` | the 2 enemy states |
| `State` | `Scripts/Utility/state.gd` | **nothing** |

Delete `state.gd`. Unifying the remaining two is a design call — they differ only
in the signal name and in how states obtain their dependencies (the player states
use `$"../.."`; the enemy states use `get_parent().enemy`).

### P11 — Enemies apply gravity only in the idle state

`Enemy._physics_process()` still applies no gravity — only `EnemyIdle` does:

```gdscript
if not enemy.is_on_floor():
    enemy.velocity += enemy.get_gravity() * _delta
```

`EnemyCombat` handles the airborne case by transitioning back to idle instead, so
in practice enemies do fall and land. But gravity is a *state* behaviour rather
than a property of the body, which is unusual, and any future state that omits the
airborne check will leave the enemy floating.

**Verified:** the slime rests at `y = 0.500856`, the half-height of its 1×1×1 box
sitting on a floor slab whose top surface is `y = 0`. The old "slime hovers in
the void" symptom is resolved — the room gained a second floor slab at `x = -10`
that the spawn point now sits on.

Moving gravity into `Enemy._physics_process` (as the player does) would make it
impossible to forget.

### P21 — The `enemy` group count is global, and `on_enemy_killed` has no callers

The group fix itself **has landed** — `Slime.tscn`'s root node now carries
`groups=["enemy"]`, and a Slime is placed in `01_combat_room.tscn`. So
`enemies_remaining` is non-zero for the first time.

The two remaining halves of the old problem are P1 (nothing calls
`on_enemy_killed`) and P2 (the count is not scoped to the room). Both need
fixing together.

### P32 — The enemy is not on the `Enemy` physics layer

`Slime.tscn` sets **neither** `collision_layer` nor `collision_mask`, so the enemy
runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but nothing sets it.

- The player happens to mask layer 1, so the enemy blocks the player.
- The reverse is not true, so **the enemy walks straight through the player**.
- Any code that queries the `Enemy` layer — an attack hitbox, a homing
  projectile, a "find all enemies" query — will find nothing.

Set `collision_layer = 4` and `collision_mask = 125` on the slime root to match the
player's convention.

### P28 — The `set_references` convention is gone

The old enemy state machine located each enemy's `AnimationPlayer` and
`AbilityContainer` and injected them via a duck-typed `set_references()` call.
The rewrite removed that entirely, and with it the ability system. The new
convention is for each state to reach up one level:

```gdscript
func enter():
    enemy = get_parent().enemy
    player = get_tree().get_first_node_in_group("player")
```

That is one line shorter and does not require the machine to know what a state
needs. It does hard-code the state machine's position in the tree and the name of
its `enemy` member, which is the same trade-off the player states make with
`$"../.."`. Neither convention is enforced by the type system, so a mislocated
node fails at runtime rather than load time.

Worth noting for the record: the *old* `has_method("set_references")` guard could
not tell a state that had the method from one that did nothing — the same silent
failure mode as the save bridge. That is now moot, but it is why the injection
approach was abandoned.

---

## UI & flow

### P25 — The quit warning: implemented

*(was an empty stub in the previous pass)*

Resolved in `4a71fd0`. `show_warning()` is gone; `_on_quit_button_pressed` now
shows a real `QuitWarning` panel with the text *"Are you sure you want to quit? /
All progress during the run will be lost!"* and two wired buttons — **Go Back**
restores the button container, **Quit** returns to the main menu without saving.
See [P29](known-problems.md#p29--the-quit-warning-is-implemented-but-the-run-is-not-discarded-cleanly)
for what is still imperfect about it.

### P29 — The quit warning is implemented, but the run is not discarded cleanly

*(P25 from the previous pass — now largely fixed)*

`show_warning()` is no longer a stub. `_on_quit_button_pressed` shows a real
`QuitWarning` panel and returns:

```gdscript
func _on_quit_button_pressed() -> void:
    if RunManager.is_run_active:
        quit_warning.show()
        button_container.hide()
        return
    SaveManager.save_game(1)
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

The panel has real text, two labelled buttons, and all five signal connections
wired. `_ready()` now hides the warning and shows the button container, so the
default state is correct.

One thing is still off: `RunManager.is_run_active` is set `true` by
`start_new_run()` and **never reset**, and `_on_warning_quit_button_pressed` does
not clear it. So the warning is correct in the sense that it fires whenever a run
is in progress, but "in progress" is inferred purely from "has a run ever
started". There is no way back to `false` short of restarting the app.

Also note the discard path deliberately **does not save** — quitting mid-run
through the warning skips `SaveManager.save_game(1)` entirely, which is the
correct behaviour, but it means the quit button has two different save
behaviours depending on which panel you are on.

### P44 — `pause_menu.tscn` still has no `visible = false`

`a38d196` removed `visible = false` from the root `Control`. Harmless only because
`_ready()` calls `pause_menu.hide()` — but a frame exists where the overlay is
visible on boot, and any future path that shows the menu before `_ready` runs
will flash it. Restore `visible = false` alongside the existing `_ready()` hide;
belt and braces costs nothing.

The buttons are correctly re-parented under `ButtonContainer` and all five
connections are wired. The old orphaned `"Monek"` panel has been replaced by the
working `QuitWarning` panel.

### P26 — The door capsule radius fix was reverted

`e123347` narrowed the `Door3D` capsule from radius `1.0` to `0.2686` because a
radius of 1.0 made doors feel sticky to walk into. It has since been put **back**
to `1.0`. A `collision_mask = 2` `Area3D` with a 1.0 m capsule covers a
comfortably walkable area, which is presumably why it came back — but it is now a
documented regression rather than an open question.

### P34 — `PlayerInteractComponent._on_area_exited` is unconditional

```gdscript
func _on_area_exited(area: Area3D) -> void:
    current_interactable = null
    game_ui.hide_all()
```

It does not check whether the area that left is the one being tracked. With two
interactables in range, walking out of one hides the other's prompt and drops the
tracking for both.

Latent today — the shopkeeper is the only interactable — but it will bite as soon
as loot is added. Guard it:

```gdscript
func _on_area_exited(area: Area3D) -> void:
    if area != current_interactable:
        return
    current_interactable = null
    game_ui.hide_all()
```

### P35 — `RoomType.SHOP` has no rooms, and combat rooms rely on an enum default

- `RoomData.RoomType.SHOP` (3) is defined but **no shop room exists and it is
  never rolled**.
- The three combat `.tres` files **never set `room_type`** and rely on the enum
  defaulting to `COMBAT`. "Unset" and "combat" are indistinguishable, so a room
  with a typo in its type silently becomes a combat room rather than erroring.

---

## Housekeeping

### P36 — Item and resource housekeeping

- **`ItemData.name` shadows a well-known engine property.** `Resource` does not
  declare `name` today, so it works — but any code that later treats an
  `ItemData` as a node, or passes it where `Object.name` is expected, will be
  surprised. `display_name` is safer and cheap to rename now.
- **`Resources/Characters/Player/average_skeleton.tres` carries a stray
  `ext_resource`** to `equipment_data.gd` that it never uses.
- **Every save file lists `equipment_data.gd` as an `ext_resource`** even when no
  `EquipmentData` is present, because Godot writes the script dependency for the
  class rather than per instance. Harmless, but confusing when reading a file.
- **`RunManager.previous_room` is declared and never used.**
- **No licence file is bundled for KayKit.** Every other asset pack has one next
  to it. KayKit is CC0, but add the attribution before shipping.
- **Three empty directories** — `Scripts/Levels/`, `state/`,
  `Scenes/Utility/StateMachines/`. Git does not track empty directories, so they
  will not survive a fresh clone.
- **`State` and `PlayerState` are near-duplicates** — same signal shape, same four
  no-op virtuals. `State` additionally never declares `set_references()`. Worth
  consolidating.

---

## Resolved problems

Kept so the same ground is not covered twice. All verified in the working tree.

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| P12 | `PlayerData` → `PlayerStats`, fields renamed to `base_*`, three-layer base/bonus/total model | `9839d5a`, `e123347` | `Player` reduced to a single `player_stats` reference. Note this caused P5 |
| P11 (old) | `RoomType` duplicated in `room_data.gd` and `run_manager.gd` | `8263076` | `run_manager.gd` now uses `RoomData.RoomType` throughout; its enum copy is gone |
| P12 (old) | `SaveGame.gd` was the only PascalCase script | `8263076` | Renamed to `save_game.gd` as a proper git rename, `.uid` preserved |
| P2 (old) | `load_form_save_data` typo meant loading silently did nothing | `d4d2aec` | Renamed to `load_from_save_data`. The `has_method` guard that hid it is still there — see P9 |
| P10 (part) | `load_game()` ended in a bare `return false` | `8263076` | A `push_warning` was added. The message is still not useful — the open half is P10 |
| — | `01_combat_room.tscn` contained a second `Skellington`, spawning two players | `e123347` | Instance removed |
| — | Five of six rooms had no `SpawnPoint`, dropping the player to `Vector3.ZERO` | `e123347` | `SpawnPoint` added to all six real rooms |
| — | `base_room.tscn` template's marker was named `SpawnPosition`, not `SpawnPoint` | `a38d196` | Renamed. Copying the template no longer silently drops the player at the origin |
| — | `Door3D._on_body_entered` guarded with `and` instead of `or`, so an active door fired on any body | `e123347` | Changed to `or`, and `is_active = false` moved before the room-change request so a door cannot be double-entered |
| — | `interact_component.gd` had `var parent = Node3D` (assigning the *class*) filled in `_ready` | `e123347` | `interact()` now resolves the parent into a local |
| — | No node was in the `enemy` group, so every room cleared instantly | `a38d196` | `Slime.tscn` root now carries `groups=["enemy"]` and a Slime was placed in `01_combat_room.tscn`. The remaining halves are P1 and P2 |
| — | `EquipmentData` declared only seven differently-named bonuses (`bonus_health`, `bonus_stamina`) and `update_equipment_bonuses()` threw on the first item | `a38d196` | All nine `bonus_*` fields now match `PlayerStats` exactly. **Verified:** the sword yields `total_attack = 11.0` |
| — | `InventoryManager` had only a stub and a bare equipment dictionary | `a38d196` | `equip_item()`, `unequip_slot()`, `_is_valid_slot_for_item()` and `_unequip_to_storage()` added and verified working. `inventory` → `storage`, `max_inventory_slots` → `max_storage_slots` |
| — | No item resources existed; `Assets/KayKit Weapons/` was referenced by nothing | `a38d196` | `Resources/Items/Weapons/sword.tres` and `Scenes/Items/Weapons/01_sword.tscn` added. **Regression:** see P4 |
| — | `Assets/KayKit Weapons/` untracked | `8263076` | 95 files committed. **Regression:** `PlayerStats.inventory` is `@export`ed but nothing writes it — see P17 |
| — | `kanban_tasks_data.kanban` orphaned after the plugin swap | `e123347` | File deleted |
| P25 | Quit warning was an empty `pass` stub, discarding the run silently | `4a71fd0` | A real `QuitWarning` panel with "Go Back" / "Quit" buttons, correctly wired. Residual: `is_run_active` is never reset — see P29 |
| P11 (old) | Enemies had no gravity and the slime hovered in the void | `9bb0f8a` | Gravity moved into `EnemyIdle`, and `01_combat_room` gained a second floor slab under the spawn point. **Verified:** the slime now rests at `y = 0.5`. Applying gravity per-state rather than per-body is still fragile — see P11 |
| P33 (old) | `MeleeAttack` leaked its visual node; abilities were picked at random | `9bb0f8a` | Moot — the whole ability system was deleted in the rewrite. The visual-leak bug cannot recur while the code does not exist |

## The enemy AI rewrite

`9bb0f8a` ("enemy ai improved") replaced the previous enemy implementation. Worth
recording as a unit, because the rewrite was substantial and its new problems are
listed above:

| Deleted | Replaced by |
| --- | --- |
| `idle.gd` — wander, detect, transition to follow | `enemy_idle.gd` — stand still, apply gravity |
| `follow.gd` — chase with give-up conditions | `enemy_combat.gd` — `NavigationAgent3D` pathing |
| `attack.gd` — animation-gated ability execution | *nothing* |
| `ability_container.gd` | *nothing* |
| `enemy_ability.gd` | *nothing* |
| `melee_attack.gd` | *nothing* |
| `state.gd` (as the enemy base) | `enemy_state.gd` — now orphaned, see P43 |

Net effect: the enemy is simpler and reads better, and it now uses Godot's
navigation instead of hand-rolled distance checks. But it also lost the enemy's
entire behaviour vocabulary — detection, give-up, attack — and the replacement
introduced three new blockers (P38, P39, P40) plus a missing model (P41).

**The ability system is gone, not fixed.** Damage, attack animations, and
per-enemy attack selection no longer exist in any form. That is a larger gap than
before the rewrite, not a smaller one.

## Regressions

Fixes that were undone by a later commit. Worth calling out because they look
like open problems to anyone who remembers the earlier documentation.

| Fixed in | Undone by | Symptom |
| --- | --- | --- |
| `e123347` narrowed the `Door3D` capsule to `0.2686` | `a38d196` put it back to `1.0` | Doors feel sticky — [P26](#p26--the-door-capsule-radius-fix-was-reverted) |
| `e123347` set `visible = false` on the pause menu root | `a38d196` removed it | One frame of visible overlay on boot — [P44](#p44--pause_menutscn-still-has-no-visible--false) |
| `9839d5a` wired `populate_save_data` (no-op, but called) | `3aad97a` / `a38d196` commented out both sides | Saves now write nothing at all — [P3](#p3--the-save-system-never-writes-player-stats) |
| the slime had a model, trimesh collision, and animations | `9bb0f8a` replaced the scene with a grey box | The enemy has no visual and no animations — [P41](#p41--the-slime-scene-is-a-grey-box-placeholder) |

## Where the load checks stop

None of the above is caught by:

```bash
godot --headless --quit-after 120
godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
```

Both currently exit `0`. You will see three benign warnings — two stale-UID
warnings from `Slime_fbx.fbx`, and on a machine without a save,
`Savefile doesnt exist at: user://save_slot_1.tres` (which is P15 announcing
itself). See [Getting started](getting-started.md#what-these-checks-cannot-tell-you).
