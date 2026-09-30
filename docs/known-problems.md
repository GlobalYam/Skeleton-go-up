# Known problems

Everything currently broken, ordered by how likely you are to trip over it.
Verified against branch `Inventory` / `a38d196` (Godot 4.7.2). Runtime items were
confirmed by headless runs rather than by reading alone; those are marked
**verified**.

Items fixed since the last documentation pass have moved to
[Resolved problems](#resolved-problems).

> ### About the P-numbers
>
> The IDs are **stable identifiers, not a sequence.** They were inherited from an
> earlier register, so the numbering jumps around (P1–P5, then P20, P19, P6…) and
> a few IDs were reused across passes. Where a problem was renumbered in this
> pass, the old ID is noted in its heading — for example *"was P17"* — so old
> links and commit messages still resolve. One ID from the previous register
> (P13, the orphaned inventory layer) was retired into [Resolved problems](#resolved-problems),
> because `a38d196` fixed the naming mismatch that made it unrunnable.

---

## The five that will bite you first

| ID | Problem | Impact |
| --- | --- | --- |
| [P1](#p1--01_combat_room-is-a-dead-end) | `01_combat_room` can never be cleared | ~1/3 of combat rooms are dead ends — the run is unfinishable |
| [P2](#p2--room-enemy-counting-counts-the-room-being-freed) | Room enemy count is global, not per-room | An empty room can inherit a count and never spawn doors |
| [P3](#p3--the-save-system-never-writes-player-stats) | Player stats are never written to a save | Every stat is lost on a fresh install |
| [P4](#p4--equipping-an-item-changes-no-stats) | Equipping changes nothing | The equipment system has no effect on gameplay |
| [P5](#p5--the-dash-writes-to-a-read-only-getter-and-cannot-start-from-idle) | The dash is a silent no-op and cannot start from idle | Movement ability silently absent |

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

### P5 — The dash writes to a read-only getter, and cannot start from idle

*(was P16; the failure mode has changed twice)*

Two independent bugs.

**The speed write is silently discarded.** `total_move_speed` is a getter-only
property on `PlayerStats`. Assigning to it — with dot syntax or with `set()` — is
**silently ignored**: no error, no warning.

```gdscript
func enter():
    stats = player.player_stats
    normal_speed = stats.total_move_speed   # 10.0, correct read
    stats.total_move_speed = dash_speed     # silently does nothing
```

**Verified** by driving the real state machine:

```
[S4] pressed dash
[S4] total_move_speed = 10.0  (dash_speed=30)
[S4] base_move_speed  = 10.0
[S5] PlayerDash.normal_speed = 10.0
[S5] PlayerDash.dash_timer   = 2.0
[S5] base_move_speed  = 10.0  (unchanged — good, a saved field was not corrupted)
```

The state *is* entered and exited correctly, `dash_timer` reaches `dash_time`, and
the skeleton spins. Movement speed never changes. `Player.get_input()` keeps
reading `10.0`.

**It cannot be started from a standing state.** `PlayerIdle` has no `dash` check —
only `PlayerMove` does. **Verified:** pressing `Shift` while stationary leaves the
state at `PlayerIdle` and changes nothing.

So the dash is currently a cosmetic 0.2 s spin that you cannot trigger unless you
are already moving. `dash_speed = 30` and `dash_time = 2` are unchanged
placeholder values and were never the problem.

**Fix:** do **not** write to `total_move_speed`, and do **not** write to
`base_move_speed` — it is a saved field, so a dash that modified it would
permanently upgrade the character on every dash. Give `Player` a
`speed_multiplier` that `get_input()` applies, and have `PlayerDash` set and clear
it. See [Player → PlayerDash](player.md#playerdash).

Add the `dash` check to `PlayerIdle` as well, or gate entry so a dash can start
from rest.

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
[P11](#p11--enemies-have-no-gravity-so-the-slime-hovers-outside-the-room).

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

### P11 — Enemies have no gravity, so the slime hovers outside the room

`Enemy._physics_process()` calls `move_and_slide()` and nothing else — no
`get_gravity()`, unlike the player. So `velocity.y` stays `0.0` forever and the
body never falls.

The slime in `01_combat_room.tscn` is placed at `(-10.73, 0, -0.98)`, and the
room's floor is a **10×10** `CSGBox3D` — half-extent 5. The spawn point is
therefore outside the floor entirely.

**Verified:** after 1.3 s of simulation the slime's `global_position` is still
`(-10.73, 0.0, -0.98)`. It hovers in mid-air beside the room and wanders around
in the void.

**Fix:** add gravity to `enemy_base._physics_process`, and move the slime inside
the floor.

### P21 — The `enemy` group count is global, and `on_enemy_killed` has no callers

The group fix itself **has landed** — `Slime.tscn`'s root node now carries
`groups=["enemy"]`, and a Slime is placed in `01_combat_room.tscn`. So
`enemies_remaining` is non-zero for the first time.

The two remaining halves of the old problem are P1 (nothing calls
`on_enemy_killed`) and P2 (the count is not scoped to the room). Both need
fixing together.

### P32 — The slime is not on the `Enemy` physics layer

`Slime.tscn` sets **neither** `collision_layer` nor `collision_mask`, so the slime
runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but nothing sets it.

- The player happens to mask layer 1, so the slime blocks the player.
- The reverse is not true, so **the slime walks straight through the player**.
- Any future code that queries the `Enemy` layer — an attack hitbox, a homing
  projectile, a "find all enemies" query — will find nothing.

Set `collision_layer = 4` and `collision_mask = 125` on the slime root to match the
player's convention.

### P33 — Enemy abilities are picked at random, and the melee visual leaks

- `AbilityContainer.get_ability()` returns a uniformly random ability. The file
  carries `#TODO: Make the abilities weighted`. The container's own
  `cooldown_timer` export is never read — the per-ability cooldown is what
  actually governs timing.
- `MeleeAttack.melee_visual_scene` is unassigned in `Slime.tscn`, so `execute()`
  takes the early-return branch and the attack currently has no visual and no
  effect. When the export *is* assigned, nothing ever calls `queue_free()` on the
  instance, so **every swing leaks a node** into `get_tree().current_scene`.
- `EnemyAttack.enter()` dereferences `ability_container` without a null check. A
  scene with an `Attack` state and no `AbilityContainer` throws on entry.

### P28 — `set_references` is duck-typed and fails silently if a state omits it

`enemy_state_machine.gd` does:

```gdscript
if child.has_method("set_references"):
    child.set_references(enemy, anim_player, ability_container)
```

`State` does not declare `set_references`, so a state that forgets to implement it
is skipped with no warning — then throws a null dereference the first time it
touches `enemy` or `anim_player`. Add `set_references()` to the `State` base as a
no-op so the contract is visible in the type.

---

## UI & flow

### P25 — The quit warning is an empty stub, and `is_run_active` is never reset

```gdscript
func _on_quit_button_pressed() -> void:
    if RunManager.is_run_active:
        show_warning()          # `pass`
    SaveManager.save_game(1)
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

`show_warning()` is empty, so quitting mid-run **silently throws the run away**.
`RunManager.is_run_active` is set `true` by `start_new_run()` and **never reset**,
so once a run has started the flag is true forever and the warning path is always
taken (to no effect).

The intended dialog is half-built in `pause_menu.tscn`: a `Panel` containing a
`RichTextLabel` reading `"Monek"` and two unnamed buttons, with no script
attached. `RunManager.previous_room` is declared and never assigned, which suggests
an intent to offer "return to the previous room" that was never implemented.

### P29 — `pause_menu.tscn` lost its `visible = false` and has an orphaned panel

Two changes in `a38d196` to the pause menu scene:

- **`visible = false` was removed from the root.** Harmless only because `_ready()`
  calls `pause_menu.hide()` — but it means a frame exists where the overlay is
  visible on boot, and any future path that shows the menu before `_ready` runs
  will flash it.
- The three buttons were re-parented into a new `ButtonContainer` `VBoxContainer`,
  and an orphaned `Panel` / `"Monek"` `RichTextLabel` / two unnamed buttons were
  added with no script attached. The signal connections were correctly updated to
  the new paths.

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

## Regressions introduced after the last docs pass

Three fixes were undone by `a38d196`. Worth calling out because they will look
like open problems to anyone who remembers the earlier documentation.

| Fixed in | Undone by | Symptom |
| --- | --- | --- |
| `e123347` narrowed the `Door3D` capsule to `0.2686` | `a38d196` put it back to `1.0` | Doors feel sticky — [P26](#p26--the-door-capsule-radius-fix-was-reverted) |
| `e123347` set `visible = false` on the pause menu root | `a38d196` removed it | One frame of visible overlay on boot — [P29](#p29--pause_menutscn-lost-its-visible--false-and-has-an-orphaned-panel) |
| `9839d5a` wired `populate_save_data` (no-op, but called) | `3aad97a` / `a38d196` commented out both sides | Saves now write nothing at all — [P3](#p3--the-save-system-never-writes-player-stats) |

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
