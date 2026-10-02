# Known problems

Everything currently broken, ordered by how likely you are to trip over it.
Verified against `01bbb2b` (Godot 4.7.2). Runtime items were confirmed by
headless runs rather than by reading alone; those are marked **verified**.

> **How to read the numbering.** These are stable identifiers, not a sequence.
> They were inherited from an earlier register, so the order jumps (P1–P5, then
> P38, then P7…). Where an ID was reused across passes, the old one is noted.
> Grouped by area rather than by severity within each group.

> **A large batch closed in `5659325` and `01bbb2b`.** The save system, the
> equipment-to-stats wiring, room enemy counting and the missing `Enemy.speed`
> were all fixed. Roughly a third of this register moved to
> [Resolved problems](#resolved-problems). Two of the fixes changed the shape of
> the run: **no room scene contains an enemy any more**, and there is now **one
> save slot** with a version gate that erases saves on a version bump.

Items fixed since the last documentation pass have moved to
[Resolved problems](#resolved-problems).

---

## The five that will bite you first

| ID | Problem | Impact |
| --- | --- | --- |
| [P30a](#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing) | `add_item()` appends past the padded slots | `max_storage_slots` is decorative; the array is 20 nulls followed by N items |
| [P19](#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left) | No combat anywhere in the run | Every room clears on entry; there is nothing to fight |
| [P17](#p17--equipment-is-not-saved) | Equipment is not saved | Everything you equip is lost on quit |
| [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler) | `E` permanently raises max health | Corrupts the save file with real values |
| [P5](#p5--the-dash-writes-to-a-read-only-getter) | The dash writes to a read-only getter | Dash never changes speed |

---

## Gameplay blockers

### P19 — Nothing can kill anything, and no run room has an enemy left

This got **worse** in `5659325`, in a way that is easy to miss because it reads
as a cleanup.

The `Slime` instance was removed from `01_combat_room.tscn` and from `hub.tscn`.
**Verified:** the only scene in the project that instances `Slime.tscn` is
`devroom.tscn`, which is not referenced by anything.

So the run now has no combat at all. Every room's `BaseRoom._ready()` finds zero
`Enemy` children, calls `on_room_cleared()` immediately, and spawns doors. The
run is walkable from hub to boss and back — and completely empty.

Underneath that, the underlying gap is unchanged:

- There is **no health, no damage and no death** anywhere in the project.
  `PlayerStats.current_health` is written by nothing and there is no health
  system.
- The only removal path for an enemy is the debug block in
  `Enemy._physics_process`: `E` emits `killed` and `queue_free()`s the enemy,
  with no range check.
- `melee_visual_scene` and the entire ability system were deleted in the enemy
  AI rewrite.

To put an enemy back you need three things, in this order: restore a model and
animations to `Slime.tscn` ([P41](#p41--the-slime-scene-is-a-grey-box-placeholder)),
give it health and a damage entry point, and add a
`NavigationRegion3D` to the room it stands in
([P39](#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere)).

The room-clearing machinery itself is now correct and will work the moment an
enemy is present — see [Resolved: P1 and P21](#resolved-problems).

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

---

## Save system

### P15 — The player hardcodes a save slot and autoloads on every `_ready`

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()
```

Three consequences:

- **There is no "new game" path.** Every session reads
  `user://save_slot_1.tres` before the player touches an input, so a first-time
  player and a returning player are indistinguishable. A brand-new install logs a
  warning on every boot and carries on.
- **The slot is hardcoded to `1`,** and the pause menu's Quit writes to hardcoded
  `1` too. They agree by coincidence, not by design. (One slot is the current
  plan — see
  [Save & stats → One slot](save-and-stats.md#one-slot-by-design) — but the
  *choice* is not surfaced anywhere the player can act on it.)
- **It fires on *every* `_ready()`,** including the `R` reload key
  ([P23](#p23--r-reloads-the-scene-in-a-shipped-build)) and any future scene that
  instances a player.

There is also an ordering hazard: `Player._ready()` calls into `SaveManager`,
which does `get_tree().get_first_node_in_group("player")`. That resolves because
the player is already in the tree at its own `_ready`, but it means the save is
applied *before* `GameManager._ready()` has wired anything up.

**The version gate makes this worse.** A save whose `version` does not match
`SaveGame.CURRENT_VERSION` is refused, the player silently continues on the scene
defaults, and the next quit overwrites the file. A player on an old build loses
their save silently. See
[Save & stats → Version gate](save-and-stats.md#version-gate-and-what-it-does-to-your-players).

### P17 — Equipment is not saved

`InventoryManager.storage` and `.equipment` are `@export`ed now, which looks like
it should be enough. It is not: `@export` only matters if the object itself
reaches a `ResourceSaver`, and `InventoryManager` is a `Node` hanging off the
player. The save chain is

```
SaveGame → player_stats → inventory: Array[EquipmentData]
```

and **`nothing ever writes that array**. **Verified:** after a full boot, save
and reload cycle, `player_stats.inventory` is still empty, and a save written
from the live world contains no equipment at all.

`equipment` is a `Dictionary` keyed by enum ints and will not serialise as itself
either, so even if the manager were reachable the shape would need flattening.

The fix, plus the `id`-versus-path decision that goes with it, is in
[Finishing the inventory → persistence](inventory.md#step-4--populate-playerstatsinventory-and-save-equipment).

### P18 — Run progress is not part of the save

A **design** gap, so adding the `GameManager` bridge methods did not fix it.

`RunManager.current_depth` and `RunManager.current_room` are not in `GameData`,
and `RunManager` has no save bridge. A loaded save restores your stats but **not
your position in the dungeon**: `current_depth` falls back to `1` and
`LevelContainer` keeps the hub.

There is a visible symptom: the pause menu *does* save on Quit, so a player who
quits at depth 7 gets a valid-looking save file that silently puts them back in
the hub at depth 1. Persisting this needs a room **identifier** (path or stable
key), not a `RoomData` resource reference, or you will bake absolute `res://`
paths into every save.

The `R` reload key makes the same class of confusion worse mid-run: it
re-instantiates the player and shows the hub but does not touch `RunManager`, so
the run state silently disagrees with what is on screen.

### P22 — `PlayerStats.current_health` and `stats_changed` are orphaned

Two members of the stat block with nothing behind them:

- **`current_health: float = 10.0`** is a plain `var` — not `@export`ed, never
  saved, and **initialised to a hardcoded `10.0` rather than from
  `base_max_health`**. If `base_max_health` is 95 or a `+40` armour item is
  equipped, `current_health` is still `10.0`. Any real health work has to decide
  whether this is the source of truth or a cache of nothing.
- **`signal stats_changed` is declared on `PlayerStats` and never emitted.**
  `InventoryManager` declares its own identically named signal, which *is* emitted
  and *is* connected — but only to recompute bonuses, not to anything a UI could
  use.

If a HUD stat readout or an inventory screen is planned, this is the signal to
hang it on. Emit `PlayerStats.stats_changed` at the end of
`update_equipment_bonuses()` — then it covers both equipment changes and
`base_*` upgrades.

### P14 — Debug stat mutation shipped in the interact handler

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    if DebugUI.visible:
        player_stats.base_max_health += 5
        DebugUI.print(str(player_stats.base_max_health))
```

Every `E` press permanently raises max health by 5 and prints the running total.

**The guard does not gate it.** `DebugUI` is a `CanvasLayer` that is visible by
default and `debug_ui.tscn` never sets `visible = false`. The `~` key toggles
visibility, but it starts *on*, so the branch is taken from the first frame of a
normal build.

Because the pause menu saves on Quit, this writes into the save file. **Verified**
on a development machine: `user://save_slot_1.tres` reads
`base_max_health = 95.0` against a default of `10.0` — seventeen `E` presses.

Delete these two lines **before** you start verifying save round trips, or your
test data will be corrupted by the very act of testing it.

**The same pattern appears a second time** in `Enemy._physics_process`, where it
kills every enemy in the room on `E` with no range check:

```gdscript
func _physics_process(_delta: float) -> void:
    if DebugUI.visible:
        if Input.is_action_just_pressed("interact"):
            killed.emit()
            queue_free()
```

Because no run room contains an enemy ([P19](#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left)),
that one is currently unreachable outside `devroom` — but it is the only way to
kill anything, so removing it removes the only way to clear a room.

### P23 — `R` reloads the scene in a shipped build

```gdscript
if Input.is_action_just_pressed("reset"):
    get_tree().reload_current_scene()
```

Not in any menu, not gated behind a debug flag, live in a release build and
undocumented in-game.

It is also destructive in a way that is easy to miss while testing: reloading
re-instantiates the `Player`, whose `_ready()` calls `SaveManager.load_game(1)`
([P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready)), so
it silently discards unsaved stat changes — and it resets `RunManager.current_depth`
*visually* without touching `RunManager`'s state, so the hub comes back while the
run still thinks you are at depth 7.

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
`base_max_health`. With the interact handler on its normal path, dialogue and the
shopkeeper's animation can double-fire, and `Esc` can pause and immediately
unpause.

The same idiom is used in `Enemy._physics_process`, where it will kill an enemy
more than once per press.

### P6 — `SettingsManager` is entirely inert

`save_settings()` takes no parameters and unconditionally writes hardcoded `0.8`
and `true`. `load_settings()` reads both into locals — both now carrying an
`@warning_ignore("unused_variable")` — and then stops at the comment
`# Apply loaded values to AudioServer / DisplayServer here`. Nothing is ever
applied, and no menu button calls it — both menus print `"No Settings Yet"`.

The values it writes also contradict the fallbacks it reads (`1.0` / `false`), so
any future "apply on boot" code must not trust the file's contents. Collapse the
two default sets into one constant.

### P9 — The duck-typed bridge cannot tell a no-op from a no-op that works

Every bridge call is wrapped in a `has_method` guard:

```gdscript
if player and player.has_method("populate_save_data"):
    player.populate_save_data(snapshot.player_stats)
```

A `has_method` check can tell you whether a method **exists**. It cannot tell you
whether it **does anything**. Both methods exist and work today, but P3 was the
third distinct failure of this contract: the method was misspelled, then emptied,
then removed. Each time `save_game()` reported success.

There is no way for a caller to distinguish "wrote the stats" from "wrote
nothing". Once the contract settles, assert it in debug builds.

---

## Inventory & equipment

The full plan is in
[Finishing the inventory system](inventory.md). These are the specific defects.

### P30a — `add_item()` appends past the backpack, so `max_storage_slots` means nothing

**New in `01bbb2b`, and the most consequential inventory bug.**

`storage.resize(max_storage_slots)` pads the array with 20 nulls and
`_unequip_to_storage()` correctly fills the first null it finds. But the two
functions added or changed recently both use `storage.append(...)` instead:

```gdscript
func add_item(item: ItemData):
    if item:
        storage.append(item)

func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    ...
    if equipment[target_slot] != null:
        storage.append(equipment[target_slot])
```

**Verified:** with a freshly resized 20-slot `storage`, `add_item(sword)` leaves
`storage.size() == 21` and `storage[0] == null` — the item lands at **index 20**,
after all the padding. Add 25 items to the same manager and `size` is 45 with
**20 nulls still sitting at the front**. Equipping two items into the same slot
takes `size` from 20 to 21.

The array is "20 empty slots followed by N items". A UI that iterates `storage`
will render twenty blank slots before the first real one, and
`max_storage_slots` is not enforced on any path.

Fix: use `storage.find(null)` and write into the index, with a capacity check and
an explicit `-> bool`. See
[Finishing the inventory → Step 2](inventory.md#step-2--make-add_item--remove_item-the-real-backpack-api).

### P30b — `add_item()` returns `null`, and `equip_item()` throws on a null item

`add_item()` has no `return` statement and no `else`, so it yields `null` on
success *and* on failure. **Verified:** `add_item(null)` returns `null`. The
idiomatic caller is therefore wrong:

```gdscript
if not inventory.add_item(item):   # null is falsy -> ALWAYS reports failure
```

`equip_item()` has no `if item == null` guard, so a null reaches
`_is_valid_slot_for_item()`. **Verified:**

```
SCRIPT ERROR: Invalid access to property or key 'equipment_slot_type' on a base
object of type 'Nil'.
          at: InventoryManager._is_valid_slot_for_item (res://Scripts/Managers/inventory_manager.gd:55)
```

It returns `false` afterwards, but the error is logged every time. Together these
mean a pickup that fails to resolve its `ItemData` will both look like a failure
and spam the console.

### P30c — `equip_item()` does not remove the item from `storage`

**Verified:** `add_item(sword)` followed by `equip_item(sword, HAND)` leaves the
sword in `storage`. `equip_item` never touches `storage` for the incoming item, so
a pickup-and-equip flow must remove it itself. Forget, and the sword exists in
both places — two copies from one pickup.

`equip_item()` also lacks a rollback: it appends the displaced item and *then*
assigns the slot, so it cannot fail cleanly if storage is full. (Today it cannot
actually be full, because of P30a — which is exactly why the missing rollback is
not yet visible.)

### P30 — There is still no way to put an item into storage from gameplay

*Partially closed in `01bbb2b`: `add_item()` now exists. The rest of the gap is
unchanged.*

There is no pickup scene, no `remove_item()`, no drop path, and no
`RoomData.loot_table`. `BaseRoom` has `DoorSpawnMarkers` and a `SpawnPoint` and
nothing for items. `InteractComponent` works — the shopkeeper proves the contract
— but nothing implements `on_interact()` for an item.

`ItemData.is_stackable`, `max_stack_size` and `icon` are declared and unused, and
`description` is set on the sword but never displayed.

### P31 — No inventory UI and no item icons

There is no inventory screen, no stat readout, and no way to equip by hand.
`GameUI` is the obvious host and already has the show/hide helpers to copy.

Separately, **there are no item icons in the project.** `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas
source, but nothing imports or slices it. That is a prerequisite task, not a
polish task.

### P45 — `InventoryManager` carries two dead, stale `@onready` back-references

```gdscript
@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var player_stats: PlayerStats = player.player_stats
```

**Both are unused.** **Verified:** the manager's script variables are exactly
`player`, `player_stats`, `max_storage_slots`, `storage`, `equipment`, and
nothing in the project reads the first two.

`player_stats` is captured once at `_ready` and never refreshed, so after
`load_from_save_data()` swaps in a fresh `PlayerStats` it points at the
**discarded** object. Anyone who starts using it will apply bonuses to a
resource nobody reads.

`player` is also the ownership inversion the rest of the layer avoids: the player
owns its `PlayerStats`, the manager owns items. `apply_equipment_bonuses(stats)`
already takes the stats as an argument, which is the right shape. Delete both.

### P46 — `GameManager.game_data` is an unused export

```gdscript
@export var game_data: GameData      # -> Resources/game_data.tres
```

**Verified:** nothing reads or writes it. The bridge methods write into the
`GameData` **parameter** they are handed — which is the snapshot's own fresh
`GameData.new()` — and read run state from `accumulated_play_time`,
`enemies_killed_amount` and `enemies_killed_dict` on the node. The `.tres` is
loaded from disk and then ignored.

Two related gaps in the same layer:

- **`GameManager.enemies_killed()` has no callers.** It increments
  `enemies_killed_amount` and is never called.
- **`enemies_killed_dict` is only ever written by hand.** Nothing in the project
  produces a per-enemy-type kill tally.

So of the four `GameData` fields, `play_time` has a real source of truth and one
increment, `runs_beaten` has no producer at all
([P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever)), and the
two enemy-kill fields are dead. Delete the export and either wire the counters or
drop them.

---

## Enemies & rooms

### P38 — `EnemyCombat` throws every physics frame: degenerate `look_at`

**Half fixed in `5659325`, and the remaining half is now the only live error in
the enemy code.**

```gdscript
# Scripts/Characters/Enemies/enemy_combat.gd:20-21
enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.speed
```

`Enemy` now has `var speed = 10`, so the `Invalid access to property or key
'speed'` error is **gone**. The `look_at` error is not:

**Verified** — loading `devroom.tscn`, the one scene with a baked navmesh:

```
ERROR: Node origin and target are in the same position, look_at() failed.
   at: look_at_from_position (scene/3d/node_3d.cpp:1260)
   GDScript backtrace (most recent call last):
       [0] physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:20)
       [1] _physics_process (res://Scripts/Characters/Enemies/enemy_state_machine.gd:30)
```

one per physics frame, indefinitely.

`get_next_path_position()` returns the agent's own position wherever there is no
mesh to path on, so `look_at()` is called with the enemy's own location and
refuses. It is an independent defect in the same function and it fires **even in
`devroom.tscn`**, which is the scene that *does* have a navmesh — the agent is
parented under the region, so the two points coincide.

Note `speed` is a plain `var`, not an `@export`. It is not inspector-tunable and
not saved, which is fine for a scratch value but will need revisiting.

**Fix — guard both the `look_at` and the divide:**

```gdscript
enemy.nav_agent.set_target_position(player.global_position)
var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
var to_next := next_nav_point - enemy.global_position
to_next.y = 0.0
if to_next.length() > 0.01:                       # guard both look_at and the divide
    enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
    enemy.velocity = to_next.normalized() * enemy.speed
```

### P39 — No run room has a navigation mesh, so enemies cannot path anywhere

`Slime.tscn` has a `NavigationAgent3D` with **every setting at its default** — no
radius, height, avoidance, `path_desired_distance` or `target_desired_distance`,
and no `NavigationObstacle3D`.

A `NavigationRegion3D` with a baked `NavigationMesh` exists in exactly one place:
**`devroom.tscn`**. All six run room scenes under `Scenes/Levels/Rooms/` and the
hub have none.

`get_navigation_map()` returns the default world map (non-null), which is why the
calls do not throw — but there is no mesh in it. `get_next_path_position()`
returns the agent's own position, so the normalised velocity is `Vector3.ZERO`
even with `speed` fixed.

**Fix:** add a `NavigationRegion3D` on each room's floor with a baked
`NavigationMesh`, and set `target_desired_distance` so the enemy stops at the
player rather than trying to reach their exact position. `devroom.tscn` is the
working reference — region, baked mesh, and the geometry to bake from.

### P40 — The enemy state machine has no way back to combat

`Slime.tscn` sets `initial_state = NodePath("EnemyCombat")`. The **only**
`state_transitioned.emit` in the entire codebase is `EnemyCombat` → `"enemyidle"`,
triggered when the enemy is airborne.

Nothing ever emits `"enemycombat"`. Once the enemy lands and `EnemyIdle` zeroes
its velocity, it stays idle forever — and `EnemyIdle` never checks for the player,
it does not even use the `player` variable it assigns.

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

### P32 — The enemy is not on the `Enemy` physics layer

`Slime.tscn` sets **neither `collision_layer` nor `collision_mask`**, so the enemy
runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but nothing sets it.

- The player happens to mask layer 1, so the enemy blocks the player.
- The reverse is not true, so **the enemy walks straight through the player**.
- Any code that queries the `Enemy` layer — an attack hitbox, a homing
  projectile, a "find all enemies" query — will find nothing.

Set `collision_layer = 4` and `collision_mask = 125` on the slime root to match
the player's convention.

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

Moving gravity into `Enemy._physics_process` (as the player does) would make it
impossible to forget.

### P28 — The `set_references` convention is gone

The old enemy state machine located each enemy's `AnimationPlayer` and
`AbilityContainer` and injected them via a duck-typed `set_references()` call.
The rewrite removed that entirely, and with it the ability system. The new
convention is for each state to reach up one level:

```gdscript
func enter():
    enemy = get_parent().get_parent()
    player = get_tree().get_first_node_in_group("player")
```

That is one line shorter and does not require the machine to know what a state
needs. Note it no longer goes through the machine's public `enemy` member — it
skips the parent and takes the grandparent directly.

It does hard-code the state machine's position in the tree, which is the same
trade-off the player states make with `$"../.."`. Neither convention is enforced
by the type system, so a mislocated node fails at runtime rather than load time.

Worth noting for the record: the *old* `has_method("set_references")` guard could
not tell a state that had the method from one that did nothing — the same silent
failure mode as the save bridge. That is now moot, but it is why the injection
approach was abandoned.

### P47 — Room generation cannot reach the hub, and the generator has dead members

Two related gaps in `RunManager`:

- **`RoomType.HUB` (5) exists and is unreachable.** `Hub.tres` was added to
  `room_pool` in `5659325`, but nothing ever requests it. `start_new_run()` picks
  from `COMBAT` only, and `_roll_weighted_type()` returns `COMBAT`, `TREASURE` or
  `ELITE` only. So a room type is in the pool that the generator cannot select.
- **`previous_room` is declared and never used.** No read, no write.
- **`get_next_choices()` cannot fail.** It retries 20 times and returns whatever it
  has; a pool with fewer rooms of the rolled type than `count` silently yields
  fewer doors and the remaining spawn markers stay empty.

`Door3D` picked up two dead members in the same commit:
`@onready var hub_room: RoomData` (an `@onready` var with no assignment — which
resolves to `null` and reads as a mistake) and `var is_final_door: bool`, set when
`RunManager.current_depth == RunManager.max_depth` and read by nobody. The
`is_final_door` flag looks like the start of a win condition
([P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever)); finish it
or delete it.

---

## UI & flow

### P29 — The quit warning works, but the run is not discarded cleanly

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
visible on boot, and any future path that shows the menu before `_ready` runs will
flash it. Restore `visible = false` alongside the existing `_ready()` hide.

The buttons are correctly re-parented under `ButtonContainer` and all five
connections are wired. The old orphaned `"Monek"` panel has been replaced by the
working `QuitWarning` panel.

### P34 — `PlayerInteractComponent._on_area_exited` is unconditional

```gdscript
func _on_area_exited(area: Area3D) -> void:
    current_interactable = null
    game_ui.hide_all()
```

It does not check whether the area that left is the one being tracked. With two
interactables in range, walking out of one hides the other's prompt and drops the
tracking for both.

Latent today — the shopkeeper is the only interactable — but it will bite the
moment a loot pickup is added, which is the first step of
[finishing the inventory](inventory.md#step-5--give-items-a-way-into-the-world).
Guard it:

```gdscript
func _on_area_exited(area: Area3D) -> void:
    if area != current_interactable:
        return
    current_interactable = null
    game_ui.hide_all()
```

### P35 — `RoomType.SHOP` and `RoomType.HUB` have no reachable rooms

- `RoomType.SHOP` (3) is defined but **no shop room exists and it is never rolled**.
- `RoomType.HUB` (5) has `Hub.tres` in the pool but the generator cannot select
  it — see [P47](#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).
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
- **No licence file is bundled for KayKit.** Every other asset pack has one next
  to it. KayKit is CC0, but add the attribution before shipping.
- **Three empty directories** — `Scripts/Levels/`, `state/`,
  `Scenes/Utility/StateMachines/`. Git does not track empty directories, so they
  will not survive a fresh clone.
- **`State` and `EnemyState` are near-duplicates** — same signal shape, same four
  no-op virtuals. Worth consolidating.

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
use `$"../.."`; the enemy states use `get_parent().get_parent()`).

### P5 — The dash writes to a read-only getter

```gdscript
func enter():
    stats = player.player_stats
    normal_speed = stats.total_move_speed   # 10.0, correct read
    stats.total_move_speed = dash_speed     # silently does nothing
```

**One bug.** `total_move_speed` is a getter-only property on `PlayerStats`
(`get: return base_move_speed + bonus_move_speed`). GDScript has no setter for it,
and assigning to it — with dot syntax or with `set()` — is **silently ignored**:
no error, no warning.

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
field, so a dash that wrote to it would permanently upgrade the character on every
dash.

> **Not a bug: dashing requires momentum.** `PlayerIdle` has no `dash` check, and
> that is intentional — pressing `Shift` at a standstill is meant to do nothing.
> `dash_speed = 30` and `dash_time = 2` are placeholder tuning and were never the
> problem.

**Fix:** do **not** write to `total_move_speed`, and do **not** write to
`base_move_speed`. Give `Player` a `speed_multiplier` that `get_input()` applies,
and have `PlayerDash` set and clear it. See
[Player → PlayerDash](player.md#playerdash).

### P26 — The door capsule radius fix was reverted

`e123347` narrowed the `Door3D` capsule from radius `1.0` to `0.2686` because a
radius of 1.0 made doors feel sticky to walk into. It has since been put **back**
to `1.0`. A `collision_mask = 2` `Area3D` with a 1.0 m capsule covers a
comfortably walkable area, which is presumably why it came back — but it is now a
documented regression rather than an open question.

---

## Resolved problems

Kept so the same ground is not covered twice. All verified in the working tree.

### Closed in `5659325` / `01bbb2b`

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| P1 | `01_combat_room` was an inescapable dead end | `5659325`, `01bbb2b` | Two fixes at once: `BaseRoom._ready()` now connects `Enemy.killed` to `on_enemy_killed()`, **and** the `Slime` was removed from the room. The machinery works; the room simply has no enemy in it — see [P19](#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left) |
| P2 | Room enemy counting raced the room being freed | `5659325` | `find_children("*", "Enemy", true, false)` scopes the query to the room instead of querying the whole tree |
| P3 | The save system never wrote player stats | `01bbb2b` | `Player.populate_save_data()` restored, copying field by field *into* the parameter; the call site in `SaveManager.save_game()` re-enabled. **Verified:** `base_attack = 42.0` reaches the file |
| P4 | Equipping an item changed no stats | `5659325`, `01bbb2b` | `get_equipped_items()` / `apply_equipment_bonuses()` added, `Player._on_inventory_changed()` connected to `stats_changed`. **Verified:** the sword yields `total_attack = 11.0` |
| P4 (data loss) | `equip_item()` silently destroyed the displaced item | `01bbb2b` | The displaced item is appended to storage. **Verified:** ring `a` survives being replaced by ring `b` |
| P7 | `version` was never validated and never even written | `01bbb2b` | `SaveGame.CURRENT_VERSION = 4` with a deliberately different `@export` default, and a gate in `load_game()`. **Verified:** real saves contain `version = 4` |
| P8 | Player and `SaveManager` shared one `PlayerStats` after a load | `01bbb2b` | `load_from_save_data()` calls `duplicate(true)`. Slots no longer alias |
| P10 | A corrupt save failed almost silently | `01bbb2b` | All three failure paths now name the file: `"No save at: …"`, `"Not a SaveGame: …"`, and the version-mismatch message |
| P13 | `GameData` was never populated | `5659325`, `01bbb2b` | Both `GameManager` bridge methods added; `play_time` accumulated in `_process`. **Verified:** a real save carries `play_time`, `enemies_killed_amount` and `enemies_killed_dict`. Residual: P46 |
| P16 | `get_total_stat_bonuses()` was a redundant dead stub | `01bbb2b` | Deleted rather than finished — `PlayerStats.update_equipment_bonuses()` does the job with real types |
| P21 | The `enemy` group count was global and `on_enemy_killed` had no callers | `5659325` | Superseded by the P1/P2 fix: rooms count `Enemy` descendants and connect the signal |
| P22 (part) | `total_iframes` was `float` while `base_/bonus_iframes` were `int` | `01bbb2b` | `total_iframes` is now `int`. **Verified:** `typeof` reports `int` |
| P38 (part) | `EnemyCombat` threw `Invalid access to property or key 'speed'` every frame | `5659325` | `var speed = 10` added to `Enemy`. The `look_at` error on the line above remains — see [P38](#p38--enemycombat-throws-every-physics-frame-degenerate-look_at) |
| P37 (part) | Four unbridged inventory containers | `5659325` | `Player.inventory` is now the `InventoryManager` node reference. Down from four containers to two. The dead `PlayerStats.inventory` is the remaining half |

### Closed earlier

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| P12 | `PlayerData` → `PlayerStats`, fields renamed to `base_*`, three-layer base/bonus/total model | `9839d5a`, `e123347` | `Player` reduced to a single `player_stats` reference. Note this caused P5 |
| P11 (old) | `RoomType` duplicated in `room_data.gd` and `run_manager.gd` | `8263076` | `run_manager.gd` now uses `RoomData.RoomType` throughout; its enum copy is gone |
| P12 (old) | `SaveGame.gd` was the only PascalCase script | `8263076` | Renamed to `save_game.gd` as a proper git rename, `.uid` preserved |
| P2 (old) | `load_form_save_data` typo meant loading silently did nothing | `d4d2aec` | Renamed to `load_from_save_data`. The `has_method` guard that hid it is still there — see P9 |
| P10 (part) | `load_game()` ended in a bare `return false` | `8263076` | A `push_warning` was added. Since extended in `01bbb2b` |
| — | `01_combat_room.tscn` contained a second `Skellington`, spawning two players | `e123347` | Instance removed |
| — | Five of six rooms had no `SpawnPoint`, dropping the player to `Vector3.ZERO` | `e123347` | `SpawnPoint` added to all six real rooms |
| — | `base_room.tscn` template's marker was named `SpawnPosition`, not `SpawnPoint` | `a38d196` | Renamed. Copying the template no longer silently drops the player at the origin |
| — | `Door3D._on_body_entered` guarded with `and` instead of `or`, so an active door fired on any body | `e123347` | Changed to `or`, and `is_active = false` moved before the room-change request so a door cannot be double-entered |
| — | `interact_component.gd` had `var parent = Node3D` (assigning the *class*) filled in `_ready` | `e123347` | `interact()` now resolves the parent into a local |
| — | No node was in the `enemy` group, so every room cleared instantly | `a38d196` | `Slime.tscn` root carries `groups=["enemy"]`. Rooms now count `Enemy` by class instead, so the group is vestigial |
| — | `EquipmentData` declared only seven differently-named bonuses and `update_equipment_bonuses()` threw | `a38d196` | All `bonus_*` fields now match `PlayerStats` exactly. `life_steal` added later, taking the count to ten |
| — | `InventoryManager` had only a stub and a bare equipment dictionary | `a38d196` | `equip_item()`, `unequip_slot()`, `_is_valid_slot_for_item()`, `_unequip_to_storage()` added |
| — | No item resources existed; `Assets/KayKit Weapons/` was referenced by nothing | `a38d196` | `Resources/Items/Weapons/sword.tres` and `Scenes/Items/Weapons/01_sword.tscn` added |
| — | `Assets/KayKit Weapons/` untracked | `8263076` | 95 files committed |
| — | `kanban_tasks_data.kanban` orphaned after the plugin swap | `e123347` | File deleted |
| P25 | Quit warning was an empty `pass` stub, discarding the run silently | `4a71fd0` | A real `QuitWarning` panel with "Go Back" / "Quit" buttons, correctly wired. Residual: P29 |
| P11 (old) | Enemies had no gravity and the slime hovered in the void | `9bb0f8a` | Gravity moved into `EnemyIdle`, and `01_combat_room` gained a second floor slab under the spawn point |
| P33 (old) | `MeleeAttack` leaked its visual node; abilities were picked at random | `9bb0f8a` | Moot — the whole ability system was deleted in the rewrite |

## The enemy AI rewrite

`9bb0f8a` ("enemy ai improved") replaced the previous enemy implementation. Worth
recording as a unit, because the rewrite was substantial:

| Deleted | Replaced by |
| --- | --- |
| `idle.gd` — wander, detect, transition to follow | `enemy_idle.gd` — stand still, apply gravity |
| `follow.gd` — chase with give-up conditions | `enemy_combat.gd` — `NavigationAgent3D` pathing |
| `attack.gd` — animation-gated ability execution | *nothing* |
| `ability_container.gd` | *nothing* |
| `enemy_ability.gd` | *nothing* |
| `melee_attack.gd` | *nothing* |
| `state.gd` (as the enemy base) | `enemy_state.gd` — still has an orphan twin, see P43 |

The enemy is simpler and reads better, and it uses Godot's navigation instead of
hand-rolled distance checks. But it lost the enemy's entire behaviour vocabulary
— detection, give-up, attack — and the replacement has three open blockers
([P38](#p38--enemycombat-throws-every-physics-frame-degenerate-look_at),
[P39](#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere),
[P40](#p40--the-enemy-state-machine-has-no-way-back-to-combat)) plus a missing
model ([P41](#p41--the-slime-scene-is-a-grey-box-placeholder)).

**The ability system is gone, not fixed.** Damage, attack animations, and
per-enemy attack selection no longer exist in any form.

## Regressions

Fixes that were undone by a later commit. Worth calling out because they look like
open problems to anyone who remembers the earlier documentation.

| Fixed in | Undone by | Symptom |
| --- | --- | --- |
| `e123347` narrowed the `Door3D` capsule to `0.2686` | `a38d196` put it back to `1.0` | Doors feel sticky — [P26](#p26--the-door-capsule-radius-fix-was-reverted) |
| `e123347` set `visible = false` on the pause menu root | `a38d196` removed it | One frame of visible overlay on boot — [P44](#p44--pause_menutscn-still-has-no-visible--false) |
| `9839d5a` wired `populate_save_data` (no-op, but called) | `3aad97a` / `a38d196` commented out both sides | Saves wrote nothing at all — **now fixed** in `01bbb2b`, see [Resolved problems](#resolved-problems) |
| the slime had a model, trimesh collision, and animations | `9bb0f8a` replaced the scene with a grey box | The enemy has no visual and no animations — [P41](#p41--the-slime-scene-is-a-grey-box-placeholder) |
| `a38d196` padded `storage` to `max_storage_slots` so `find(null)` worked | `01bbb2b` added `add_item()` / displacement paths using `append()` | The padding is bypassed and the cap is unenforced — [P30a](#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing) |

## Where the load checks stop

None of the above is caught by:

```bash
godot --headless --quit-after 120
godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
```

Both currently exit `0`. See
[Getting started](getting-started.md#what-these-checks-cannot-tell-you) for what
that does and does not prove.