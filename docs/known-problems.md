# Known problems

Everything currently broken, ordered by how likely you are to trip over it.

Verified against branch `Inventory` at HEAD `a713c93` (*Implement room loot
spawning*) on Godot 4.7.2. Runtime items were confirmed by headless runs rather
than by reading alone; those are marked **verified**.

> **How to read the numbering.** These are stable identifiers, inherited from an
> earlier register, so the order jumps (P1–P5, then P38, then P7…). Where an ID was
> reused across passes, the old one is noted. Grouped by area rather than by
> severity within each group.
>
> An entry moves to [Resolved problems](#resolved-problems) when it is fixed, and
> keeps its number so old references still resolve.

---

## Status summary

**Fixed** — these were open for several passes:

| Was | Now |
| --- | --- |
| [P5](#p5--the-dash-writes-to-a-read-only-getter) — dash never changed speed | Fixed in `bd0575e`; the dash writes `bonus_move_speed` |
| [P30a](#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing) — capacity unenforced | Fixed in `db7773e`; **verified**: 25 attempts, 20 accepted |
| [P30b](#p30b--add_item-returns-null-and-equip_item-throws-on-a-null-item) — `add_item()` returned `null`, `equip_item()` threw | Fixed in `db7773e` |
| [P30c](#p30c--equip_item-does-not-remove-the-item-from-storage) — duplicates on pickup-and-equip | Fixed |
| [P45](#p45--inventorymanager-carries-two-dead-stale-onready-back-references) | Dead `@onready` back-references deleted |
| [P56](#p56--inventorymanager_ready-crashes-without-a-player-in-the-tree) | Same fix; the manager instantiates anywhere now |
| [P51](#p51--equipping-while-the-backpack-is-full-destroys-the-item) | **Fixed** — the capacity check is above the first mutation |
| [P34](#p34--playerinteractcomponent_on_area_exited-is-unconditional) | **Fixed** — guarded on `area != current_interactable` |
| [P24](#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once) | **Fixed** — `event.is_action_pressed("interact")` |
| [P44](#p44--pause_menutscn-relies-on-its-instancer-to-start-hidden) — no `visible = false` | `game_ui.tscn` sets it on the instance; downgraded to a code-health note |
| [P36](#p36--item-and-resource-housekeeping) — `ItemData.name` shadowed an engine property | Renamed to `item_name` in `a38d196` |
| [P57](#p57--item_pickup_player_inventory-returns-null) — reach-up was a stub | **Fixed** — a pickup can be collected |
| [P58](#p58--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node) — `extends Area2D` | **Fixed** — now `Area3D` |
| [P60](#p60--the-area-entered-handler-on-hitboxcomponent-is-typed-area2d) — 2D param | **Fixed** — now `Area3D` |
| [P61](#p61--the-treasure-rooms-item-marker-is-misspelled) — singular marker name | **Fixed** — renamed to `ItemSpawnMarkers` |
| [P62](#p62--item-spawners-are-collected-and-never-used) — no spawn function | **Partly fixed** — `_spawn_room_loot()` written; see P67, P68, P69 |

**Newly found** — none of these were documented before:

| ID | Problem | Impact |
| --- | --- | --- |
| [P59](#p59--hurtbox-calls-a-healthcomponent-method-that-does-not-exist) | `health_component.damage(attack)` vs `take_damage(float)` | Throws on first contact |
| [P63](#p63--01swordtres-points-at-a-scene-that-no-longer-exists) | `weapon_scene` → a deleted file | **The sword resource will not load at all.** The game still boots clean |
| [P64](#p64--the-has_method-guard-makes-the-interact-contract-silent) | Guard added to `InteractComponent.interact()` | A missing `on_interact()` now fails **silently** |
| [P65](#p65--current_interactable-is-never-cleared-after-an-interaction) | The null assignment is commented out | One interactable triggers repeatedly; prompt never returns |
| [P66](#p66--an-empty-itempickup-is-parented-to-the-shopkeeper) | Second `InteractComponent` with no `item` | Shadows the shopkeeper's prompt; may block dialogue |
| [P67](#p67--_spawn_room_loot-is-never-called) | `_spawn_room_loot()` has no caller | **No room ever spawns a pickup** |
| [P68](#p68--room-loot-assigns-item-after-add_child) | `item` assigned after `add_child()` | Spawned pickups have an **empty model** |
| [P69](#p69--no-roomdata-resource-sets-a-loot-table) | `loot_table` empty on all ten resources | A correct spawn would still return early |
| [P70](#p70--nine-room-scenes-have-no-item-spawn-markers) | 9 of 11 scenes lack the container | Those rooms can never hold loot |
| [P52](#p52--the-attack-input-is-bound-to-a-nonexistent-device) | `attack` is bound to `device=16` | **The player cannot attack at all.** The whole combat layer is unreachable |
| [P53](#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies) | `HealthComponent` has an empty death branch and ignores `PlayerStats` | Nothing dies; equipment health bonuses do nothing |
| [P55](#p55--enemyattack-never-deals-damage) | `EnemyAttack` stands still for 3 seconds | Enemies can be approached but never hurt |
| [P48](#p48--run-depth-increments-twice-per-room-entry) | Two doors in one frame → depth +2, two rooms in one frame | Run length is wrong; a room is created and destroyed unseen |
| [P49](#p49--three-combat-rooms-name-their-spawn-marker-spawnposition) | Rooms 04/05/06 use `SpawnPosition` | Player is dumped at the world origin on entry |
| [P50](#p50--the-door-activation-delay-permanently-strands-a-door-you-are-already-inside) | `body_entered` is dropped during the 0.5 s arm window | A door can be permanently inert |
| [P54](#p54--movement-is-rotated-45-degrees-from-the-world-axes) | All input directions are 45°-rotated | Works with the fixed camera; breaks the moment the camera moves |

> **A pickup can now be collected, but none ever appears.** The reach-up works and
> the layers are correct, so the interaction chain is sound end to end. What is missing
> is the *spawn* side: `_spawn_room_loot()` has no caller
> ([P67](#p67--_spawn_room_loot-is-never-called)), it assigns `item` too late
> ([P68](#p68--room-loot-assigns-item-after-add_child)), no `RoomData` has a loot table
> ([P69](#p69--no-roomdata-resource-sets-a-loot-table)), and nine of eleven room scenes
> have no markers at all ([P70](#p70--nine-room-scenes-have-no-item-spawn-markers)).
>
> **The project loads clean and exits 0 throughout**, including with
> [P63](#p63--01swordtres-points-at-a-scene-that-no-longer-exists) — the sword resource
> fails to load, but nothing in the boot path touches it. Headless checks cannot tell
> you any of this.

---

## The five that will bite you first

| ID | Problem | Impact |
| --- | --- | --- |
| [P52](#p52--the-attack-input-is-bound-to-a-nonexistent-device) | `attack` bound to a nonexistent device | Nothing can be attacked, ever |
| [P48](#p48--run-depth-increments-twice-per-room-entry) | Depth +2 and two rooms per entry | The run's shape is wrong |
| [P14](#p14--debug-stat-mutation-ships-in-the-interact-handler) | `E` permanently raises max health | Corrupts the save file with real values |
| [P53](#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies) | Nothing dies | An enemy at `-4` health still blocks the room |
| [P49](#p49--three-combat-rooms-name-their-spawn-marker-spawnposition) | Wrong spawn marker name in 3 of 10 rooms | Player spawns in the wrong place |

---

## Combat

### P52 — The attack input is bound to a nonexistent device

**New. The single highest-impact defect in the project: one number in
`project.godot` makes the entire combat layer unreachable.**

Every action in `[input]` is bound with `"device":-1` ("all devices") except
`attack`, which is bound with `"device":16`:

```ini
attack={
"deadzone": 0.2,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":16,
  "window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,
  "meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":32,"key_label":0,...)]
}
```

Real keyboard events arrive on device `0`. **Verified** by feeding a synthetic key
event through `Input.parse_input_event()` and asking the InputMap:

```
move_forward keycode=87  device=-1
attack      keycode=32  device=16
interact    keycode=69  device=-1

is_action_just_pressed('attack')       after Space down = false
is_action_pressed('attack')            after Space down = false
is_action_just_pressed('move_forward') after W down    = true
```

So `PlayerIdle.physics_update()` and `PlayerMove.physics_update()` never see the
action, `Player.attack()` is never called, and the whole
`Weapon` → `Attack` → `HealthComponent` chain is dead code in a real session. No
error is logged at any point.

**Fix — change `16` to `-1`:**

```ini
attack={
"deadzone": 0.2,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,
  ...,"physical_keycode":32,...)]
}
```

**Verified** that everything underneath works once you call `Player.attack()`
directly: two swings against a `5.0`-health dummy took it to `4.0` then `3.0`, the
`Attack` node is added under `current_scene`, and the cooldown correctly suppresses
the second attempt. See [Combat](combat.md).

### P53 — `HealthComponent` is not wired to `PlayerStats` and never dies

**New.** `HealthComponent` is 21 lines and three of them are unfinished:

```gdscript
func take_damage(amount: float) -> void:
    current_health -= amount;
    DebugUI.print("Hit for: " + str(amount));
    if current_health <= 0:
        pass
```

Four problems:

1. **The death branch is `pass`.** No `died` signal, no `queue_free()`, no game-over.
   **Verified**: `take_damage(5.0)` from `1.0` leaves `current_health == -4.0` and
   the node is still there. Because `BaseRoom` only decrements
   `enemies_remaining` on `Enemy.killed`, and nothing emits `killed` from damage,
   **an enemy reduced to negative health still blocks its room's doors forever.**
2. **No clamp.** `current_health` runs negative. Any UI reading it shows `-4 / 10`.
   `clamp(current_health, 0.0, max_health)` belongs on that line.
3. **`max_health` is unrelated to `PlayerStats`.** The player's `HealthComponent` has
   `max_health == 10.0` and its `PlayerStats` has `base_max_health == 10.0` — two
   different numbers that happen to agree. Equipping a `+40` health chest does
   nothing to the component that `Attack` actually damages.
4. **`PlayerStats.current_health` is a third, separate value** that nothing reads. See
   [P22](#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

**Fix:** add `signal died`, emit it on the `<= 0` branch, clamp the value, and read
`max_health` from `player_stats.total_max_health`. Then connect it:

```gdscript
# enemy_base.gd
@onready var health: HealthComponent = $HealthComponent

func _ready() -> void:
    health.died.connect(func() -> void: killed.emit())
```

That one connection is what lets the debug `E`-kill in
[P14](#p14--debug-stat-mutation-ships-in-the-interact-handler) be deleted, and it is
the precondition for putting enemies in rooms at all.

### P55 — `EnemyAttack` never deals damage

**New.** `enemy_attack.gd` is a wind-up stub:

```gdscript
func enter():
    enemy = get_parent().enemy
    player = get_tree().get_first_node_in_group("player")
    attack_timer = 3

func physics_update(_delta: float):
    if !enemy.is_on_floor():
        state_transitioned.emit(self, "enemyidle")
    elif attack_timer <= 0:
        state_transitioned.emit(self, "enemycombat")
    else:
        attack_timer -= _delta
        enemy.velocity = Vector3.ZERO
        enemy.nav_agent.set_target_position(player.global_position)
        enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)
```

It zeroes velocity, faces the player, and waits three seconds. There is no `Weapon`,
no `Attack` instantiation and no `HealthComponent` call anywhere in the enemy code —
**grep for `Attack` in `Scripts/Characters/Enemies/` and you get nothing.**

So even with an enemy in a room, a navmesh baked, and the attack key fixed, the
enemy walks at you and then does nothing for three seconds. The player also cannot
be damaged by anything: nothing in the project ever spawns an `Attack` aimed at the
player.

The `Weapon` component is generic enough to reuse as-is — it needs a `source`, and
`Enemy` is a `CharacterBody3D`:

```gdscript
# enemy_base.gd
@export var enemy_weapon: Weapon
@onready var weapon: Weapon = $WeaponComponent
```

The remaining design questions are what `damage` should be for an enemy (there is no
enemy stat resource — `Enemy.speed` is the only enemy tunable), and whether
`target_desired_distance = 3.0` on the `NavigationAgent3D` matches the reach.

---

## Gameplay blockers

### P19 — The run has no combat, and nothing can die

This got **worse** in `5659325`, in a way that is easy to miss because it reads as a
cleanup. The `Slime` instance was removed from `01_combat_room.tscn` and from
`hub.tscn`. **Verified:** the only scene in the project that instances `Slime.tscn`
is `devroom.tscn`, which is referenced by nothing.

So the run now has no combat at all. Every room's `BaseRoom._ready()` finds zero
`Enemy` children, calls `on_room_cleared()` immediately, and spawns doors. The run
is walkable from hub to boss and back — and completely empty.

Underneath that, the gaps are:

- **Nothing dies.** See [P53](#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies).
  `HealthComponent` exists and works, but its death branch is empty and nothing
  connects it to `Enemy.killed`.
- **Nothing attacks.** See [P52](#p52--the-attack-input-is-bound-to-a-nonexistent-device)
  and [P55](#p55--enemyattack-never-deals-damage).
- **`PlayerStats.current_health` is written by nothing**, and there is no health
  system on the player either.
- **The only removal path for an enemy** is the debug block in
  `Enemy._physics_process`: `E` emits `killed` and `queue_free()`s the enemy, with
  no range check.
- **`melee_visual_scene` and the entire ability system** were deleted in the enemy AI
  rewrite.

The room-clearing machinery itself is correct and will work the moment an enemy is
present and something can kill it — see
[Resolved: P1 and P21](#resolved-problems).

### P20 — There is no win condition; the boss room repeats forever

`RunManager.get_next_choices()` has one special case:

```gdscript
if next_depth >= max_depth:
    return [_get_rooms_by_type(RoomData.RoomType.BOSS).pick_random()]
```

There is no matching case for *"the player has reached the top"*. `max_depth` is 10
and `next_depth` is `current_depth + 1`, so **from the depth-9 room onward every
room offered is a boss room**, and clearing the boss room just offers another one.
The generator can be walked to depth 100.

This is the gap that stops the project being a game rather than a tech demo. The
premise is *escape the catacombs* and there is no escape. It also means
`GameData.runs_beaten` can never be incremented, there is no victory screen, and
there is no save-worthy event. `RunManager` would need a `run_completed` signal, and
something needs to own the actual boss fight — the boss room currently contains a
red floor, two door markers, and no boss.

`Door3D.is_final_door` is set when `current_depth == max_depth` and read by nobody.
It looks like the start of this feature. Finish it or delete it — see
[P47](#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).

### P54 — Movement is rotated 45 degrees from the world axes

**New.** `Player.get_input()`:

```gdscript
var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
var direction := (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()
```

`Vector3(x + y, 0, y - x)` is a **45° rotation** of the input vector. **Verified:**

| Input | Resulting world direction |
| --- | --- |
| `W` | `(-0.707, 0, -0.707)` |
| `D` | `(0.707, 0, -0.707)` |

Every one of the eight directions lands on a diagonal; no input produces a
cardinal direction. `W` does not move you along `-Z`, it moves you north-west.

**This is very likely deliberate.** `PhantomCamera3D` uses
`follow_offset = Vector3(8, 12, 8)` — a fixed isometric camera — which puts the
world axes at 45° on screen, so the input skew makes `W` read as "up the screen".

It is still a real fragility, and the reason is that it is **not** camera-relative in
any useful sense:

- It uses `transform.basis` — the **player's**, and the player body never rotates
  (only `skeleton` does). So `transform.basis` is effectively identity and the skew
  is baked into the input maths rather than derived from the view.
- It is therefore welded to the one camera angle. Rotate the camera, add a
  camera-rotation mechanic, or switch to a different follow mode, and the controls
  will be wrong with no error to tell you.

The fix, if you ever need it:

```gdscript
var cam_basis := get_viewport().get_camera_3d().global_basis
var direction := (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
```

That drops the 45° term entirely, because `cam_basis` already carries the 45°. Worth
adding a comment at the current line explaining *why* the skew is there, because the
next person to read it will assume it is a bug.

---

## Run generation

### P48 — Run depth increments twice per room entry

**New.** Recorded by the author in `SkeletonGoUp.txt` (which is gitignored, so it
existed nowhere else) and now **verified**:

> Room generation tries spawning 2 rooms, the first one being instantly deleted,
> but the depth increases by 2 every room entry, only the hub door goes to 1 room

Both halves are reproducible. Walking the real world and entering a freshly loaded
room's two doors in the same frame:

```
changes = ["02Combat", "05Combat"]    depth 1 -> 3    (two rooms instantiated, one freed unseen)
```

A single door, correctly, gives `depth +1` and one room. The hub door gives `depth = 1`
and one room, because `start_new_run()` resets depth rather than incrementing it.

**Mechanism.** `GameManager._on_room_change_requested` is connected to a signal and
can be called twice in one frame. Each call `queue_free()`s the current children
(deferred) and `add_child()`s a new room (immediate), so the room added by the first
call is still freed at the end of the frame — it exists, but is never drawn. Depth
has already been incremented twice by then.

**Most likely trigger in normal play: `on_room_cleared()` running twice.** It is
called from `BaseRoom._ready()` when the room starts empty *and* from
`on_enemy_killed()`, with no guard:

```gdscript
func on_room_cleared() -> void:
    var choices = RunManager.get_next_choices(2)
    for i in range(choices.size()):
        if i < door_spawners.size():
            door_spawners[i].add_child(door_scene.instantiate() as Door3D)
```

An enemy that spawns into an already-cleared room stacks a **second pair of doors on
top of the first**, at the same two markers. Two `Area3D`s at the same spot is
precisely a two-door-one-frame trigger.

Minimal fix — guard the swap against re-entry:

```gdscript
var _changing_room := false

func _on_room_change_requested(data: RoomData) -> void:
    if _changing_room:
        return
    _changing_room = true
    ...
    _changing_room = false
```

Better: move the depth increment out of `Door3D` and into
`RunManager.request_room_change()`, so the counter and the room can never disagree,
and let the door consume the transition.

### P49 — Three combat rooms name their spawn marker `SpawnPosition`

**New, and a regression.** `GameManager` looks for a child named exactly
`SpawnPoint`:

```gdscript
if new_level.has_node("SpawnPoint"):
    ...
else:
    player.global_position = Vector3.ZERO
```

**Verified** across all ten pool entries:

| Room | Marker name | Result on entry |
| --- | --- | --- |
| `01Combat`, `02Combat`, `03Combat`, `01Treasure`, `01Elite`, `01Boss` | `SpawnPoint` | correct |
| **`04Combat`, `05Combat`, `06Combat`** | **`SpawnPosition`** | **player at `Vector3.ZERO`** |

The three rooms added in `934ba3d` were copied from each other and all three inherited
the wrong name. **Verified** in the live world: entering `04Combat` leaves the player
at the origin rather than at the authored `(0, 1, 9)`. In `06Combat` that is roughly
15 units past the entrance, in front of the coffins.

This *regressed* a previously-resolved fix — an earlier pass recorded "`SpawnPoint`
added to all six real rooms" as closed, and adding three more rooms reintroduced it in
30 % of the pool. That is the argument for the
[checklist in Run generation](run-generation.md#checklist-adding-a-room): the name is a
contract with code, not a convention.

**Fix:** rename the marker in all three scenes. One-line change each.

### P50 — The door activation delay permanently strands a door you are already inside

**New.** `934ba3d` added a `Timer` (`wait_time = 0.5`, `one_shot`, `autostart`) to
`door_3d.tscn` and removed `is_active = true` from `setup_door()`, so a door spawned
under the player cannot be walked into on the frame it appears. The intent was right
and it did suppress the "instantly deleted room" symptom.

But **`body_entered` fires once per entry.** If the player is already overlapping a
door when it arms — or walks into it during the 0.5 s window — `_on_body_entered`
returns early, and because the body never *re-enters* the area, the door stays inert
**forever**. **Verified**: entering a door immediately after its room loaded left
`current_depth` unchanged, and the door only became live after `is_active` was forced
to `true` by hand.

This is worse than the bug it replaced: previously the door was enterable too early;
now it can never be entered at all. **Fix** — re-check overlaps when the timer fires:

```gdscript
func _on_timer_timeout() -> void:
    is_active = true
    for body in get_overlapping_bodies():
        _on_body_entered(body)
```

Or drop the delay entirely and instead ignore a door whose room is not the one the
player just entered.

### P26 — The door capsule radius fix was reverted

`e123347` narrowed the `Door3D` capsule from radius `1.0` to `0.2686` because a
radius of 1.0 made doors feel sticky to walk into. `a38d196` put it back to `1.0`. A
`collision_mask = 2` `Area3D` with a 1.0 m capsule covers a comfortably walkable
area, which is presumably why it came back — but it is now a documented regression
rather than an open question.

### P47 — Room generation cannot reach the hub, and the generator has dead members

- **`RoomType.HUB` (5) is unreachable.** `Hub.tres` is in `room_pool`, but
  `start_new_run()` picks from `COMBAT` only and `_roll_weighted_type()` returns
  `COMBAT`, `TREASURE` or `ELITE` only.
- **And it is not harmless.** `hub.tscn` has no `base_room.gd` script, so it is **not
  a `BaseRoom`**. **Verified.** `GameManager` does
  `data.room_scene.instantiate() as BaseRoom`, which would yield `null`, and
  `add_child(null)` throws. So the moment anything can roll `HUB`, the hub door
  crashes the game. Either make the hub a `BaseRoom` or remove it from the pool and
  handle the return-to-hub case explicitly.
- **`previous_room` is declared and never used.** No read, no write. It was
  presumably meant to stop the generator sending you back where you came from.
- **`get_next_choices()` cannot fail.** It retries 20 times and returns whatever it
  has. The treasure and elite pools hold exactly one room each, so a depth-3+ roll
  that picks the same type twice returns a **single** door and the second marker
  stays empty. Not a crash, but the room silently has one exit.

`Door3D` picked up two dead members: `@onready var hub_room: RoomData` (an
`@onready` with no assignment, which resolves to `null` and reads as a mistake) and
`var is_final_door: bool`, set when `RunManager.current_depth == max_depth` and read
by nobody.

---

### P35 — SHOP and HUB room types have no reachable rooms

- `RoomType.SHOP` (3) is defined but **no shop room exists and it is never rolled**.
  The `Shopkeeper` has six placeholder dialogue lines and nothing else.
- `RoomType.HUB` (5) has `Hub.tres` in the pool but the generator cannot select it —
  and selecting it would crash, because the hub is not a `BaseRoom`. See
  [P47](#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).
- The six combat `.tres` files **never set `room_type`** and rely on the enum
  defaulting to `COMBAT`. "Unset" and "combat" are indistinguishable, so a room with a
  typo in its type silently becomes a combat room rather than erroring.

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

- **There is no "new game" path.** Every session reads `user://save_slot_1.tres`
  before the player touches an input, so a first-time player and a returning player
  are indistinguishable. A brand-new install logs a warning on every boot and carries
  on.
- **The slot is hardcoded to `1`,** and the pause menu's Quit writes to hardcoded `1`
  too. They agree by coincidence, not by design. (One slot is the current plan — see
  [Save & stats → One slot](save-and-stats.md#one-slot-by-design) — but the *choice*
  is not surfaced anywhere the player can act on it.)
- **It fires on *every* `_ready()`,** including the `R` reload key
  ([P23](#p23--r-reloads-the-scene-in-a-shipped-build)) and any future scene that
  instances a player.

There is also an ordering hazard: `Player._ready()` calls into `SaveManager`, which
does `get_tree().get_first_node_in_group("player")`. That resolves because the player
is already in the tree at its own `_ready`, but it means the save is applied *before*
`GameManager._ready()` has wired anything up.

**The version gate makes this worse.** A save whose `version` does not match
`SaveGame.CURRENT_VERSION` is refused, the player silently continues on the scene
defaults, and the next quit overwrites the file. A player on an old build loses their
save silently.

### P17 — Equipment is not saved

**Half fixed.** `PlayerStats.inventory` is now written and read:

```gdscript
# player_script.gd
target.inventory         = inventory_manager.export_inventory()
...
inventory_manager.restore_inventory(source.inventory)
```

`export_inventory()` returns the seven equipped slots only. **`storage` — the backpack
— is still in no save file.** A player who picks up a sword, walks through a door
without equipping it, and quits loses it.

`InventoryManager.storage` and `.equipment` are `@export`ed, which looks like it should
be enough. It is not: `@export` only matters if the object itself reaches a
`ResourceSaver`, and `InventoryManager` is a `Node` hanging off the player. The save
chain is

```
SaveGame → player_stats → inventory: Array[EquipmentData]
```

`equipment` is also a `Dictionary` keyed by enum ints and would not serialise as itself
even if the manager were reachable, which is why the design flattens through ids
instead.

**The decision is made:** carry the whole inventory, ids only, via two
position-indexed string arrays. See [Inventory → Saving](inventory.md#saving).

One caveat in the current shape: `restore_inventory()` reconstructs the slot from
`equipment_slot_type`, so a `NONE` item is silently dropped on load. That is correct for
items that cannot be equipped, but it means a save cannot carry a non-equipment item in
an equipment slot at all.

### P18 — Run progress is not part of the save

A **design** gap, so adding the `GameManager` bridge methods did not fix it.

`RunManager.current_depth` and `RunManager.current_room` are not in `GameData`, and
`RunManager` has no bridge. A loaded save restores your stats but **not your position
in the dungeon**: `current_depth` falls back to `1` and `LevelContainer` keeps the
hub.

There is a visible symptom: the pause menu *does* save on Quit, so a player who quits
at depth 7 gets a valid-looking save file that silently puts them back in the hub at
depth 1. Persisting this needs a room **identifier** (path or stable key), not a
`RoomData` resource reference, or you will bake absolute `res://` paths into every
save.

The `R` reload key makes the same class of confusion worse mid-run: it
re-instantiates the player and shows the hub but does not touch `RunManager`, so the
run state silently disagrees with what is on screen.

### P22 — `PlayerStats.current_health` and `stats_changed` are orphaned

Two members of the stat block with nothing behind them:

- **`current_health: float = 10.0`** is a plain `var` — not `@export`ed, never saved,
  and **initialised to a hardcoded `10.0` rather than from `base_max_health`**. It is
  also **not what the game reads for health**: the real value is
  `HealthComponent.current_health`, a different number on a different node with no
  connection to the stat block. There are now three candidate health values —
  `PlayerStats.base_max_health`, `PlayerStats.current_health`, and
  `HealthComponent.current_health` / `max_health` — and none of them agree with the
  others by design. See [P53](#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies).
- **`signal stats_changed` is declared on `PlayerStats` and never emitted.**
  `InventoryManager` declares its own identically named signal, which *is* emitted and
  *is* connected — but only to recompute bonuses, not to anything a UI could use.

If a HUD stat readout or an inventory screen is planned, this is the signal to hang it
on. Emit `PlayerStats.stats_changed` at the end of
`update_equipment_bonuses()` — then it covers both equipment changes and `base_*`
upgrades.

### P14 — Debug stat mutation ships in the interact handler

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    if DebugUI.visible:
        player_stats.base_max_health += 5
        DebugUI.print(str(player_stats.total_max_health))
```

Every `E` press permanently raises max health by 5 and prints the running total.

**The guard does not gate it.** `DebugUI` is a `CanvasLayer` that is visible by
default and `debug_ui.tscn` never sets `visible = false`. The `` ` `` key toggles
visibility, but it starts *on*, so the branch is taken from the first frame of a
normal build.

Because the pause menu saves on Quit, this writes into the save file. **Verified**
on this machine: `user://save_slot_1.tres` reads `base_max_health = 125.0` against a
default of `10.0` — 23 `E` presses. That is the actual committed-on-disk state of the
project's own save.

**And it now does nothing useful either.** `base_max_health` is not connected to
`HealthComponent.max_health`, which is a separate hardcoded `10.0`. So the cheat
corrupts your save without making you any tougher. Delete both lines **before** you
start verifying save round trips, or your test data will be corrupted by the very act
of testing it.

**The same pattern appears a second time** in `Enemy._physics_process`, where it
kills every enemy in the room on `E` with no range check:

```gdscript
func _physics_process(_delta: float) -> void:
    if DebugUI.visible:
        if Input.is_action_just_pressed("interact"):
            killed.emit()
            queue_free()
```

Because no run room contains an enemy
([P19](#p19--the-run-has-no-combat-and-nothing-can-die)), that one is currently
unreachable outside `devroom` — but it is the only way to kill anything, so removing
it removes the only way to clear a room. Both go away together, once
[P53](#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies) gives
`HealthComponent` a real death path.

### P23 — `R` reloads the scene in a shipped build

```gdscript
if Input.is_action_just_pressed("reset"):
    get_tree().reload_current_scene()
```

Not in any menu, not gated behind a debug flag, live in a release build and
undocumented in-game.

It is also destructive in a way that is easy to miss while testing: reloading
re-instantiates the `Player`, whose `_ready()` calls `SaveManager.load_game(1)`
([P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready)), so it
silently discards unsaved stat changes — and it resets `RunManager.current_depth`
*visually* without touching `RunManager`'s state, so the hub comes back while the run
still thinks you are at depth 7.

Gate it behind `OS.is_debug_build()` or remove it.

### P24 — `Input.is_action_just_pressed` inside `_unhandled_input` fires more than once

**RESOLVED** — `player_script.gd` now uses `event.is_action_pressed("interact")`. See
[Resolved problems](#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).

The same idiom is **still** used in `Enemy._physics_process` (the debug kill block),
where it will kill an enemy more than once per press. That block should be deleted
along with the rest of the debug mutations — see
[P14](#p14--debug-stat-mutation-ships-in-the-interact-handler) and
[P19](#p19--the-run-has-no-combat-and-nothing-can-die).

### P6 — `SettingsManager` is entirely inert

`save_settings()` takes no parameters and unconditionally writes hardcoded `0.8` and
`true`. `load_settings()` reads both into locals — both carrying
`@warning_ignore("unused_variable")` — and then stops at the comment
`# Apply loaded values to AudioServer / DisplayServer here`. Nothing is ever applied,
and no menu button calls it — both menus print `"No Settings Yet"`.

The values it writes also contradict the fallbacks it reads (`1.0` / `false`), so any
future "apply on boot" code must not trust the file's contents. Collapse the two
default sets into one constant.

### P9 — The duck-typed bridge cannot tell a no-op from a no-op that works

Every bridge call is wrapped in a `has_method` guard:

```gdscript
if player and player.has_method("populate_save_data"):
    player.populate_save_data(snapshot.player_stats)
```

A `has_method` check can tell you whether a method **exists**. It cannot tell you
whether it **does anything**. P3 was the third distinct failure of this contract: the
method was misspelled, then emptied, then removed. Each time `save_game()` reported
success.

There is no way for a caller to distinguish "wrote the stats" from "wrote nothing".
Once the contract settles, assert it in debug builds.

---

### P46 — `GameManager.game_data` is an unused export

```gdscript
@export var game_data: GameData      # -> Resources/game_data.tres
```

**Verified:** nothing reads or writes it. The bridge methods write into the `GameData`
**parameter** they are handed — which is the snapshot's own fresh `GameData.new()` —
and read run state from `accumulated_play_time`, `enemies_killed_amount` and
`enemies_killed_dict` on the node. The `.tres` is loaded from disk and then ignored.

Two related gaps in the same layer:

- **`GameManager.enemies_killed()` has no callers.** It increments
  `enemies_killed_amount` and is never called.
- **`enemies_killed_dict` is only ever written by hand.** Nothing in the project
  produces a per-enemy-type kill tally.

So of the four `GameData` fields, `play_time` has a real source of truth and one
increment, `runs_beaten` has no producer at all
([P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever)), and the two
enemy-kill fields are dead. Delete the export and either wire the counters or drop
them.

### P30 — There is still no way to put an item into storage from gameplay

There is no pickup scene, no `remove_item()`, no drop path, and no
`RoomData.loot_table`. `BaseRoom` has `DoorSpawnMarkers` and a spawn marker and
nothing for items. `InteractComponent` works — the shopkeeper proves the contract —
but nothing implements `on_interact()` for an item.

`ItemData.is_stackable`, `max_stack_size` and `icon` are declared and unused, and
`description` is set on the sword but never displayed.

### P31 — No inventory UI and no item icons

There is no inventory screen, no stat readout, and no way to equip by hand.
`GameUI` is the obvious host and already has the show/hide helpers to copy.

Separately, **there are no item icons in the project.** `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas source,
but nothing imports or slices it. That is a prerequisite task, not a polish task.

---

## Inventory & equipment

The full reference is in [Inventory](inventory.md).

### P30 — There is still no way to put an item into storage from gameplay

**Mostly built.** `Scripts/Items/item_pickup.gd` + `Scenes/Items/item_pickup.tscn` exist,
the reach-up works, `remove_item()` exists, `InteractComponent` is on layer 16, and
`_spawn_room_loot()` is written.

**A pickup can now be collected.** What cannot happen yet is a pickup *appearing* — see
[P67](#p67--_spawn_room_loot-is-never-called),
[P68](#p68--room-loot-assigns-item-after-add_child),
[P69](#p69--no-roomdata-resource-sets-a-loot-table) and
[P70](#p70--nine-room-scenes-have-no-item-spawn-markers).

`remove_item()` still has no caller, so there is no drop path.

`ItemData.is_stackable`, `max_stack_size`, `model` and `icon` are declared and unused,
and `description` is set on the sword but never displayed.

### P67 — `_spawn_room_loot()` is never called

`Scripts/Utility/Generation/base_room.gd` declares the function and nothing invokes it —
not `_ready()`, not `on_room_cleared()`, nothing.

**Verified:** grep finds exactly one hit, the definition. **A function that no one calls
is indistinguishable from one that is called from somewhere you have not looked for**,
which is the lesson of
[P9](#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).

You must also decide *when* loot appears — on entry, or once the room is cleared:

```gdscript
# Option A — present from the moment you enter (a treasure room)
func _ready() -> void:
    ...
    _spawn_room_loot()

# Option B — appears once the room is cleared (a combat room)
func on_room_cleared() -> void:
    _spawn_room_loot()
    var choices = RunManager.get_next_choices(2)
    ...
```

A single room cannot easily do both without a flag on `RoomData`.

### P68 — Room loot assigns `item` after `add_child()`

```gdscript
# Scripts/Utility/Generation/base_room.gd
item_spawners[i].add_child(pickup)
pickup.item = item            # too late — _ready() already ran
```

`ItemPickup._ready()` calls `_instantiate_model()`, so by the time `item` is assigned the
model build has already run against `item == null`.

**Verified** against a stand-in `WeaponData`:

```
== order used by BaseRoom._spawn_room_loot() ==
  Model children = 0  <-- expected 1

== item set before add_child ==
  Model children = 1
```

The pickup is still **collectible** — `on_interact()` reads `item` later and finds it —
so this is a visual bug: every room-spawned pickup is an invisible, interactable box.

**Fix — set the property first:**

```gdscript
for i in mini(room_data.loot_count, item_spawners.size()):
    var item: ItemData = room_data.loot_table.pick_random()
    var pickup := item_pickup.instantiate() as ItemPickup
    pickup.item = item              # set BEFORE add_child, so _ready() sees it
    item_spawners[i].add_child(pickup)
```

**The general rule: anything `_ready()` depends on must be set before the node enters
the tree.** This is the same ordering constraint `weapon_component.gd` already respects
for `Attack`, applied there and missed here.

### P69 — No RoomData resource sets a loot table

`Scripts/Resources/room_data.gd` declares `loot_table: Array[ItemData]` and
`loot_count: int`. **Verified:** all ten resources in `Resources/Rooms/` leave both at
their defaults, and `loot_count` is set nowhere in the project.

So even a correctly-called `_spawn_room_loot()` returns immediately on its guard. This is
content, not code — which is why the feature reads as "not implemented" until one entry
is filled in.

### P70 — Nine room scenes have no item spawn markers

Only `Scenes/Levels/Rooms/base_room.tscn` (the template) and
`Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` have `ItemSpawnMarkers`. The other
nine have none, and `get_node_or_null` returns null for them without error.

Even with a populated loot table, those rooms can hold nothing. Add the container and
`Marker3D` children, or duplicate `base_room.tscn`'s.

**Once every room has markers, switch `base_room.gd` to `$ItemSpawnMarkers`.** The null
guard converts a loud load-time error into a silent runtime absence — the same class as
[P49](#p49--three-combat-rooms-name-their-spawn-marker-spawnposition) and
[P61](#p61--the-treasure-rooms-item-marker-is-misspelled).

### P63 — `01Sword.tres` points at a scene that no longer exists

`Scenes/Items/Weapons/01_sword.tscn` was deleted in `a713c93` — correctly, since
`01sword.tscn` (with `base_weapon.gd`, a `Handle` marker and a `HitboxComponent`)
supersedes it. **`01Sword.tres` was not repointed.**

**Verified:**

```
ERROR: Cannot open file 'res://Scenes/Items/Weapons/01_sword.tscn'.
ERROR: res://Resources/Items/Weapons/01Sword.tres:8 - Parse Error:
       [ext_resource] referenced non-existent resource at:
       res://Scenes/Items/Weapons/01_sword.tscn.
```

**The game still boots clean and exits 0**, because nothing in the boot path loads a
sword. The failure appears the moment the resource is assigned to a pickup or a loot
table.

**The rule this generalises to: before deleting a resource, `grep` its path across
`Resources/`, `Scenes/` and the `.tscn` files** — the same discipline the project already
applies before renaming a property on a shared node. A load check cannot catch it,
because the only consumer is not on the boot path.

Two other things on that resource: `id = "1"` (changed from `01sword` during the rename)
is too generic to be a registry key, and `equipment_slot_type = 1` is the raw enum rather
than `EquipmentSlot.Type.HAND`.

### P64 — The `has_method` guard makes the interact contract silent

```gdscript
# Scripts/Components/interact_component.gd
func interact():
    var parent : Node3D = get_parent()
    if parent.has_method("on_interact"):
        parent.on_interact()
```

**This is a regression.** The project convention is explicit that a duck-typed contract
should fail loudly and late rather than silently — see
[Conventions](conventions.md#duck-typed-contracts-fail-silently). With the guard, an
interactable whose parent is missing `on_interact()` now **does nothing at all, with no
error and no log**. That is strictly worse than the throw it replaced, and it is the
exact pattern the save bridge was bitten by three times.

The documented fix is to declare `on_interact()` as a no-op on a shared base class, so
the type system catches a missing implementation. Revert the guard.

### P65 — `current_interactable` is never cleared after an interaction

```gdscript
# Scripts/Components/player_interact_component.gd
func interact() -> void:
    if current_interactable != null:
        game_ui.hide_interact_icon()
        current_interactable.interact()
        #current_interactable = null
```

The likely motivation is that a successful pickup `queue_free()`s itself, so clearing a
reference to a dying node seems wrong. The consequences:

- **One interactable can be triggered repeatedly.** `E` twice on the shopkeeper gives two
  dialogue lines.
- **The prompt never returns.** `hide_interact_icon()` is called, but only `area_exited`
  or another `area_entered` brings it back.

Clear *before* calling, so the dying node is not the one you null:

```gdscript
func interact() -> void:
    if current_interactable == null:
        return
    var target := current_interactable
    current_interactable = null
    game_ui.hide_interact_icon()
    target.interact()
```

### P66 — An empty ItemPickup is parented to the Shopkeeper

`Scenes/Characters/NPC/Shopkeeper.tscn` has an `ItemPickup` child with its own `Model`,
`InteractComponent` and `CollisionShape3D`. **`item` is not set**, so it is inert — but
it does put a second `InteractComponent` in range of a player at the counter, and
`_on_area_entered` overwrites `current_interactable` unconditionally. Depending on entry
order the player tracks the **empty pickup** instead of the shopkeeper and gets no
dialogue.

Either give it an item or remove it.

### P31 — No inventory UI and no item icons

There is no inventory screen, no stat readout, and no way to equip by hand.
`GameUI` is the obvious host and already has the show/hide helpers to copy — and is
already `process_mode = 3`, so a pausing panel inherits working input for free.

Separately, **there are no item icons in the project.** `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a 1024×1024 atlas, but nothing
imports or slices it. That is a prerequisite task, not a polish task.

---

## Combat — the hitbox/hurtbox path

`HitboxComponent` / `HurtboxComponent` were added as a second path alongside
`Weapon → Attack → HealthComponent`. **The 3D/2D mix-up is fixed** — both are now
`Area3D`. No hurtbox exists anywhere in the project, so nothing has run.

### P59 — Hurtbox calls a HealthComponent method that does not exist

```gdscript
# Scripts/Components/hurtbox_component.gd
func take_damage(attack: Attack):
    if health_component:
        health_component.damage(attack)
```

`Scripts/Components/health_component.gd` declares `take_damage(amount: float)` — there
is no `damage()`. This throws the first time a hurtbox is hit.

The shape is undecided. The existing pipeline is `Attack → HealthComponent.take_damage(float)`
and `Attack.damage` is a hardcoded `1`. Passing the whole `Attack` is a reasonable
direction — the crit roll then happens at the point of contact — but `take_damage()` needs
a matching overload, or the call becomes `take_damage(attack.damage)`. Pick one, and
converge both paths on **one** function. See [Combat](combat.md).

---



## Enemies & rooms

### P38 — `EnemyCombat` throws every physics frame: degenerate `look_at`

**Half fixed in `5659325`, and the remaining half is the only live error in the
enemy code.**

```gdscript
# Scripts/Characters/Enemies/enemy_combat.gd:19-21
var next_nav_point = enemy.nav_agent.get_next_path_position()
enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.speed
```

`Enemy` now has `var speed = 10`, so the `Invalid access to property or key 'speed'`
error is **gone**. The `look_at` error is not:

**Verified** — loading `devroom.tscn`, the one scene with a baked navmesh:

```
ERROR: Node origin and target are in the same position, look_at() failed.
   at: look_at_from_position (scene/3d/node_3d.cpp:1260)
   GDScript backtrace (most recent call last):
       [0] physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:20)
       [1] _physics_process (res://Scripts/Characters/Enemies/enemy_state_machine.gd:30)
```

one per physics frame, indefinitely.

`get_next_path_position()` returns the agent's own position wherever there is no mesh
to path on, so `look_at()` is called with the enemy's own location and refuses. It is
an independent defect in the same function and it fires **even in `devroom.tscn`**,
which is the scene that *does* have a navmesh — the agent is parented under the
region, so the two points coincide.

`EnemyAttack.physics_update()` calls `look_at()` on the player directly, which is safe
— unless the player is at the enemy's exact position.

Note `speed` is a plain `var`, not an `@export`. It is not inspector-tunable and not
saved.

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

`Slime.tscn` has a `NavigationAgent3D` with almost every setting at its default — the
only non-default is `target_desired_distance = 3.0`. No radius, height, avoidance or
`path_desired_distance`, and no `NavigationObstacle3D`.

A `NavigationRegion3D` with a baked `NavigationMesh` exists in exactly one place:
**`devroom.tscn`**. All ten run room scenes and the hub have none.

`get_navigation_map()` returns the default world map (non-null), which is why the
calls do not throw — but there is no mesh in it. `get_next_path_position()` returns
the agent's own position, so the normalised velocity is `Vector3.ZERO` even with
`speed` fixed.

**Fix:** add a `NavigationRegion3D` on each room's floor with a baked
`NavigationMesh`, and set `target_desired_distance` so the enemy stops at the player
rather than trying to reach their exact position. `devroom.tscn` is the working
reference — region, baked mesh, and the geometry to bake from.

### P40 — The enemy state machine has no way back from idle

`Slime.tscn` sets `initial_state = NodePath("EnemyCombat")`. The transition graph as
it actually is:

```
              _ready() / initial_state
                      │
                      ▼
              ┌───────────────┐
   airborne ─►│  EnemyCombat  │──── target_reached ───┐
              └───────┬───────┘                       │
                      │ 3 s elapsed            ┌──────▼───────┐
                      └────────────────────────┤ EnemyAttack  │
                                               │  (no damage) │
   airborne ───────────────────────────────────┴──────┬───────┘
                                                      │
   airborne ─────────────────────────────────────►┌───▼──────────┐
                                                   │   EnemyIdle  │
                                                   └──────────────┘
                                                     no edge out
```

`EnemyCombat` → `"enemyidle"` when airborne, and → `"enemyattack"` from
`_on_navigation_agent_3d_target_reached`, which **is** wired in the scene file.
`EnemyAttack` → `"enemycombat"` after three seconds. So combat ↔ attack is a working
loop, and the earlier claim that the only emit in the codebase was
`EnemyCombat` → `"enemyidle"` was wrong.

**The missing edge is idle → combat.** `EnemyIdle` never checks for the player, and
does not even use the `player` variable it assigns. Once an enemy lands it is idle
forever.

Both deleted states had logic the rewrite did not carry over:

| Old behaviour | Old file | Still present? |
| --- | --- | --- |
| Detect the player within `detect_range` (10) → follow | `EnemyIdle` | **no** |
| Give up past `max_follow_range` (15) → idle | `EnemyFollow` | **no** |
| Re-acquire the player → follow | `EnemyFollow` | **no** |
| Stop past `min_attack_range` (2) → attack | `EnemyFollow` | **replaced by `target_reached`** |

`EnemyCombat` also has **no `exit()`** and no range check, so it chases forever, and
`player` can be `null` — `get_first_node_in_group("player")` returns null if the
player is not in the tree and `player.global_position` then throws on the same frame.

**Fix:** add a detection check to `EnemyIdle` that emits `"enemycombat"`, and a
give-up condition in `EnemyCombat` that emits `"enemyidle"`.

### P41 — The Slime scene is a grey box placeholder

`Slime.tscn` no longer instances a slime model:

```
Slime (CharacterBody3D, Enemy script, groups=["enemy"])
├── MeshInstance3D          ← default 1×1×1 BoxMesh, no material
├── CollisionShape3D        ← default 1×1×1 BoxShape3D
├── StateMachine (initial_state = EnemyCombat)
│   ├── EnemyIdle
│   ├── EnemyCombat
│   └── EnemyAttack
├── NavigationAgent3D       ← defaults, target_desired_distance = 3.0
└── HealthComponent         ← added in 4107b10
```

Deleted: the `Slime_fbx.fbx` instance, the concave trimesh collision generated from
its mesh, the root `AnimationPlayer`, and the `AbilityContainer`. The `Assets/Slime/`
art folder went with it — **it no longer exists**, so every reference to it in
earlier documentation was stale.

The commit messages (`nuked the slime`, `slime fix`) indicate this is deliberate
scratch work rather than an accident — but nothing in the game is shippable until the
model comes back, and the enemy has no animations to drive.
`Assets/3D/Hub_scenes/target_dummy.tscn` is the closest existing prop.

### P32 — The enemy is not on the `Enemy` physics layer

`Slime.tscn` sets **neither `collision_layer` nor `collision_mask`**, so the enemy runs
on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer (bit 3) is
declared and named in `project.godot` but nothing sets it.

- The player happens to mask layer 1, so the enemy blocks the player.
- The reverse is not true, so **the enemy walks straight through the player**.
- Any code that queries the `Enemy` layer — an attack hitbox, a homing projectile, a
  "find all enemies" query — will find nothing.

One thing currently *works* because of this: `Attack`'s mask is `31`, which includes
layer 1, so player attacks do reach the slime. **Move the slime to the proper layer
and you must update `Attack`'s mask at the same time**, or player attacks silently
stop landing.

Set `collision_layer = 4` and `collision_mask = 125` on the slime root to match the
player's convention, and give `Attack` a proper hitbox layer of its own.

### P11 — Enemies apply gravity only in some states

`Enemy._physics_process()` applies no gravity — only `EnemyIdle` does:

```gdscript
if not enemy.is_on_floor():
    enemy.velocity += enemy.get_gravity() * _delta
```

`EnemyCombat` handles the airborne case by transitioning back to idle, so in practice
enemies do fall and land. But `EnemyAttack` has **no airborne check at all**, so an
enemy that enters `EnemyAttack` while airborne floats for three seconds and then
falls. Gravity as a *state* behaviour rather than a property of the body is unusual.

Moving gravity into `Enemy._physics_process` (as the player does) would make it
impossible to forget.

### P28 — The `set_references` convention is gone

The old enemy state machine located each enemy's `AnimationPlayer` and
`AbilityContainer` and injected them via a duck-typed `set_references()` call. The
rewrite removed that entirely, and with it the ability system. The new convention is
for each state to reach up one level — but **the three states do not agree**:

| State | Reaches the enemy via |
| --- | --- |
| `EnemyIdle.enter()` | `get_parent().enemy` |
| `EnemyAttack.enter()` | `get_parent().enemy` |
| `EnemyCombat.enter()` | `get_parent().get_parent()` |

That is one line shorter than the old `set_references` dance and it does not require
the machine to know what a state needs — but it hard-codes the state machine's
position in the tree, which is the same trade-off the player states make with
`get_parent().player`. Neither convention is enforced by the type system, so a
mislocated node fails at runtime rather than load time.

**Pick one.** `get_parent().enemy` is the safer of the two because the machine's
`enemy` member is the documented public handle and it fails differently if the tree
changes.

Worth recording: the *old* `has_method("set_references")` guard could not tell a state
that had the method from one that did nothing — the same silent failure mode as the
save bridge. That is why the injection approach was abandoned, and the lesson still
applies to the pattern that replaced it.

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

The panel has real text, two labelled buttons, and all five signal connections wired.
`_ready()` hides the warning and shows the button container, so the default state is
correct.

One thing is still off: `RunManager.is_run_active` is set `true` by `start_new_run()`
and **never reset**, and `_on_warning_quit_button_pressed` does not clear it. So
"in progress" is really "has a run ever started". There is no way back to `false`
short of restarting the app.

Also note the discard path deliberately **does not save** — quitting mid-run through
the warning skips `SaveManager.save_game(1)` entirely, which is correct behaviour,
but it means the quit button has two different save behaviours depending on which
panel you are on.

### P34 — `PlayerInteractComponent._on_area_exited` is unconditional

**RESOLVED** — guarded on `area != current_interactable`. See
[Resolved problems](#p34--playerinteractcomponent_on_area_exited-is-unconditional).

The sibling `_on_area_entered` overwrite is **not** fixed — see
[P66](#p66--an-empty-itempickup-is-parented-to-the-shopkeeper).

---

## Housekeeping

### P36 — Item and resource housekeeping

- **`Resources/Characters/Player/average_skeleton.tres` carries a stray
  `ext_resource`** to `equipment_data.gd` that it never uses.
- **Every save file lists `equipment_data.gd` as an `ext_resource`** even when no
  `EquipmentData` is present, because Godot writes the script dependency for the
  class rather than per instance. Harmless, but confusing when reading a file.
- **`Resources/Rooms/Combat/03Combat.tres` has a malformed `ext_resource` line** —
  the `id=` field is missing entirely. Godot tolerates it; do not copy that shape.
- **No licence file is bundled for KayKit.** Every other asset pack has one next to
  it. KayKit is CC0, but add the attribution before shipping.
- **Three empty directories** — `Scripts/Levels/`, `state/`,
  `Scenes/Utility/StateMachines/`. Git does not track empty directories, so they will
  not survive a fresh clone.
- **`State` and `EnemyState` are near-duplicates** — same signal shape, same four
  no-op virtuals. Worth consolidating.
- **Two debug `print()` calls in `player_interact_component.gd`** fire on every area
  entry, forever, and go to the engine log rather than `DebugUI`. Use `DebugUI.print()`
  or delete them.
- **`health_component.tscn` is an orphan scene.** Both users attach
  `health_component.gd` to a bare `Node` instead of instancing it.
- **`Scripts/Combat/attack.gd` is alone in its folder.** Not a problem, just an
  inconsistency if the combat layer grows.

### P42 — A committed editor temp file

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is an editor scratch file that
was committed. It is a stale pre-rename copy of `Slime.tscn` and references three
things that do not exist:

- `res://Scenes/Characters/Enemies/enemy_idle.gd` (wrong directory)
- `res://Scripts/Characters/Enemies/enemy_fight.gd` (never existed — the state was
  renamed to `enemy_combat.gd`)
- a state node still named `EnemyFight`

Nothing loads or imports it, so it is harmless at runtime. It is confusing to read,
it duplicates a real scene, and it will mislead the next person grepping for the
enemy setup. `git rm` it.

### P43 — `Scripts/Utility/state.gd` is orphaned

`class_name State` is referenced by **nothing** after the enemy rewrite. It is a
byte-for-byte duplicate of `enemy_state.gd` (`class_name EnemyState`), which replaced
it.

There are two near-identical enemy state bases plus the player's:

| Class | File | Used by |
| --- | --- | --- |
| `PlayerState` | `Scripts/Characters/Player/player_state.gd` | the 3 player states |
| `EnemyState` | `Scripts/Characters/Enemies/enemy_state.gd` | the 3 enemy states |
| `State` | `Scripts/Utility/state.gd` | **nothing** |

Delete `state.gd`. Unifying the remaining two is a design call — they differ in the
signal name and in how states obtain their dependencies (the player states use
`get_parent().player`; the enemy states split between `get_parent().enemy` and
`get_parent().get_parent()`). Unifying means picking **one** signal name, which
touches every existing `connect` and `emit` call.

### P44 — `pause_menu.tscn` relies on its instancer to start hidden

Downgraded from a problem to a code-health note. `pause_menu.tscn` has no
`visible = false` on its root `Control`, but `game_ui.tscn` sets it on the instance:

```ini
[node name="PauseMenu" parent="." instance=ExtResource("4_6w80a")]
visible = false
```

So there is no visible-overlay frame on boot. Still worth restoring
`visible = false` on the scene's own root alongside the existing `_ready()` hide, so
the scene is safe standalone.

---

## Resolved problems

Kept so the same ground is not covered twice. All verified in the working tree.

### Closed in the current pass

#### P57 — item_pickup._player_inventory() returns null

**RESOLVED.** `Scripts/Items/item_pickup.gd` now implements the reach-up:

```gdscript
func _player_inventory() -> InventoryManager:
    var player: Player = get_tree().get_first_node_in_group("player")
    return player.inventory_manager if player else null
```

Correct on all three counts: runtime reach-up rather than a static reference, the right
property name (`player.inventory_manager` — older docs saying `player.inventory` are
stale), and a null guard so the pickup survives without a player. **A pickup can now be
collected.**

#### P58 — HurtboxComponent is an Area2D script on an Area3D node

**RESOLVED.** `Scripts/Components/hurtbox_component.gd` is now `extends Area3D`. The
instantiation error is gone:

```
ERROR: Script inherits from native type 'Area2D', so it can't be assigned to an
object of type 'Area3D'.
```

There is no 2D node anywhere in this game — Forward Plus, 3D physics, Jolt. Worth
checking the `extends` line against the scene you are instancing into; this one was
likely carried over from a 2D project.

#### P60 — The area-entered handler on HitboxComponent is typed Area2D

**RESOLVED.** `Scripts/Components/hitbox_component.gd`'s handler is now
`_on_area_entered(area: Area3D) -> void`, matching the `Area3D` signal it receives.

#### P61 — The treasure room's item marker is misspelled

**RESOLVED.** `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` now names the
container `ItemSpawnMarkers`, matching what `base_room.gd` looks for:

```
== treasure room ==
  ItemSpawnMarkers found = <Object#null>      (was, before the rename)
== base_room ==
  item_spawners.size()   = 1
```

#### P62 — item_spawners are collected and never used

**PARTLY RESOLVED.** `_spawn_room_loot()` now exists in
`Scripts/Utility/Generation/base_room.gd`. Three things still stop it working:

- [P67](#p67--_spawn_room_loot-is-never-called) — it has no caller
- [P68](#p68--room-loot-assigns-item-after-add_child) — it assigns `item` after
  `add_child()`, so spawned pickups get no model
- [P69](#p69--no-roomdata-resource-sets-a-loot-table) — no resource has a loot table

### Closed since the last documentation pass

These four were described as open in at least two documentation passes after they
were already fixed. Each gets its own heading because they are the ones most likely
to still be believed.

#### P51 — Equipping while the backpack is full destroys the item

**RESOLVED.**

`equip_item()` called `storage.erase(item)` **before** the capacity check for the
displaced item. With a full backpack, `add_item(previous)` returned `false`,
`equip_item` returned `false` — and the item you tried to equip was gone from storage
and had never been put in the slot.

**Verified** at the time:

```
storage full, A equipped in HAND, B sitting in storage[0]
equip_item(B, HAND) -> false
HAND is still A
B still in storage = false        <-- B was destroyed
```

**Fixed** by moving the check above the first mutation, so every failure path is a plain
early return rather than a rollback:

```gdscript
var previous := equipment[target_slot] as EquipmentData

if previous != null and previous != item and _is_storage_full():
    inventory_rejected.emit("Backpack full!")
    return false                 # nothing mutated yet

storage.erase(item)

if previous != null and previous != item:
    add_item(previous)           # cannot fail now
```

**Verified** — a full bag with `HAND` occupied now returns `false`, emits
`inventory_rejected("Backpack full!")`, and leaves both items exactly where they were.

The `storage.erase` / `add_item(previous)` pair is load-bearing: the erase frees the
slot the incoming item came from, which is what lets the displaced item go back into a
bag that was previously full. Do not reorder those two.

#### P56 — `InventoryManager._ready()` crashes without a player in the tree

**RESOLVED.**

The two `@onready` back-references dereferenced a null group lookup on `_enter_tree`.
Resolved by deleting them — see
[P45](#p45--inventorymanager-carries-two-dead-stale-onready-back-references). They were
also unused and stale after a save load, so deleting was strictly better than fixing.

The correct shape was already in place: `apply_equipment_bonuses(stats)` takes the
stats as an argument, and `Player` subscribes to `stats_changed`.

#### P45 — `InventoryManager` carries two dead, stale `@onready` back-references

**RESOLVED.**

```gdscript
# deleted
@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var player_stats: PlayerStats = player.player_stats
```

Both were unused, both crashed the manager outside a live player, and `player_stats`
was captured once — so after `load_from_save_data()` swapped in a fresh `PlayerStats` it
pointed at the **discarded** object. Anyone starting to use it would have applied
bonuses to a resource nobody read.

Deleted. The manager now reaches the player only through `stats_changed`, and the player
pushes stats in via `apply_equipment_bonuses(stats)`. See
[Conventions → Ownership goes one way](conventions.md#ownership-goes-one-way).

#### P34 — `PlayerInteractComponent._on_area_exited` is unconditional

**RESOLVED.**

It did not check whether the area that left was the one being tracked, so with two
interactables in range walking out of one hid the other's prompt and dropped tracking
for both.

**Fixed:**

```gdscript
func _on_area_exited(area: Area3D) -> void:
    if area != current_interactable:
        return
    current_interactable = null
    game_ui.hide_all()
```

A debug `print` was left in the early-return branch — remove it.

**The sibling bug it was paired with is not fixed:** `_on_area_entered` still overwrites
`current_interactable` unconditionally, so the last interactable to enter wins with no
stack. That is now a live bug rather than a latent one, because
[the shopkeeper has two interactables in range](#p66--an-empty-itempickup-is-parented-to-the-shopkeeper).

#### P24 — `Input.is_action_just_pressed()` inside `_unhandled_input` fires more than once

**RESOLVED.**

```gdscript
# before
if Input.is_action_just_pressed("interact"):
# after
if event.is_action_pressed("interact"):
```

The global query is about the current input state, not the event handed to the handler,
so it re-fires on any unhandled event — mouse motion included.

**Not fully fixed:** `Player._unhandled_input` still contains the debug stat mutation
under `if DebugUI.visible:`. See
[P14](#p14--debug-stat-mutation-ships-in-the-interact-handler).

#### P5 — The dash writes to a read-only getter

**Fixed in `bd0575e`.** The dash used to do `stats.total_move_speed = dash_speed`,
and `total_move_speed` is a getter-only property, so the write was silently
discarded. It now writes the writable layer instead:

```gdscript
func enter():
    stats = player.player_stats
    if player and stats:
        stats.bonus_move_speed += dash_bonus     # +20, not the getter
```

**Verified:** `total_move_speed` goes 10 → 30 for 0.2 s and back, and
`base_move_speed` is correctly left untouched — it is a *saved* field, so a dash
that wrote there would permanently upgrade the character on every dash.

This was the fourth time this state broke; see
[Conventions → Renaming a property on a shared node](conventions.md#renaming-or-removing-a-property-on-a-shared-node)
for the history. Note that `update_equipment_bonuses()` **zeroes**
`bonus_move_speed`, so equipping anything mid-dash cancels the boost.

#### P30a — `add_item()` appends past the backpack, so `max_storage_slots` means nothing

**Fixed in `db7773e`.** `add_item()` used `storage.append(item)`, which ignored the
20-null padding that `storage.resize(max_storage_slots)` creates, so the array became
"20 empty slots followed by N items" and the cap was enforced nowhere.

It now uses `storage.find(null)` and checks capacity first:

```gdscript
func add_item(item: ItemData) -> bool:
    if item == null:
        return false
    if _is_storage_full():
        return false
    var empty_index := _get_empty_storage_slot()
    storage[empty_index] = item
    return true
```

**Verified:** 25 `add_item()` attempts into a fresh 20-slot manager → 20 return
`true`, 5 return `false`, and `storage.size()` stays 20.

#### P30b — `add_item()` returns `null`, and `equip_item()` throws on a null item

**Fixed in `db7773e`.** `add_item()` had no `return` statement, so it yielded `null`
on success *and* on failure — making the idiomatic caller
`if not inventory.add_item(item)` report failure on success. `equip_item()` had no
null guard, so a null reached `_is_valid_slot_for_item()` and threw on
`equipment_slot_type`.

Both are now guarded and typed. **Verified:** `add_item(null)` and
`equip_item(null, HAND)` both return `false` with a `DebugUI.print` and no error.

#### P30c — `equip_item()` does not remove the item from `storage`

**Fixed in the working tree** (uncommitted). `equip_item()` now does
`storage.erase(item)`, so a pickup-and-equip flow cannot produce two copies of one
item.

**But it came with a regression:** the `erase` runs *before* the capacity check for
the displaced item, so a failed swap destroys the item you were trying to equip. See
[P51](#p51--equipping-while-the-backpack-is-full-destroys-the-item).

### Also closed since the last pass

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| **P44** | `pause_menu.tscn` had no `visible = false`, leaving a frame of overlay on boot | `game_ui.tscn` | The instancer sets `visible = false` on the instance. Downgraded to a code-health note above |
| **P36 (part)** | `ItemData.name` shadowed a well-known engine property | `a38d196` | Renamed to `item_name`. `sword.tres` reads `item_name = "Sword"` |
| — | `Assets/Slime/textures/` vs `Assets/Slime/Textures/` collided with duplicate import UIDs | `9bb0f8a` onwards | Both folders are gone — the enemy art was deleted along with the scene that used it |
| — | The whole combat layer (`HealthComponent` / `Weapon` / `Attack`, `4107b10`) had no documentation | this pass | New: [Combat](combat.md) |

### Closed in `5659325` / `01bbb2b`

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| P1 | `01_combat_room` was an inescapable dead end | `5659325`, `01bbb2b` | Two fixes at once: `BaseRoom._ready()` now connects `Enemy.killed` to `on_enemy_killed()`, **and** the `Slime` was removed from the room. The machinery works; the room simply has no enemy in it — see [P19](#p19--the-run-has-no-combat-and-nothing-can-die) |
| P2 | Room enemy counting raced the room being freed | `5659325` | `find_children("*", "Enemy", true, false)` scopes the query to the room instead of querying the whole tree |
| P3 | The save system never wrote player stats | `01bbb2b` | `Player.populate_save_data()` restored, copying field by field *into* the parameter; the call site in `SaveManager.save_game()` re-enabled |
| P4 | Equipping an item changed no stats | `5659325`, `01bbb2b` | `get_equipped_items()` / `apply_equipment_bonuses()` added, `Player._on_inventory_changed()` connected to `stats_changed`. **Verified:** the sword yields `total_attack = 11.0` |
| P4 (data loss) | `equip_item()` silently destroyed the displaced item | `01bbb2b` | The displaced item is stored. **Regressed** in the working tree — see [P51](#p51--equipping-while-the-backpack-is-full-destroys-the-item) |
| P7 | `version` was never validated and never even written | `01bbb2b` | `SaveGame.CURRENT_VERSION = 4` with a deliberately different `@export` default, and a gate in `load_game()`. **Verified:** real saves contain `version = 4` |
| P8 | Player and `SaveManager` shared one `PlayerStats` after a load | `01bbb2b` | `load_from_save_data()` calls `duplicate(true)`. Slots no longer alias |
| P10 | A corrupt save failed almost silently | `01bbb2b` | All three failure paths now name the file: `"No save at: …"`, `"Not a SaveGame: …"`, and the version-mismatch message |
| P13 | `GameData` was never populated | `5659325`, `01bbb2b` | Both `GameManager` bridge methods added; `play_time` accumulated in `_process`. **Verified:** a real save carries `play_time = 4.14`. Residual: [P46](#p46--gamemanagergame_data-is-an-unused-export) |
| P16 | `get_total_stat_bonuses()` was a redundant dead stub | `01bbb2b` | Deleted rather than finished — `PlayerStats.update_equipment_bonuses()` does the job with real types |
| P21 | The `enemy` group count was global and `on_enemy_killed` had no callers | `5659325` | Superseded by the P1/P2 fix: rooms count `Enemy` descendants and connect the signal |
| P22 (part) | `total_iframes` was `float` while `base_/bonus_iframes` were `int` | `01bbb2b` | `total_iframes` is now `int` |
| P38 (part) | `EnemyCombat` threw `Invalid access to property or key 'speed'` every frame | `5659325` | `var speed = 10` added to `Enemy`. The `look_at` error on the line above remains — see [P38](#p38--enemycombat-throws-every-physics-frame-degenerate-look_at) |
| P37 (part) | Four unbridged inventory containers | `5659325` | `Player.inventory` is now the `InventoryManager` node reference. Down from four containers to two. The dead `PlayerStats.inventory` is the remaining half |

### Closed earlier

| Was | Problem | Fixed in | How |
| --- | --- | --- | --- |
| P12 | `PlayerData` → `PlayerStats`, fields renamed to `base_*`, three-layer base/bonus/total model | `9839d5a`, `e123347` | `Player` reduced to a single `player_stats` reference. Note this caused P5 |
| P11 (old) | `RoomType` duplicated in `room_data.gd` and `run_manager.gd` | `8263076` | `run_manager.gd` now uses `RoomData.RoomType` throughout; its enum copy is gone |
| P12 (old) | `SaveGame.gd` was the only PascalCase script | `8263076` | Renamed to `save_game.gd` as a proper git rename, `.uid` preserved |
| P2 (old) | `load_form_save_data` typo meant loading silently did nothing | `d4d2aec` | Renamed to `load_from_save_data`. The `has_method` guard that hid it is still there — see [P9](#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works) |
| P10 (part) | `load_game()` ended in a bare `return false` | `8263076` | A `push_warning` was added. Since extended in `01bbb2b` |
| — | `01_combat_room.tscn` contained a second `Skellington`, spawning two players | `e123347` | Instance removed |
| — | Five of six rooms had no spawn marker, dropping the player to `Vector3.ZERO` | `e123347` | `SpawnPoint` added to the six rooms of the time. **Regressed** by three new rooms — see [P49](#p49--three-combat-rooms-name-their-spawn-marker-spawnposition) |
| — | `base_room.tscn` template's marker was named `SpawnPosition`, not `SpawnPoint` | `a38d196` | Renamed. The mistake was then copied into the three new rooms |
| — | `Door3D._on_body_entered` guarded with `and` instead of `or`, so an active door fired on any body | `e123347` | Changed to `or`, and `is_active = false` moved before the room-change request so a door cannot be double-entered |
| — | `interact_component.gd` had `var parent = Node3D` (assigning the *class*) filled in `_ready` | `e123347` | `interact()` now resolves the parent into a local |
| — | No node was in the `enemy` group, so every room cleared instantly | `a38d196` | `Slime.tscn` root carries `groups=["enemy"]`. Rooms now count `Enemy` by class instead, so the group is vestigial |
| — | `EquipmentData` declared only seven differently-named bonuses and `update_equipment_bonuses()` threw | `a38d196` | All `bonus_*` fields now match `PlayerStats` exactly. `life_steal` added later, taking the count to ten |
| — | `InventoryManager` had only a stub and a bare equipment dictionary | `a38d196` | `equip_item()`, `unequip_slot()`, `_is_valid_slot_for_item()`, `_unequip_to_storage()` added |
| — | No item resources existed; `Assets/KayKit Weapons/` was referenced by nothing | `a38d196` | `Resources/Items/Weapons/sword.tres` and `Scenes/Items/Weapons/01_sword.tscn` added |
| — | `Assets/KayKit Weapons/` untracked | `8263076` | 95 files committed |
| — | `kanban_tasks_data.kanban` orphaned after the plugin swap | `e123347` | File deleted |
| P25 | Quit warning was an empty `pass` stub, discarding the run silently | `4a71fd0` | A real `QuitWarning` panel with "Go Back" / "Quit" buttons, correctly wired. Residual: [P29](#p29--the-quit-warning-works-but-the-run-is-not-discarded-cleanly) |
| P11 (old) | Enemies had no gravity and the slime hovered in the void | `9bb0f8a` | Gravity moved into `EnemyIdle`. Regressed in scope — `EnemyAttack` has no gravity at all — see [P11](#p11--enemies-apply-gravity-only-in-some-states) |
| P33 (old) | `MeleeAttack` leaked its visual node; abilities were picked at random | `9bb0f8a` | Moot — the whole ability system was deleted in the rewrite |

## The enemy AI rewrite

`9bb0f8a` ("enemy ai improved") replaced the previous enemy implementation. Worth
recording as a unit, because the rewrite was substantial:

| Deleted | Replaced by |
| --- | --- |
| `idle.gd` — wander, detect, transition to follow | `enemy_idle.gd` — stand still, apply gravity |
| `follow.gd` — chase with give-up conditions | `enemy_combat.gd` — `NavigationAgent3D` pathing |
| `attack.gd` — animation-gated ability execution | `enemy_attack.gd` — a 3-second wind-up that deals no damage |
| `ability_container.gd` | *nothing* |
| `enemy_ability.gd` | *nothing* |
| `melee_attack.gd` | *nothing* |
| `state.gd` (as the enemy base) | `enemy_state.gd` — still has an orphan twin, see [P43](#p43--scriptsutilitystategd-is-orphaned) |

The enemy is simpler and reads better, and it uses Godot's navigation instead of
hand-rolled distance checks. But it lost the enemy's entire behaviour vocabulary —
detection and give-up are gone, and attack is a stub. The replacement has three open
blockers ([P38](#p38--enemycombat-throws-every-physics-frame-degenerate-look_at),
[P39](#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere),
[P40](#p40--the-enemy-state-machine-has-no-way-back-from-idle)) plus a missing model
([P41](#p41--the-slime-scene-is-a-grey-box-placeholder)).

**The ability system is gone, not fixed.** Damage, attack animations, and per-enemy
attack selection no longer exist in any form. The `Weapon` / `Attack` layer added in
`4107b10` is the replacement that was never hooked up — on either side.

---

## Regressions

Fixes that were undone by a later commit. Worth calling out because they look like
open problems to anyone who remembers the earlier documentation.

| Fixed in | Undone by | Symptom |
| --- | --- | --- |
| `e123347` narrowed the `Door3D` capsule to `0.2686` | `a38d196` put it back to `1.0` | Doors feel sticky — [P26](#p26--the-door-capsule-radius-fix-was-reverted) |
| `e123347` set `visible = false` on the pause menu root | `a38d196` removed it | Mitigated by `game_ui.tscn` — [P44](#p44--pause_menutscn-relies-on-its-instancer-to-start-hidden) |
| `9839d5a` wired `populate_save_data` (no-op, but called) | `3aad97a` / `a38d196` commented out both sides | Saves wrote nothing at all — **now fixed** in `01bbb2b` |
| the slime had a model, trimesh collision, and animations | `9bb0f8a` replaced the scene with a grey box | The enemy has no visual and no animations — [P41](#p41--the-slime-scene-is-a-grey-box-placeholder) |
| `a38d196` padded `storage` to `max_storage_slots` so `find(null)` worked | `01bbb2b` added `add_item()` / displacement paths using `append()` | The padding was bypassed and the cap unenforced — **now fixed** in `db7773e`, see [P30a](#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing) |
| `e123347` added `SpawnPoint` to every run room | `934ba3d` added three more rooms copying `SpawnPosition` | The player spawns at the origin in 30 % of the pool — [P49](#p49--three-combat-rooms-name-their-spawn-marker-spawnposition) |
| `934ba3d` added the door activation delay to stop instant retriggering | — | Introduced a worse bug: a door you are already inside never arms — [P50](#p50--the-door-activation-delay-permanently-strands-a-door-you-are-already-inside) |
| `bd0575e` made the dash work by writing `bonus_move_speed` | — | Not a regression, but note `update_equipment_bonuses()` **zeroes** `bonus_move_speed`, so equipping during a dash cancels it |
| the interact contract threw loudly on a missing `on_interact()` | working tree added a `has_method` guard | **The same bug the save bridge had three times** — now silent instead of loud — [P64](#p64--the-has_method-guard-makes-the-interact-contract-silent) |
| `01_sword.tscn` was a distinct, script-less model scene | `01sword.tscn` was added alongside it | Two scenes one character apart, and the `.tres` points at the wrong one — [P63](#p63--01swordtres-points-at-the-old-script-less-weapon-scene) |
| `sword.tres` was the sword's stable filename | renamed to `01Sword.tres` | Resource path changed; any save written earlier can no longer resolve it — the concrete case for an id registry |
| `01_sword.tscn` existed and `01Sword.tres` referenced it | `a713c93` deleted the scene without repointing the `.tres` | **The sword resource no longer loads**, and the game still boots clean — [P63](#p63--01swordtres-points-at-a-scene-that-no-longer-exists) |
| `Scripts/Components/item_pickup.gd` sat beside the other components | `a713c93` moved it to `Scripts/Items/` | Not a regression — a fix. Item code is now in one tree |

---

## Where the load checks stop

None of the above is caught by:

```bash
godot --headless --quit-after 120
godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
```

Both currently exit `0`. See
[Getting started → What these checks cannot tell you](getting-started.md#what-these-checks-cannot-tell-you)
for what that does and does not prove.

Including, specifically, that **the `attack` action can never fire** — a defect
that is invisible to a clean load, invisible to a clean runtime log, and invisible
to every automated check in the project.