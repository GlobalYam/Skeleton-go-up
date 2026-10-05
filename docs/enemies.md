# Enemies

> **The enemy AI was rewritten, and the enemies were then removed from the run.**
> The old wander / follow / attack state machine and the entire ability system
> were deleted in `9bb0f8a`. Then `5659325` took the `Slime` out of
> `01_combat_room.tscn` and `01bbb2b` took it out of `hub.tscn`. **Verified:**
> `devroom.tscn` is the only scene in the project that instances an enemy.
> If you are looking for `EnemyFollow`, `AbilityContainer` or `MeleeAttack`, they
> no longer exist — see
> [Resolved problems](known-problems.md#resolved-problems).

`Scripts/Characters/Enemies/`. Six files, about 110 lines total.

| File | Class | Role |
| --- | --- | --- |
| `enemy_base.gd` | `Enemy` | The enemy root body, the `NavigationAgent3D` handle, `speed`, and the `killed` signal |
| `enemy_state_machine.gd` | *(none)* | Generic `Node` that dispatches to child states |
| `enemy_state.gd` | `EnemyState` | Abstract enemy-state base |
| `enemy_idle.gd` | `EnemyIdle` | Stand still, apply gravity |
| `enemy_combat.gd` | `EnemyCombat` | Path toward the player with `NavigationAgent3D` |
| `enemy_attack.gd` | `EnemyAttack` | Stand still for 3 seconds facing the player, then resume |

---

## The remaining bug: `EnemyCombat` throws every physics frame

```gdscript
# enemy_combat.gd:19-21
var next_nav_point = enemy.nav_agent.get_next_path_position()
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
- The console is spammed at 60 Hz. (`Enemy._ready()` also logs to the debug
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

---

## Enemy base

```gdscript
class_name Enemy
extends CharacterBody3D

signal killed

@onready var nav_agent = $NavigationAgent3D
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

`nav_agent` is untyped and assumes every enemy scene has a `NavigationAgent3D` at
that exact path. `Slime.tscn` does.

`speed` is a plain `var`, not an `@export`. It is not inspector-tunable and not
saved — fine for a scratch value, but it will need revisiting when the enemy is
finished.

**The only removal path for an enemy is the debug block.** Three problems in it:

- **It is the only way to kill an enemy**, and `BaseRoom` listens to `killed`,
  so it *does* clear the room — which is why it has not been deleted. Anything you
  build needs a real death path before this can go.
- **The guard does not gate anything.** `DebugUI` starts visible, so
  `DebugUI.visible` is `true` on the first frame of a normal build. See
  [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).
- **It has no range check**, so `E` anywhere kills every enemy in the room, and
  it uses `Input.is_action_just_pressed()` inside `_physics_process`, which
  re-fires on unrelated events.

### The enemy does have a health component now

`Slime.tscn` carries a `HealthComponent` child, so **a player attack in
`devroom` will reduce its `current_health`** — once the attack key works. See
[Combat](combat.md).

What that does *not* give you is a death: `HealthComponent.take_damage()` has an
empty `if current_health <= 0: pass`, and nothing connects `HealthComponent` to
`Enemy.killed`. So an enemy can be knocked to `-4` health and still be standing
there, still counting toward `BaseRoom.enemies_remaining`, still blocking the
door. That one missing connection is the whole of
[P53](known-problems.md#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies).

### Gravity

Gravity lives in `EnemyIdle`, **not** in `Enemy`:

```gdscript
# enemy_idle.gd
if not enemy.is_on_floor():
    enemy.velocity += enemy.get_gravity() * _delta
else:
    enemy.velocity = Vector3.ZERO
```

`EnemyCombat` handles the airborne case by transitioning back to idle, so in
practice enemies do fall and land. But it means gravity is a *state* behaviour
rather than a property of the body, which is unusual. `EnemyAttack` has **no**
airborne check at all, so an enemy that enters `EnemyAttack` while airborne would
float. If a future state forgets the check, the enemy floats.

Moving gravity into `Enemy._physics_process` (as the player does) would make it
impossible to forget. See
[P11](known-problems.md#p11--enemies-apply-gravity-only-in-some-states).

### Collision

`Slime.tscn` still sets **neither** `collision_layer` nor `collision_mask`, so the
enemy runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but nothing sets it. The
consequence is unchanged: the enemy **walks through the player**, and any code
querying the `Enemy` layer finds nothing.

One thing does work *because* of this: `Attack`'s mask is `31`, which includes
layer 1, so player attacks do reach the slime. Move the slime to the proper
`Enemy` layer and that connection breaks unless you update `Attack`'s mask too.
See [P32](known-problems.md#p32--the-enemy-is-not-on-the-enemy-physics-layer).

---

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
    DebugUI.print("Enemy StateMachine initialized with states: " + str(states.keys()))
```

It registers `EnemyState` children by lowercased name, connects their
`state_transitioned` signal, enters `initial_state`, and logs the registered names
plus every transition to `DebugUI`. `_process` → `update()` and
`_physics_process` → `physics_update()` are forwarded to the current state.

**It no longer auto-wires dependencies.** The old version located the enemy's
`AnimationPlayer` and `AbilityContainer` and called
`set_references(enemy, anim, abilities)` on every state. That is gone, and with it
the `set_references` convention.

**The new convention is reach-up, and it is not consistent.** Each state resolves
its enemy differently:

| State | How it gets the enemy |
| --- | --- |
| `EnemyIdle.enter()` | `get_parent().enemy` — through the state machine's public member |
| `EnemyAttack.enter()` | `get_parent().enemy` — same |
| `EnemyCombat.enter()` | `get_parent().get_parent()` — skips the machine |

All three then do
`player = get_tree().get_first_node_in_group("player")`.

So the machine's public `enemy` member *is* still read — by two of three states —
and one state bypasses it. Pick one. `get_parent().enemy` is the more robust of
the two, because it fails differently if the machine moves, but nothing enforces
it. See [P28](known-problems.md#p28--the-set_references-convention-is-gone).

Three of the four states also initialise their player reference with a class
rather than an instance:

```gdscript
var player = Player      # assigns the GDScript class object, not a node
```

That works — it is overwritten in `enter()` — but calling `enemy_attack.gd`
outside the tree throws at `enter()`, **verified**:

```
SCRIPT ERROR: Invalid access to property or key 'enemy' on a base object of type 'null instance'.
   at: EnemyAttack.enter (res://Scripts/Characters/Enemies/enemy_attack.gd:9)
```

Transition names are the lowercased node names: `EnemyIdle` → `"enemyidle"`,
`EnemyCombat` → `"enemycombat"`, `EnemyAttack` → `"enemyattack"`.

---

## States

`enemy_state.gd` (`class_name EnemyState`, `extends Node`) is the abstract base:
signal `state_transitioned` plus no-op `enter` / `exit` / `update` /
`physics_update`. It is a byte-for-byte duplicate of `Scripts/Utility/state.gd`
(`class_name State`), which is now **orphaned** — nothing references it. See
[P43](known-problems.md#p43--scriptsutilitystategd-is-orphaned).

### EnemyIdle

```gdscript
var enemy: Node
var player = Player

func enter():
    enemy = get_parent().enemy
    player = get_tree().get_first_node_in_group("player")

func physics_update(_delta: float):
    if not enemy.is_on_floor():
        enemy.velocity += enemy.get_gravity() * _delta
    else:
        enemy.velocity = Vector3.ZERO
```

Two notes:

- **`player` is assigned and never used.** The old `EnemyIdle` used it to detect
  the player within `detect_range` and transition to follow. That check is gone.
- Idle applies gravity. Nothing else reliably does.

### EnemyCombat

```gdscript
var player = Player
var enemy: Node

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

func _on_navigation_agent_3d_target_reached() -> void:
    state_transitioned.emit(self, "enemyattack")
```

Reads well — retarget, take the next path point, face it, move toward it. Four
problems:

- **`look_at()` is called with the agent's own position.** See
  [the remaining bug](#the-remaining-bug-enemycombat-throws-every-physics-frame).
- **It chases forever.** There is no range check, no give-up condition and no
  `exit()`. `EnemyFollow` used to bail out past `max_follow_range` (15) and if the
  player was lost. Neither exists now.
- **`player` can be `null`.** `get_first_node_in_group("player")` returns null if
  the player is not in the tree, and `player.global_position` then throws on the
  same frame. `devroom.tscn` has its own player instance, so this is reachable if
  you ever remove it.
- **`velocity` is assigned twice**, the first assignment being dead. Harmless,
  but the `Vector3.ZERO` line reads as though something depends on it.

### EnemyAttack

```gdscript
var player = Player
var enemy: Node
var attack_timer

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

**It never deals damage.** It sets `velocity` to zero, faces the player, and waits
three seconds. There is no `Weapon`, no `Attack` instantiation and no
`HealthComponent` call anywhere in the enemy code. It is a wind-up animation
stub. See
[P55](known-problems.md#p55--enemyattack-never-deals-damage).

It also re-asserts the nav target every frame while it stands still, which is
pointless and is what causes the `look_at` error to persist after the enemy
arrives.

---

## The state machine has no way back from idle

The transition graph, as it actually is:

```
              _ready() / initial_state
                      │
                      ▼
              ┌───────────────┐
   airborne ─►│  EnemyCombat  │──── target_reached ───┐
              └───────┬───────┘                       │
                      │                        ┌──────▼───────┐
                      │ 3 s elapsed            │ EnemyAttack  │
                      └────────────────────────┤  (no damage) │
                                               └──────┬───────┘
                                                      │ 3 s elapsed
   airborne ─────────────────────────────────────────┘
                      │
                      ▼  ── no edge out ──►  ┌──────────────┐
                                             │   EnemyIdle  │
                                             └──────────────┘
```

`Slime.tscn` sets `initial_state = NodePath("EnemyCombat")`. `EnemyCombat` emits
`"enemyidle"` when airborne and `"enemyattack"` from
`_on_navigation_agent_3d_target_reached`, which **is** wired in the scene file:

```
[connection signal="target_reached" from="NavigationAgent3D"
             to="StateMachine/EnemyCombat" method="_on_navigation_agent_3d_target_reached"]
```

`EnemyAttack` emits `"enemycombat"` after its three seconds. So combat ↔ attack is
a working loop.

**The missing edge is idle → combat.** `EnemyIdle` never checks for the player, and
does not even use the `player` variable it assigns. So once an enemy lands it is
idle forever.

Both deleted states had logic the rewrite did not carry over:

| Old behaviour | Old file | Still present? |
| --- | --- | --- |
| Detect the player within `detect_range` (10) → follow | `EnemyIdle` | **no** |
| Give up past `max_follow_range` (15) → idle | `EnemyFollow` | **no** |
| Re-acquire the player → follow | `EnemyFollow` | **no** |
| Stop past `min_attack_range` (2) → attack | `EnemyFollow` | **replaced by `target_reached`** |

**Fix:** add a detection check to `EnemyIdle` that emits `"enemycombat"`, and a
give-up condition in `EnemyCombat` that emits `"enemyidle"`. See
[P40](known-problems.md#p40--the-enemy-state-machine-has-no-way-back-from-idle).

---

## Navigation

`Slime.tscn` has a `NavigationAgent3D` with **almost every setting at its default**
— the only non-default is `target_desired_distance = 3.0`. No radius, no height,
no avoidance, no `path_desired_distance`, and no `NavigationObstacle3D`.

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

**And there is currently no enemy to path.** See
[P19](known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die).

---

## The Slime scene is a placeholder

```
Slime (CharacterBody3D, Enemy script, groups=["enemy"],
       collision_layer/mask unset → 1/1)
├── MeshInstance3D          ← default 1×1×1 BoxMesh, no material
├── CollisionShape3D        ← default 1×1×1 BoxShape3D
├── StateMachine (initial_state = EnemyCombat)
│   ├── EnemyIdle
│   ├── EnemyCombat
│   └── EnemyAttack
├── NavigationAgent3D       ← defaults, target_desired_distance = 3.0
└── HealthComponent         ← health_component.gd on a bare Node
```

**The real slime was deleted.** `Slime.tscn` used to instance
`Assets/Slime/Slime_fbx.fbx` with the model's concave trimesh collision, a root
`AnimationPlayer`, and an `AbilityContainer` holding a `MeleeAttack`. All of it is
gone, replaced by an untextured grey box. `initial_state` is now `EnemyCombat`, and
the `HealthComponent` was added in `4107b10`.

There is no `Assets/Slime/` folder any more — the art and its licence file went
with the scene. `Assets/3D/Hub_scenes/target_dummy.tscn` is the closest existing
prop if you want something humanoid.

This is clearly deliberate scratch work — the commit messages are `nuked the
slime` and `slime fix` — but it means:

- The enemy is a **grey cube**, not a slime.
- The animation system is **gone from the enemy entirely**. `MeleeAttack` was the
  only thing that drove it, and so was the only consumer of the FBX animations.

Do not build on top of this without restoring the model. See
[P41](known-problems.md#p41--the-slime-scene-is-a-grey-box-placeholder).

### A committed editor temp file

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is an editor scratch file
that **is committed**. It is a stale copy of `Slime.tscn` from before the rename:

- it references `enemy_idle.gd` at the wrong path
  (`res://Scenes/Characters/Enemies/enemy_idle.gd`);
- it references `res://Scripts/Characters/Enemies/enemy_fight.gd`, a script that
  never existed — the state was renamed to `enemy_combat.gd`;
- its state node is still named `EnemyFight`.

Nothing loads it and nothing imports it, so it is harmless at runtime — but it is
confusing to read, it duplicates a real scene, and it will confuse the next
person grepping for the enemy setup. `git rm` it. See
[P42](known-problems.md#p42--a-committed-editor-temp-file).

---

## Dead code

`Scripts/Utility/state.gd` (`class_name State`) is referenced by **nothing**.
It is a byte-for-byte duplicate of `enemy_state.gd` (`class_name EnemyState`),
which replaced it as the enemy state base.

There are three near-identical state base classes in the project:

| Class | File | Signal | Used by |
| --- | --- | --- | --- |
| `PlayerState` | `Scripts/Characters/Player/player_state.gd` | `player_state_transitioned` | the 3 player states |
| `EnemyState` | `Scripts/Characters/Enemies/enemy_state.gd` | `state_transitioned` | the 3 enemy states |
| `State` | `Scripts/Utility/state.gd` | `state_transitioned` | **nothing** |

`State` can be deleted outright. Unifying the remaining two is a design call —
they differ in the signal name and in how states obtain their dependencies (the
player states use `get_parent().player`; the enemy states split between
`get_parent().enemy` and `get_parent().get_parent()`). Unifying them means picking
**one** signal name, which touches every existing `connect` and `emit` call.

---

## Placing an enemy in a room

No room scene currently contains an enemy, so this is the checklist for putting
one back. Four things must be true, and only the first two already are:

1. **The root node must use `enemy_base.gd`** so `find_children("*", "Enemy", …)`
   finds it. (The `enemy` *group* on `Slime.tscn` is vestigial — `BaseRoom` counts
   by class, not by group.)
2. **The room needs a `NavigationRegion3D` with a baked mesh.** None of the run
   rooms have one. See
   [P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere).
3. **`HealthComponent.died` must reach `Enemy.killed`.** Not implemented — see
   [P53](known-problems.md#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies).
4. **The room's spawn marker must be named `SpawnPoint`.** Three rooms get this
   wrong — see
   [P49](known-problems.md#p49--three-combat-rooms-name-their-spawn-marker-spawnposition).

`BaseRoom._ready()` already connects `Enemy.killed` to `on_enemy_killed()` for
every `Enemy` it finds, so **a room you put an enemy in will clear correctly** the
moment something can emit `killed` — press `E` today and it does. But the enemy
will not *move* (no navmesh, plus the `look_at` guard), and `E` kills it from
anywhere in the room.

That debug block is the only death path in the project. Building a real one is the
first thing that has to happen before it can be removed.