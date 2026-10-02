# Enemies

> **The enemy AI was rewritten, and the enemies were then removed from the run.**
> The old wander / follow / attack state machine and the entire ability system
> were deleted in `9bb0f8a`. Then `5659325` took the `Slime` out of
> `01_combat_room.tscn` and `01bbb2b` took it out of `hub.tscn`. **Verified:**
> `devroom.tscn` is now the only scene that instances an enemy.
> If you are looking for `EnemyFollow`, `AbilityContainer` or `MeleeAttack`, they
> no longer exist — see
> [Resolved problems](known-problems.md#resolved-problems).

`Scripts/Characters/Enemies/`. Five files, about 80 lines total.

| File | Class | Role |
| --- | --- | --- |
| `enemy_base.gd` | `Enemy` | The enemy root body, the `NavigationAgent3D` handle, `speed`, and the `killed` signal |
| `enemy_state_machine.gd` | *(none)* | Generic `Node` that dispatches to child states |
| `enemy_state.gd` | `EnemyState` | Abstract enemy-state base |
| `enemy_idle.gd` | `EnemyIdle` | Stand still, apply gravity |
| `enemy_combat.gd` | `EnemyCombat` | Path toward the player with `NavigationAgent3D` |

## The remaining bug: `EnemyCombat` throws every physics frame

```gdscript
# enemy_combat.gd:20-21
enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.speed
```

Two errors used to sit on those two lines. **`speed` is fixed** — `Enemy` now has
`var speed = 10` — so the `Invalid access to property or key 'speed'` error is
gone. **The `look_at` failure is not**, and it is an independent defect on the
line above:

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
mesh to path on — **and in `devroom` too**, because the `Slime` is parented
*under* the `NavigationRegion3D`, so the two points coincide. `look_at()` is
therefore called with the enemy's own location and refuses.

Two consequences:

- `velocity` keeps whatever the idle branch set it to, `Vector3.ZERO`, so
  `move_and_slide()` moves the enemy nowhere.
- The console is spammed at 60 Hz. (`EnemyBase._ready()` also logs to the debug
  overlay, so the two interleave.)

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

See
[P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere)
— no run room has a mesh, so fixing this alone will not make an enemy move.

## Enemy base

```gdscript
class_name Enemy
extends CharacterBody3D

@onready var nav_agent = $NavigationAgent3D
signal killed
var speed = 10

func _ready() -> void:
    DebugUI.print("Enemy " + name + " initialized")

func _physics_process(_delta: float) -> void:
    if DebugUI.visible:
        if Input.is_action_just_pressed("interact"):
            killed.emit()
            print("slime death")
            queue_free()
    move_and_slide()
```

`nav_agent` is untyped and assumes every enemy scene has a
`NavigationAgent3D` at that exact path. `Slime.tscn` does.

`speed` is a plain `var`, not an `@export`. It is not inspector-tunable and not
saved — fine for a scratch value, but it will need revisiting when the enemy is
finished.

**There is no health, no damage intake and no death handling.** The only removal
path is the debug block. Three problems in it:

- **It is the only way to kill an enemy**, and `BaseRoom` now listens to `killed`,
  so it *does* clear the room — which is why it has not been deleted. Anything you
  build needs a real death path before this can go.
- **The guard does not gate anything.** `DebugUI` starts visible, so
  `DebugUI.visible` is `true` on the first frame of a normal build. See
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **It has no range check**, so `E` anywhere kills every enemy in the room, and
  it uses `Input.is_action_just_pressed()` inside `_physics_process`, which
  re-fires on unrelated events.

### Gravity

Gravity now lives in `EnemyIdle`, **not** in `Enemy`:

```gdscript
# enemy_idle.gd
if not enemy.is_on_floor():
    enemy.velocity += enemy.get_gravity() * _delta
else:
    enemy.velocity = Vector3.ZERO
```

`EnemyCombat` handles the airborne case by transitioning back to idle instead, so
in practice enemies do fall and land. But it means gravity is a *state* behaviour
rather than a property of the body, which is unusual. If a future state forgets
the airborne check, the enemy floats.

Moving gravity into `Enemy._physics_process` (as the player does) would make it
impossible to forget.

### Collision

`Slime.tscn` still sets **neither** `collision_layer` nor `collision_mask`, so the
enemy runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but nothing sets it. The
consequence is unchanged: the enemy **walks through the player**, and any code
querying the `Enemy` layer finds nothing. See
[P32](known-problems.md#p32--the-enemy-is-not-on-the-enemy-physics-layer).

## The enemy state machine

`enemy_state_machine.gd` is a generic `Node`:

```gdscript
@export var initial_state: EnemyState
var current_state: EnemyState
var states: Dictionary = { }
var enemy: Node          # <- set to get_parent() in _ready

func _ready() -> void:
    enemy = get_parent()
    for child in get_children():
        if child is EnemyState:
            states[child.name.to_lower()] = child
            child.state_transitioned.connect(on_child_transition)
    if initial_state:
        initial_state.enter()
        current_state = initial_state
```

It registers `EnemyState` children by lowercased name, connects their
`state_transitioned` signal, enters `initial_state`, and logs the registered
names plus every transition to `DebugUI`. `_process` → `update()` and
`_physics_process` → `physics_update()` are forwarded to the current state.

**It no longer auto-wires dependencies.** The old version located the enemy's
`AnimationPlayer` and `AbilityContainer` and called
`set_references(enemy, anim, abilities)` on every state. That is gone, and with
it the `set_references` convention.

**The new convention is reach-up, not injection:** each state does

```gdscript
func enter():
    enemy = get_parent().get_parent()
    player = get_tree().get_first_node_in_group("player")
```

So a state skips the state machine entirely and takes the body from the
grandparent. That is one line shorter than the old `set_references` dance and it
does not depend on the machine knowing what a state needs — but it hard-codes the
state machine's position in the tree, which is the same trade-off the player
states make with `$"../.."`. The machine's public `enemy` member still exists and
is still set to `get_parent()` in its `_ready()`; nothing reads it any more.

Transition names are the lowercased node names: `EnemyIdle` → `"enemyidle"`,
`EnemyCombat` → `"enemycombat"`.

## States

`enemy_state.gd` (`class_name EnemyState`, `extends Node`) is the abstract base:
signal `state_transitioned` plus no-op `enter` / `exit` / `update` /
`physics_update`. It is a byte-for-byte duplicate of `Scripts/Utility/state.gd`
(`class_name State`), which is now **orphaned** — nothing references it. See
[Dead code](#dead-code) below.

### EnemyIdle

```gdscript
var enemy: Node
var player = Player

func enter():
    enemy = get_parent().get_parent()
    player = get_tree().get_first_node_in_group("player")

func physics_update(_delta: float):
    if not enemy.is_on_floor():
        enemy.velocity += enemy.get_gravity() * _delta
    else:
        enemy.velocity = Vector3.ZERO
```

Two notes:

- **`player` is assigned and never used.** The old `EnemyIdle` used it to detect
  the player within `detect_range` and transition to follow. That check is gone —
  which is why `initial_state = EnemyCombat` can be set: **enemies now chase from
  the instant they spawn, with no detection phase at all.**
- Idle applies gravity. Nothing else does.

### EnemyCombat

```gdscript
func enter():
    enemy = get_parent().get_parent()
    player = get_tree().get_first_node_in_group("player")

func physics_update(_delta: float):
    if !enemy.is_on_floor():
        state_transitioned.emit(self, "enemyidle")
    else:
        enemy.velocity = Vector3.ZERO
        enemy.nav_agent.set_target_position(player.global_position)
        var next_nav_point = enemy.nav_agent.get_next_path_position()
        enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
        enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.speed
```

Reads well — retarget, take the next path point, face it, move toward it. Three
problems:

- **`look_at()` is called with the agent's own position.** See
  [the remaining bug](#the-remaining-bug-enemycombat-throws-every-physics-frame).
- **It chases forever.** There is no range check, no give-up condition and no
  `exit()`. `EnemyFollow` used to bail out past `max_follow_range` (15) and if
  the player was lost. Neither exists now.
- **`player` can be `null`.** `get_first_node_in_group("player")` returns null if
  the player is not in the tree, and `player.global_position` then throws.
  `devroom.tscn` has its own player instance, so this is reachable.

### The state machine is not symmetric

`Slime.tscn` sets `initial_state = NodePath("EnemyCombat")`. Nothing ever emits
`"enemycombat"` — the only `state_transitioned.emit` in the codebase is
`EnemyCombat` → `"enemyidle"`, triggered when the enemy is airborne.

So the machine has one working edge and no way back. Once the enemy lands and
`EnemyIdle` zeroes its velocity, it stays idle forever — `EnemyIdle` never checks
for the player, and does not even use the `player` variable it assigns.

**Verified:** the slime entered in `EnemyCombat` and stayed there through 1.6 s of
simulation, leaving only if it walked off a ledge.

The missing piece is a transition back — a detection range check in `EnemyIdle`,
or a timeout in `EnemyCombat`. Both were present in the deleted `EnemyFollow` and
were not carried across. See
[P40](known-problems.md#p40--the-enemy-state-machine-has-no-way-back-to-combat).

## Navigation

`Slime.tscn` has a `NavigationAgent3D` **with every setting at its default** —
no radius, no height, no avoidance, no `path_desired_distance`, no
`target_desired_distance`, and no `NavigationObstacle3D`.

**A `NavigationRegion3D` with a baked `NavigationMesh` exists in exactly one
place: `devroom.tscn`.** No scene under `Scenes/Levels/Rooms/` has one, and
neither does the hub.

`nav_agent.get_navigation_map()` returns the default world map (non-null), which
is why the calls do not throw, but there is no mesh in it to path on in any run
room. `get_next_path_position()` returns the agent's own position, so the
normalised velocity is `Vector3.ZERO` — the enemy stands still, which is also why
the `look_at` guard is required even in `devroom`, where the agent is parented
under the region it is pathing on.

Two changes are needed for pathfinding to work in the real rooms: a
`NavigationRegion3D` on each room's floor with a baked `NavigationMesh`, and
`target_desired_distance` tuned so the enemy stops at the player instead of trying
to reach their exact position.

In `devroom.tscn` the `Slime` is parented **under** the `NavigationRegion3D`,
alongside the floor geometry. That is not the usual arrangement — regions normally
contain source geometry, not agents — but it does keep both in one place while
baking.

**And there is currently no enemy to path.** The `Slime` was removed from
`01_combat_room.tscn` and from the hub, so `devroom` is the only scene where any
of this is reachable at all. See
[P19](known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left).

## The Slime scene is a placeholder

```gdscript
Slime (CharacterBody3D, Enemy script, groups=["enemy"])
├── MeshInstance3D          ← default 1×1×1 BoxMesh, no material
├── CollisionShape3D        ← default 1×1×1 BoxShape3D
├── StateMachine (initial_state = EnemyCombat)
│   ├── EnemyIdle
│   └── EnemyCombat
└── NavigationAgent3D       ← all defaults
```

**The real slime was deleted.** `Slime.tscn` used to instance
`Assets/Slime/Slime_fbx.fbx` with the model's concave trimesh collision, a
root `AnimationPlayer`, and an `AbilityContainer` holding a `MeleeAttack`. All of
it is gone, replaced by an untextured grey box. `initial_state` is now
`EnemyCombat`, and the node has no `unique_id` collision with the old
`NavigationAgent3D` placement.

This is clearly deliberate scratch work — the commit messages are `nuked the
slime` and `slime fix` — but it means:

- The enemy is a **grey cube**, not a slime.
- The animation system is **gone from the enemy entirely**. `MeleeAttack` was the
  only thing that drove it, and so was the only consumer of the FBX animations.
  `Assets/Slime/` is now unreferenced by any scene.

Do not build on top of this without restoring the model. `Scripts/Utility/state.gd`
is orphaned the same way.

### A committed editor temp file

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is a **30-line editor
scratch file that was committed**. It is a stale copy of `Slime.tscn` from before
the rename: it references `enemy_idle.gd` at the wrong path
(`res://Scenes/Characters/Enemies/enemy_idle.gd`) and a script that never existed
(`res://Scripts/Characters/Enemies/enemy_fight.gd`).

Nothing loads it and nothing imports it, so it is harmless at runtime — but it is
confusing to read, it duplicates a real scene, and it will confuse the next
person grepping for the enemy setup. `git rm` it.

## Dead code

`Scripts/Utility/state.gd` (`class_name State`) is now referenced by **nothing**.
It is a byte-for-byte duplicate of `enemy_state.gd` (`class_name EnemyState`),
which replaced it as the enemy state base.

There are now three near-identical state base classes in the project:

| Class | File | Signal | Used by |
| --- | --- | --- | --- |
| `PlayerState` | `Scripts/Characters/Player/player_state.gd` | `player_state_transitioned` | the 3 player states |
| `EnemyState` | `Scripts/Characters/Enemies/enemy_state.gd` | `state_transitioned` | the 2 enemy states |
| `State` | `Scripts/Utility/state.gd` | `state_transitioned` | **nothing** |

`State` can be deleted outright. Unifying the remaining two is a design call —
they differ in the signal name and in how states obtain their dependencies (the
player states use `$"../.."`; the enemy states use `get_parent().enemy`). Note
that unifying them means picking **one** signal name, which touches every
existing `connect` and `emit` call.

## Placing an enemy in a room

No room scene currently contains an enemy, so this is the checklist for putting
one back. Three things must be true, and only the first already is:

1. **The root node must be in the `enemy` group.** `Slime.tscn` satisfies this;
   the group lives on the root, not the script. Note that `BaseRoom` no longer
   reads it — it counts `Enemy` **class** descendants — so the group is now
   vestigial.
2. **Something must connect `Enemy.killed` to `BaseRoom.on_enemy_killed()`.**
   `BaseRoom._ready()` already does this for every `Enemy` it finds, so this is
   handled.
3. **The room needs a `NavigationRegion3D` with a baked mesh.** None of the six
   run rooms have one. See
   [P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere).

Because (2) is handled, **a room you put an enemy in will clear correctly** —
press `E` and the enemy emits `killed`, `on_enemy_killed()` decrements to zero,
and the doors spawn. But it will not *move* (no navmesh, plus the `look_at`
guard), and `E` kills it from anywhere in the room.

That debug block is the only death path in the project. Building a real one is
the first thing that has to happen before it can be removed — see
[P19](known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left).
