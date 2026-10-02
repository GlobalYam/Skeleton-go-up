# Player

`Scripts/Characters/Player/`. Four files, roughly 120 lines total.

| File | Class | Role |
| --- | --- | --- |
| `player_script.gd` | `Player` | The body: movement, input, camera-facing, save bridge |
| `player_state_machine.gd` | *(none)* | Generic `Node` that dispatches to child states |
| `player_state.gd` | `PlayerState` | Abstract state base |
| `player_idle.gd` / `player_move.gd` / `player_dash.gd` | `PlayerIdle` / `PlayerMove` / `PlayerDash` | The three states |

## player_script.gd

`class_name Player`, `extends CharacterBody3D`. The scene root of
`skellington.tscn` is named `Player` and is in the **`player`** group, which is
how every other system finds it.

The node is deliberately thin. **It owns no stat properties at all** — no
`speed`, no `move_speed`, no `max_health`, no `damage`, no stamina. All of that
lives in one `PlayerStats` resource:

```gdscript
@onready var skeleton: Node3D = $skeleton
@onready var inventory: InventoryManager = $InventoryManager

var pause_menu: PauseMenu
var target_pos

@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
```

`player_stats` is assigned in the scene to
`Resources/Characters/Player/average_skeleton.tres`, which is a `PlayerStats` with
every field at its default. The `#NOTE` is a good instinct: an `@export`ed stat
resource is exactly the hook a class/archetype system would hang off. The catch
is that it is a **shared** resource — see
[Save & stats → Shared resources](save-and-stats.md#playerstats-is-a-shared-resource).

> There is a **commented-out** `var inventory: Array[EquipmentData] = []` directly
> above these. It was a third, never-read copy of the same concept that
> `InventoryManager.storage` now owns. `Player.inventory` is the manager node, not
> an array — see [P37](known-problems.md#resolved-problems). Delete the dead line
> when convenient.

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
func _on_inventory_changed() -> void:
    inventory.apply_equipment_bonuses(player_stats)
```

The whole equipment-to-stats path is this one line. The player subscribes to its
own `InventoryManager`; the manager stays ignorant of `PlayerStats`. See
[Finishing the inventory → the wiring](inventory.md#the-wiring-to-stats).

### `get_input()` — movement

```gdscript
var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
var direction := (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()
```

- `Input.get_vector` returns a normalised diagonal, so a corner input yields
  `(-0.707, 0, -0.707)`, not `(1, 0, 1)`.
- The basis transform converts input space to world space so WASD is
  camera-relative.
- **Horizontal velocity is set directly** from `player_stats.total_move_speed`.
  There is no acceleration term. With no input, velocity is lerped to zero with
  `move_toward` using `total_move_speed` as the *per-physics-frame* step, so
  deceleration is effectively instant and there is nothing to tune.
- This is not a state bug: `velocity` really is `Vector3.ZERO` at rest, so the
  Idle↔Move transitions fire correctly.

The skeleton model rotates to face movement via
`skeleton.look_at(global_position - velocity, Vector3.UP)`. The negation looks
wrong but is correct — the imported `skeleton.blend` instance is pre-rotated 180°
on Y in the scene file.

`_physics_process(delta)` applies gravity when airborne with `get_gravity()` and
calls `move_and_slide()`. The `delta` parameter is untyped, unlike the rest of the
codebase.

### `_unhandled_input(event)` — everything else

```gdscript
func _unhandled_input(event: InputEvent) -> void:
    if Input.is_action_just_pressed("interact"):
        %PlayerInteractComponent.interact()
        if DebugUI.visible:
            player_stats.base_max_health += 5
            DebugUI.print(str(player_stats.base_max_health))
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
  correct form is `event.is_action_pressed("interact")`. Measured: four logical
  presses produced five health increments. See
  [P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).
- **The `if DebugUI.visible:` guard does not gate the stat mutation.**
  `DebugUI` is a `CanvasLayer` and `debug_ui.tscn` never sets `visible = false`,
  so it starts visible and the branch is taken on the first frame of a normal
  build. The `` ` `` key toggles the log, but hiding it does not disable this
  code. See
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **`R` reloads the scene** with no menu entry and no debug gate. See
  [P23](known-problems.md#p23--r-reloads-the-scene-in-a-shipped-build).

### The save bridge

```gdscript
func populate_save_data(target: PlayerStats) -> void:
    if player_stats == null or target == null or target == player_stats:
        return
    # field-by-field copy into target, including base_life_steal
    target.inventory         = player_stats.inventory.duplicate(true)

func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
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

### Scene hierarchy

```
Player (CharacterBody3D, Player script, group "player", player_stats = average_skeleton.tres)
├── PhantomCamera3D (isometric follow camera, top_level)
├── Camera3D
│   └── PhantomCameraHost
├── skeleton (skeleton.blend model, faces the movement direction)
│   └── CollisionShape3D (inherited from the imported blend, disabled)
├── CollisionShape3D (capsule, height 2.25)
├── PlayerStateMachine
│   ├── PlayerIdle
│   ├── PlayerMove
│   └── PlayerDash
├── GameUI (HUD)
│   └── PauseMenu
├── PlayerInteractComponent (Area3D, unique name %PlayerInteractComponent)
└── InventoryManager (Node, inventory_manager.gd)
```

`InventoryManager` is instanced here as a plain child node. It is **not** an
autoload, so it exists once per player, and `Player.inventory` is a typed
reference to it. See [Finishing the inventory](inventory.md).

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

There is **no error handling and no logging** — a transition to a name that does
not not match a registered state is silently dropped, and a throw inside
`enter()` does not stop the machine from marking the state current. Both of those
properties combined to produce the dash's old softlock; see
[Conventions → Renaming a property on a shared node](conventions.md#renaming-or-removing-a-property-on-a-shared-node).

`player_state.gd` (`class_name PlayerState`, `extends Node`) is the abstract base:
signal `player_state_transitioned` and no-op `enter` / `exit` / `update` /
`physics_update`.

### PlayerIdle

```gdscript
func enter():
    player.velocity = Vector3.ZERO

func physics_update(_delta: float):
    player.get_input()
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
when velocity hits zero, or to `playerdash` when `dash` is pressed.

The two checks are **not** `else if` — a frame can emit both. The idle emit wins
because the machine processes it first and then rejects the second. The practical
effect is the edge case described under [PlayerIdle](#playeridle).

### PlayerDash

```gdscript
@export var dash_speed: float = 30
@export var dash_time: float = 2

func enter():
    stats = player.player_stats
    if player and stats:
        normal_speed = stats.total_move_speed
        stats.total_move_speed = dash_speed     # <-- silent no-op
        dash_timer = 0
        player.get_input()
```

**The dash enters and exits correctly, but never changes the player's speed.**

The state machine reaches it correctly from `PlayerMove` while the player is
moving, and `normal_speed` is captured properly. The single defect is the write:

1. **The speed write is silently discarded.** `total_move_speed` is a
   getter-only property on `PlayerStats` (`get: return base_move_speed +
   bonus_move_speed`). GDScript has no setter for it, and assigning to it —
   whether with `stats.total_move_speed = 30` or `stats.set("total_move_speed", 30)`
   — is **silently ignored**. No error, no warning, the value simply does not
   change. `Player.get_input()` keeps reading `10.0`.

**Verified** driving the real state machine with `W` held:

```
[C] state=PlayerMove (W still held)
[C] Shift pressed, W STILL HELD -> state=PlayerMove
[D] DURING dash: normal_speed =10.0  dash_timer =2.0/ dash_time =2.0
[D]   total_move_speed =10.0 (dash_speed =30.0)
[D]   base_move_speed  =10.0 (SAVED field - must stay 10.0)
[E] after dash: state=PlayerMove  total_move_speed=10.0
```

`normal_speed = 10.0` proves the state is entered and the getter is read
correctly. `total_move_speed` staying at `10.0` across the whole dash is the
no-op.

What the dash *does* do: enter, spin the skeleton 20 rad/s about Y via
`rotate_object_local`, run `dash_timer += 10 * delta` until it passes `dash_time`
(2, so 0.2 s of real time), restore the speed (also a no-op), re-sample input,
and transition back to `playeridle` or `playermove`. It is a cosmetic spin.

`base_move_speed` is correctly left untouched throughout, which matters — it is a
**saved** field, so a dash that wrote to it would permanently upgrade the
character on every dash.

The fix is not to write to `total_move_speed`. `total_*` is read-only by design.
The dash needs to own a speed multiplier, or `Player.get_input()` needs to accept
a multiplier from the current state:

```gdscript
# player_script.gd
var speed_multiplier: float = 1.0

func get_input():
    ...
    var speed := player_stats.total_move_speed * speed_multiplier
```

Then `PlayerDash` sets `player.speed_multiplier = dash_speed / normal_speed` on
enter and `1.0` on exit, and leaves `PlayerStats` untouched.

See [P5](known-problems.md#p5--the-dash-writes-to-a-read-only-getter).

> This is the third time this specific state has been broken. `8263076` renamed
> `player.speed` → `player.move_speed` and fixed the state; `e123347` deleted
> `move_speed` from `Player` in favour of `player_stats.total_move_speed` and
> broke it again as a softlock; `3aad97a` re-pointed it at the resource and it is
> now a silent no-op. The recurring cause is writing to a shared stat from a
> state — see
> [Conventions](conventions.md#renaming-or-removing-a-property-on-a-shared-node).

## Camera

The player scene uses **PhantomCamera3D** from the `phantom_camera` addon:
an isometric follow camera with `follow_mode = 2` (isometric-style),
`follow_offset = Vector3(8, 12, 8)`, damping enabled, and `top_level` set so it is
not parented under the moving body. A plain `Camera3D` with a `PhantomCameraHost`
sits underneath.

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

**One stat is actually consumed today:** `total_move_speed`, in `get_input()`.
The other nine have no readers. See
[Finishing the inventory → Step 7](inventory.md#step-7--give-the-stats-something-to-read).
