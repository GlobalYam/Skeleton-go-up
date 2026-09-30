# Enemies

`Scripts/Characters/Enemies/`. Nine files, about 400 lines total.

| File | Class | Role |
| --- | --- | --- |
| `enemy_base.gd` | `Enemy` | The enemy root body |
| `enemy_state_machine.gd` | *(none)* | Generic `Node` that dispatches to child states **and auto-wires their dependencies** |
| `ability_container.gd` | `AbilityContainer` | Holds abilities, hands one out on request |
| `enemy_ability.gd` | `EnemyAbility` | Abstract ability base |
| `melee_attack.gd` | `MeleeAttack` | The only concrete ability |
| `state.gd` | `State` | The **generic** state base, separate from `PlayerState` |
| `idle.gd` / `follow.gd` / `attack.gd` | `EnemyIdle` / `EnemyFollow` / `EnemyAttack` | The three states |

> `State` and `PlayerState` are near-duplicates: same signal shape, same four
> no-op virtuals. `State` additionally never declares `set_references()`, which
> every enemy state implements. Consolidating them is an open tidy-up, not a bug.

## Enemy base

```gdscript
class_name Enemy
extends CharacterBody3D

signal killed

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

**There is no health, no damage intake and no death handling.** The slime cannot
be hurt. Its only removal path is the debug block above.

Three problems in that block, all of which matter:

- **`killed.emit()` has no listeners.** Confirmed headlessly:
  `slime.get_signal_connection_list("killed").size() == 0`. Nothing calls
  `BaseRoom.on_enemy_killed()`, so an enemy in a room means the room never
  clears. That is exactly what makes
  [`01_combat_room` a dead end](known-problems.md#p1--01_combat_room-is-a-dead-end).
- **The guard does not gate anything.** `DebugUI.visible` is always true; see
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
  This is the same failure shape as the player's `E` handler, in a second place.
- **It uses `Input.is_action_just_pressed()` inside `_physics_process`,** which
  has the same duplicate-event problem as the player's
  [P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).
  It also has no range check, so pressing `E` anywhere kills every enemy in the
  room.
- **`queue_free()` here is what triggers
  [P2](known-problems.md#p2--room-enemy-counting-counts-the-room-being-freed):**
  freeing the last enemy during a room transition leaves the *next* room
  inheriting a stale count.

### No gravity

`Enemy` applies no gravity. `_physics_process` only calls `move_and_slide()`, so
`velocity.y` stays `0.0` forever and the body never falls. The slime in
`01_combat_room.tscn` is placed at `(-10.73, 0, -0.98)`, which is **outside the
10×10 floor** — half-extent 5. It therefore hovers in mid-air beside the room and
wanders around in the void. Confirmed headlessly: after 1.3 s of simulation its
`global_position` is still `(-10.73, 0.0, -0.98)`. See
[P27](known-problems.md#p11--enemies-have-no-gravity-so-the-slime-hovers-outside-the-room).

The fix is one line, matching the player:

```gdscript
func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity += get_gravity() * delta
    move_and_slide()
```

and a second line to move the slime inside the room.

### Collision

`Slime.tscn` **sets neither `collision_layer` nor `collision_mask`**, so the slime
runs on the engine defaults: layer 1 (`World`) and mask 1. The `Enemy` layer
(bit 3) is declared and named in `project.godot` but **nothing sets it**.

The consequences:

- The player happens to mask layer 1, so the slime blocks the player.
- The reverse is not true, so **the slime walks straight through the player**.
- Any future code that queries the `Enemy` layer — an attack hitbox, a homing
  projectile, a "find all enemies" query — will find nothing.

Set `collision_layer = 4` and `collision_mask = 125` on the slime root to match
the player's convention.

The slime also carries a `CollisionShape3D` with a `ConcavePolygonShape3D`
generated from the imported FBX mesh, which is why its collision hugs the model
so tightly.

## The enemy state machine

`enemy_state_machine.gd` is a generic `Node` with one job beyond what the player
machine does: **it auto-wires dependencies**, which saves every state from having
to find the enemy body, the animation player, and the ability container itself.

On `_ready()` it:

1. Locates the enemy's `AnimationPlayer`, trying three paths in order:
   `Model/Slime_fbx/AnimationPlayer` → root `AnimationPlayer` →
   `Model/AnimationPlayer`. (The first is preferred because the FBX instance
   carries the imported animations.) In `Slime.tscn` it is the root
   `AnimationPlayer`.
2. Locates the enemy's `AbilityContainer`.
3. Registers `State` children keyed by lowercased name, connects their
   `state_transitioned` signal, and calls
   `set_references(enemy, anim_player, ability_container)` on every state that
   has that method.
4. Enters `initial_state` and logs the registered state names to `DebugUI`.
5. Logs every transition as `"Current Enemy State: …"`.

Step 3 is the pattern worth copying: a state declares the setter, the machine
decides the wiring, and the state stays free of `$"../.."` path assumptions.

Note that `set_references` is duck-typed with `has_method`. If a state forgets to
implement it, the call is skipped with no warning — see
[P28](known-problems.md#p28--set_references-is-duck-typed-and-fails-silently-if-a-state-omits-it).

## States

### EnemyIdle — `idle.gd`

Wander behaviour.

- `randomize_wander()` picks a random horizontal direction, a wander duration of
  2–4 s, and an idle duration of 1–3 s.
- `physics_update` eases `velocity.x/z` toward the wander direction at
  `move_speed` (default 5.0), or toward zero at double speed while idling.
- Animation is chosen from speed: `walk` if present, else `wander`; `idle` when
  stationary. Every call is guarded by `has_animation`, so a missing animation is
  silently skipped rather than erroring.
- It measures the **horizontal** (x/z only) distance to the player and transitions
  to `follow` within `detect_range` (default 10).

It also caches `player` in `enter()` and re-fetches it if null, so a player that
spawns after the enemy does not break detection.

### EnemyFollow — `follow.gd`

- `move_speed` 8.0, `min_attack_range` 2.0, `max_follow_range` 15.0.
- Chases the player's horizontal position while outside `min_attack_range`,
  accelerating with `move_toward`.
- Inside `min_attack_range` it stops and transitions to `attack`.
- Beyond `max_follow_range`, or if the player cannot be found, it transitions
  back to `idle`.
- `exit()` stops the animation player.

### EnemyAttack — `attack.gd`

The most intricate state, and the only one that manages a signal connection
lifecycle.

```gdscript
func enter() -> void:
    enemy.velocity = Vector3.ZERO
    player = get_tree().get_first_node_in_group("player")
    ability = ability_container.get_ability()
    animation_finished = false
```

If there is an ability, a player, and a matching animation, it plays the
animation and connects to `AnimationPlayer.animation_finished`. In
`_on_animation_finished` it disconnects, calls `ability.execute(enemy, player)`,
and sets `attack_timer` to the ability's `cooldown_timer`. Once that drains it
returns to `follow`.

If any of those is missing it falls back to a flat 0.5 s timer.

Connection hygiene is correct and worth copying: the handler disconnects itself,
and `exit()` defensively checks `is_connected` before disconnecting again.

One latent issue: `ability_container` is fetched in `set_references`, but
`enter()` dereferences it without a null check. If a scene has an `Attack` state
and no `AbilityContainer`, `enter()` throws.

## The ability system

A data-driven "attack toolbox" for enemies.

### AbilityContainer

```gdscript
class_name AbilityContainer
extends Node

@export var cooldown_timer: float = 1     # never read
var ability_dictionary: Dictionary = {}
```

`_ready()` indexes `EnemyAbility` children by lowercased name.
`get_ability()` returns a **random** one — the file carries a
`#TODO: Make the abilities weighted`. The container's `cooldown_timer` export is
unused; the per-ability cooldown is what actually governs timing.

### EnemyAbility

```gdscript
class_name EnemyAbility
extends Node

@export var cooldown_timer: float = 3.0
@export var animation_name: String = "attack"

func execute(enemy: Enemy, player: Player):
    pass
```

### MeleeAttack

`class_name MeleeAttack`, `extends EnemyAbility`. Exports `melee_visual_scene`,
`attack_offset_distance` (2.0), and `damage` (10.0).

`execute()` instantiates the visual, flattens the enemy→player direction to the
horizontal plane, places it `attack_offset_distance` in front of the enemy,
`look_at`s the player, and adds it to `get_tree().current_scene`.

Two things do not work:

- **`melee_visual_scene` is unassigned in `Slime.tscn`,** so `execute()` takes the
  early `if not melee_visual_scene` branch and returns after logging. The attack
  currently has no visual and no effect whatsoever.
- **`damage` is never used.** There is no damage application anywhere in the
  project.
- When the export *is* assigned, nothing ever calls `queue_free()` on the
  instance, so every swing leaks a node into the current scene. Add a lifetime
  timer or free it when its hit window closes.

## The Slime scene

`Scenes/Characters/Enemies/Slime.tscn`:

```
Slime (CharacterBody3D, Enemy script, groups=["enemy"])
├── Model (Node3D)
│   └── Slime_fbx (imported skeleton model + AnimationPlayer animations)
├── CollisionShape3D (ConcavePolygonShape3D generated from the FBX)
├── AnimationPlayer (sibling of Model, found by the state machine's 2nd probe)
├── StateMachine (Node, enemy_state_machine.gd, initial_state = Idle)
│   ├── Idle
│   ├── Follow
│   └── Attack
└── AbilityContainer
    └── MeleeAttack (melee_visual_scene empty)
```

The root node **is** in the `enemy` group, which is what makes
`BaseRoom`'s count non-zero — this was the fix for the old
["no node is in the enemy group"](known-problems.md#resolved-problems) problem.

`AnimationPlayer` exists both inside the imported FBX and as a root-level sibling.
The state machine prefers the FBX one; whichever it finds first wins.

## Placing an enemy in a room

Adding an enemy to a room is not enough on its own. Two things must also be true:

1. The enemy's root node must be in the **`enemy` group** — already true for
   `Slime.tscn`, but the group lives on the root, not the script.
2. **Something must connect `Enemy.killed` to `BaseRoom.on_enemy_killed()`.**
   Nothing does today. The natural place is `BaseRoom._ready()`:

   ```gdscript
   for enemy in get_tree().get_nodes_in_group("enemy"):
       if not enemy.killed.is_connected(on_enemy_killed):
           enemy.killed.connect(on_enemy_killed)
   ```

   Do this in the *same* method that sets `enemies_remaining`, and scope the
   query to `self` with `find_children("*", "Enemy", true, false)` so it does not
   pick up the room being freed. Both halves matter — see
   [P1](known-problems.md#p1--01_combat_room-is-a-dead-end) and
   [P2](known-problems.md#p2--room-enemy-counting-counts-the-room-being-freed).

Until that connection exists, **any room you put a Slime in becomes a dead end.**
