# Player

`Scripts/Characters/Player/`. Six files, about 150 lines total.

| File | Class | Role |
| --- | --- | --- |
| `player_script.gd` | `Player` | The body: movement, input, attack hook, save bridge |
| `player_state_machine.gd` | *(none)* | Generic `Node` that dispatches to child states |
| `player_state.gd` | `PlayerState` | Abstract state base |
| `player_idle.gd` / `player_move.gd` / `player_dash.gd` | `PlayerIdle` / `PlayerMove` / `PlayerDash` | The three states |

---

## player_script.gd

`class_name Player`, `extends CharacterBody3D`. The scene root of
`skellington.tscn` is named `Player` and is in the **`player`** group, which is how
every other system finds it.

The node is deliberately thin. **It owns no stat properties at all** — no `speed`,
no `move_speed`, no `max_health`, no `damage`, no stamina. All of that lives in one
`PlayerStats` resource:

```gdscript
@onready var skeleton: Node3D = $skeleton
@onready var inventory: InventoryManager = $InventoryManager

#var inventory: Array[EquipmentData] = []     <-- dead, delete it

var pause_menu: PauseMenu
var target_pos

@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
# The weapon/attack used by the player
@export var player_weapon: Weapon
```

`player_stats` is assigned in the scene to
`Resources/Characters/Player/average_skeleton.tres`, a `PlayerStats` with every
field at its default. The `#NOTE` is a good instinct: an `@export`ed stat resource
is exactly the hook a class/archetype system would hang off. The catch is that it
is a **shared** resource — see
[Save & stats → Shared resources](save-and-stats.md#playerstats-is-a-shared-resource).

> There is a **commented-out** `var inventory: Array[EquipmentData] = []` directly
> above these. It was a third, never-read copy of the same concept that
> `InventoryManager.storage` now owns. Delete the dead line when convenient.

### `_ready()`

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()
```

Four things, and the order is load-bearing:

1. **The pause menu is found by group** rather than by path, so the player still
   works without one.
2. **`stats_changed` is connected before the initial apply,** then the handler is
   called once by hand. `stats_changed` only fires on *changes*, so without the
   manual call a player who spawns already wearing a saved item starts with
   `bonus_* = 0`.
3. **`load_game(1)` is unconditional and hardcoded.** Every player spawn reads
   `user://save_slot_1.tres`, before the player has touched an input. There is no
   new-game path, no slot UI, and it re-fires on the `R` reload key. See
   [P15](known-problems.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
4. **`_on_inventory_changed()` runs *after* the load,** because `load_game()` may
   have replaced `player_stats` with a fresh `duplicate()` — and `duplicate()`
   wipes the `bonus_*` layer. Recomputing last is the robust order: it does not
   care whether the load succeeded.

### `_on_inventory_changed()` — the equipment seam

```gdscript
func _on_inventory_changed():
    inventory.apply_equipment_bonuses(player_stats)
```

The whole equipment-to-stats path is this one line. The player subscribes to its
own `InventoryManager`; the manager stays ignorant of `PlayerStats`. See
[Finishing the inventory → the wiring](inventory.md#the-wiring-to-stats).

### `get_input()` — movement

```gdscript
var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
var direction := (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()
var look_dir = velocity
look_dir.y = 0
if look_dir.length() >= 0.01:
    target_pos = global_position - look_dir
    skeleton.look_at(target_pos, Vector3.UP)
if direction:
    velocity.x = direction.x * player_stats.total_move_speed
    velocity.z = direction.z * player_stats.total_move_speed
else:
    velocity.x = move_toward(velocity.x, 0, player_stats.total_move_speed)
    velocity.z = move_toward(velocity.z, 0, player_stats.total_move_speed)
```

- `Input.get_vector` returns a normalised diagonal, so a corner input yields
  `(-0.707, 0, -0.707)`, not `(1, 0, 1)`.
- `transform.basis * …` converts input space to world space. The **player body
  never rotates** — only `skeleton` does — so `transform.basis` is effectively
  identity, and the movement frame is fixed.
- **All movement is rotated 45° from the world axes.** `Vector3(x + y, 0, y - x)`
  is a 45° rotation of the input vector. **Verified:**
  `W` → `(-0.707, 0, -0.707)`, `D` → `(0.707, 0, -0.707)`. Every one of the eight
  directions lands on a diagonal. This almost certainly *is* deliberate — an
  isometric camera at offset `(8, 12, 8)` puts the world axes at 45° on screen, so
  a 45° input skew makes `W` read as "up the screen". But it is **not** genuinely
  camera-relative: if the camera is ever rotated, the controls will not follow.
  See [P54](known-problems.md#p54--movement-is-rotated-45-degrees-from-the-world-axes).
- **Horizontal velocity is set directly** from `player_stats.total_move_speed`.
  There is no acceleration term. With no input, velocity is lerped to zero with
  `move_toward` using `total_move_speed` as the *per-physics-frame* step, so
  deceleration is effectively instant and there is nothing to tune.
- This is not a state bug: `velocity` really is `Vector3.ZERO` at rest, so the
  Idle↔Move transitions fire correctly.

The skeleton model rotates to face movement via
`skeleton.look_at(global_position - velocity, Vector3.UP)`. The negation looks
wrong but is correct — the imported `skeleton.blend` instance is pre-rotated 180°
on Y in the scene file, so its front is `+Z`. The same fact is why
`WeaponComponent.facing_positive_z` is set on the player.

`_physics_process(delta)` applies gravity when airborne with `get_gravity()` and
calls `move_and_slide()`. The `delta` parameter is untyped, unlike the rest of the
codebase.

### `_unhandled_input(event)` — everything else

```gdscript
@warning_ignore("unused_parameter")
func _unhandled_input(event: InputEvent) -> void:
    if Input.is_action_just_pressed("interact"):
        %PlayerInteractComponent.interact()
        if DebugUI.visible:
            player_stats.base_max_health += 5
            DebugUI.print(str(player_stats.total_max_health))
    if Input.is_action_just_pressed("pause"):
        if pause_menu != null:
            pause_menu.pause()
    if Input.is_action_just_pressed("reset"):
        get_tree().reload_current_scene()
```

Three separate problems here, all documented:

- **The `event` parameter is ignored** in favour of the global
  `Input.is_action_just_pressed()` query, which re-fires on *any* unhandled event
  that arrives while the action is held or buffered — mouse motion included. The
  correct form is `event.is_action_pressed("interact")`. See
  [P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).
- **The `if DebugUI.visible:` guard does not gate the stat mutation.**
  `DebugUI` is a `CanvasLayer` and `debug_ui.tscn` never sets `visible = false`,
  so it starts visible and the branch is taken on the first frame of a normal
  build. The `` ` `` key toggles the log, but hiding it does not disable this
  code. See
  [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).
- **`R` reloads the scene** with no menu entry and no debug gate. See
  [P23](known-problems.md#p23--r-reloads-the-scene-in-a-shipped-build).

Note that the mutation writes `base_max_health`, which is *saved* — and is
completely disconnected from the player's real health, which lives in
`HealthComponent.max_health` and defaults to a hardcoded `10.0`. See
[Combat](combat.md).

### `attack()`

```gdscript
# Called by the states that are allowed to attack (idle, move)
func attack():
    DebugUI.print("Attack")
    player_weapon.attack()
```

Called from `PlayerIdle.physics_update` and `PlayerMove.physics_update` on
`Input.is_action_just_pressed("attack")`. **That action never fires** — it is
bound to a nonexistent input device — so this method is currently unreachable
from gameplay. See
[Combat](combat.md) and
[P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device).

### The save bridge

```gdscript
func populate_save_data(target: PlayerStats) -> void:
    if player_stats == null or target == null or target == player_stats:
        print("No save written, something is missing")
        return
    #NOTE: If adding new stats to the player_stats.gd, they need to be added here aswell
    target.base_max_health   = player_stats.base_max_health
    ...                                     # all ten, field by field
    target.inventory         = player_stats.inventory.duplicate(true)

func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        print("Save not loaded. No source in load_from_save_data.")
        return
    player_stats = source.duplicate(true) as PlayerStats
    _on_inventory_changed()
```

**Both halves work.** The write copies field by field *into* the parameter
(`target` is a parameter — rebinding it would be discarded on return) and
deliberately leaves out `bonus_*`, which is derived state. The read `duplicate()`s
rather than aliasing, then recomputes the bonuses.

Two things to remember when you add a stat: **add a line to
`populate_save_data()`**, and **bump `SaveGame.CURRENT_VERSION`**. See
[Save & stats → How to add a stat](save-and-stats.md#5-how-to-add-a-stat).

`target.inventory` is copied faithfully, but **nothing ever writes to
`player_stats.inventory`**, so it is always empty in both directions. See
[P17](known-problems.md#p17--equipment-is-not-saved).

### Scene hierarchy

```
Player (CharacterBody3D, Player script, group "player",
        collision_layer = 2, collision_mask = 125,
        player_stats = average_skeleton.tres, player_weapon = WeaponComponent)
├── PhantomCamera3D (isometric follow camera, top_level)
├── Camera3D
│   └── PhantomCameraHost
├── skeleton (skeleton.blend model, faces the movement direction, pre-rotated 180°)
│   └── CollisionShape3D (inherited from the imported blend, disabled = true)
├── CollisionShape3D (capsule, height 2.25, radius default 0.5)
├── PlayerStateMachine (initial_state = PlayerIdle)
│   ├── PlayerIdle
│   ├── PlayerMove
│   └── PlayerDash
├── GameUI (HUD)
│   └── PauseMenu
├── PlayerInteractComponent (Area3D, unique name %PlayerInteractComponent)
├── InventoryManager (Node, inventory_manager.gd)
├── WeaponComponent (weapon_component.tscn, facing_node = ../skeleton,
│                    facing_positive_z = true)
└── HealthComponent (health_component.gd on a bare Node)
```

`HealthComponent` is attached as a bare `Node` rather than by instancing
`Scenes/Components/health_component.tscn`, so that scene is an orphan. See
[Combat](combat.md).

---

## The player state machine

`player_state_machine.gd` is a generic `Node` that:

1. Scans its children for `PlayerState` nodes and registers them in a dictionary
   keyed by lowercased node name — so the state node must be named after the
   transition target (`PlayerMove` → `"playermove"`).
2. Calls `enter()` on the exported `initial_state` (`PlayerIdle` in the scene).
3. Forwards `_process` → `update()` and `_physics_process` → `physics_update()`.
4. Handles transitions: states emit `player_state_transitioned(self, "statename")`.
   The machine ignores transitions from any state that is not the current one,
   then calls `exit()` on the old state and `enter()` on the new one.

`player = get_parent()` is captured in `_ready()`, and the states reach the player
through `get_parent().player` rather than `$"../.."`.

There is **no error handling and no logging** — a transition to a name that does
not match a registered state is silently dropped, and a throw inside `enter()`
does not stop the machine from marking the state current. Both properties combined
to produce the dash's old softlock; see
[Conventions → Renaming a property on a shared node](conventions.md#renaming-or-removing-a-property-on-a-shared-node).

`player_state.gd` (`class_name PlayerState`, `extends Node`) is the abstract base:
signal `player_state_transitioned` and no-op `enter` / `exit` / `update` /
`physics_update`.

### PlayerIdle

```gdscript
func enter():
    player = get_parent().player
    player.velocity = Vector3.ZERO

func physics_update(_delta: float):
    player.get_input()
    if Input.is_action_just_pressed("attack"):
        player.attack()
    if player.velocity != Vector3.ZERO:
        player_state_transitioned.emit(self, "playermove")
```

Note what is **not** here: any check for the `dash` action. **That is
intentional** — dashing requires momentum, so the dash transition lives only in
`PlayerMove` and pressing `Shift` at a standstill is meant to do nothing.

The one edge case worth knowing: a dash press is only honoured on a physics frame
where the player is *still* moving. `PlayerMove` checks the idle transition
first, so if you tap `Shift` and release the movement key on the same frame, it
emits `"playeridle"`, the machine commits that, and the later `"playerdash"`
emit is rejected by its `if state != current_state: return` guard. Release the
movement key a frame later and the dash lands.

### PlayerMove

Drives the player through `player.get_input()`, then transitions to `playeridle`
when velocity hits zero, or to `playerdash` when `dash` is pressed. It also
forwards `attack` to `player.attack()`.

The two checks are **not** `else if` — a frame can emit both. The idle emit wins
because the machine processes it first and then rejects the second. The practical
effect is the edge case described under [PlayerIdle](#playeridle).

### PlayerDash

**The dash works.** It was broken across three commits and was fixed in
`bd0575e`.

```gdscript
@onready var skeleton: Node3D = $"../../skeleton"

@export var dash_bonus: float = 20
@export var dash_time: float = 2

var dash_timer: float
var stats: PlayerStats
var player: Player

func enter():
    player = get_parent().player
    stats = player.player_stats
    if player and stats:
        stats.bonus_move_speed += dash_bonus     # <-- bonus_* is a plain, writable var
        dash_timer = 0
        player.get_input()

func physics_update(_delta: float):
    dash_timer += 10 * _delta
    skeleton.rotate_object_local(Vector3.UP, 20 * _delta)
    stats = player.player_stats
    if player and stats:
        if dash_timer >= dash_time:
            stats.bonus_move_speed -= dash_bonus
            player.get_input()
            if player.velocity == Vector3.ZERO:
                player_state_transitioned.emit(self, "playeridle")
            else:
                player_state_transitioned.emit(self, "playermove")
```

The fix is the choice of **which** field to write:

- `total_move_speed` is a **getter-only** property. Assigning to it — with dot
  syntax or `set()` — is **silently ignored**: no error, no warning, the value
  simply does not change. **Verified**: `total_attack = 999.0` on a stat reading
  `42.0` leaves it at `42.0`.
- `bonus_move_speed` is a plain script `var`, so `+=` works. `total_move_speed`
  then reports `base_move_speed + bonus_move_speed` = `10 + 20` = `30`, and
  `get_input()` picks that up on its next call.

So the dash **triples movement speed** for its duration, and then restores it.
`dash_timer += 10 * delta` against `dash_time = 2` means **0.2 seconds** of real
time, during which the skeleton spins at 20 rad/s about Y.

Two things this design gets right that are worth preserving:

- **`base_move_speed` is untouched.** It is a **saved** field, so a dash that
  wrote to it would permanently upgrade the character on every dash.
- **The bonus is symmetric** — added on `enter`, subtracted on exit — so
  `duplicate()` wiping the layer, or a load landing mid-dash, cannot leave a
  permanent speed boost.

Two things it does not:

- **There is no cooldown.** You can dash again the frame after the dash ends, so
  with `W` held you are effectively at 30 speed 50 % of the time. If that is not
  the intent, the dash needs its own timer.
- **`dash_bonus` is added to a field that equipment also writes.** A `+20` speed
  ring and a dash stack, which is probably intended, but note that
  `update_equipment_bonuses()` **zeroes** `bonus_move_speed` — so equipping
  anything *during* a dash silently cancels the dash boost.

> For the record, this is the fourth time this specific state has been broken.
> `8263076` renamed `player.speed` → `player.move_speed` and left the state
> assigning to the dead field (runtime error). `e123347` deleted `move_speed` from
> `Player` in favour of `player_stats.total_move_speed` and broke it again as a
> **softlock**, because the error landed before the state emitted its transition.
> `3aad97a` re-pointed it at the resource and made it a **silent no-op** by
> writing the getter. `bd0575e` fixed it by writing `bonus_move_speed`. The
> recurring cause is writing to shared state from a state — see
> [Conventions](conventions.md#renaming-or-removing-a-property-on-a-shared-node).

---

## Camera

The player scene uses **PhantomCamera3D** from the `phantom_camera` addon: an
isometric follow camera with `follow_mode = 2` (isometric-style),
`follow_offset = Vector3(8, 12, 8)`, `follow_damping = true`, and `top_level = true`
so it is not parented under the moving body. A plain `Camera3D` with a
`PhantomCameraHost` sits underneath, also `top_level`, at the same transform.

`follow_mode = 2` plus a fixed offset is why the 45° input skew in `get_input()`
lines up with the screen — see [P54](known-problems.md#p54--movement-is-rotated-45-degrees-from-the-world-axes).

If you ever rotate the camera, `get_input()` will not follow it, because it uses
the *player's* basis rather than the camera's. The fix is a single line:

```gdscript
var direction := (get_global_transform().basis * …).normalized()
```
→
```gdscript
var cam_basis := get_viewport().get_camera_3d().global_basis
var direction := (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
```

---

## How gameplay code should read stats

There is exactly one supported path:

```gdscript
var stats: PlayerStats = player.player_stats
var speed := stats.total_attack
```

Read `total_*`, never `base_*` and never `bonus_*`. `total_*` is a computed
getter, so it cannot drift — and assigning to one is **silently ignored**. `base_*`
is the character's own value and may be changed by upgrades; `bonus_*` is a cache
recomputed from equipment and is **reset by `duplicate()`**.

Do not cache a stat on the player node. `player_script.gd` has no stat fields and
that is deliberate: a second copy is exactly what made the old save system
unreliable.

**Two stats are now consumed, not one:**

| Stat | Read by |
| --- | --- |
| `total_move_speed` | `Player.get_input()` — and `PlayerDash` raises it via `bonus_move_speed` |
| `total_attack` | **nothing** — `Attack.damage` is a hardcoded `1` |

The other eight have no readers either. There is no health, damage, crit or
defence consumer anywhere in the project. See
[Combat](combat.md) and
[Finishing the inventory → Step 7](inventory.md#step-7--give-the-stats-something-to-read).