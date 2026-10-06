# Combat

`Scripts/Combat/attack.gd`, `Scripts/Components/health_component.gd`,
`Scripts/Components/weapon_component.gd`, plus three component scenes. This layer
was added in `4107b10` and has never been documented before.

The code is small, readable and — where you can reach it — **correct**. It works.
It is simply not reachable: one line of `project.godot` stops the player from ever
swinging, and nothing on either side of the hit pipeline is wired to
`PlayerStats`.

| File | Class | Role |
| --- | --- | --- |
| `Scripts/Components/health_component.gd` | `HealthComponent` | Hit points, `take_damage()`, static `find_on()` |
| `Scripts/Components/weapon_component.gd` | `Weapon` | Spawns `Attack` instances on a cooldown, aims them |
| `Scripts/Combat/attack.gd` | `Attack` | A moving sensor that damages the first body it enters |
| `Scenes/Components/health_component.tscn` | — | **Orphan** — nothing instances it |
| `Scenes/Components/weapon_component.tscn` | — | Instanced by `skellington.tscn` |
| `Scenes/Dynamics/Attack.tscn` | — | `preload`ed by `weapon_component.gd` |

---

## Why you cannot attack

The `attack` action in `project.godot` is bound with `"device":16`:

```ini
attack={
"deadzone": 0.2,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":16,
  "window_id":0,...,"keycode":0,"physical_keycode":32,"key_label":0,...)]
}
```

Every other action in the file is bound with `"device":-1`, which means "all
devices". Real keyboard events arrive on device `0`.

**Verified** by feeding a synthetic key event through `Input.parse_input_event()`
and asking the InputMap:

```
move_forward keycode=87  device=-1
attack      keycode=32  device=16
interact    keycode=69  device=-1

is_action_just_pressed('attack')       after Space down = false
is_action_pressed('attack')            after Space down = false
is_action_just_pressed('move_forward') after W down    = true
```

So `PlayerIdle.physics_update()` and `PlayerMove.physics_update()` never see the
action, `Player.attack()` is never called, and the whole layer below is
unreachable from gameplay. **The fix is to change `16` to `-1`.** See
[P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device).

Everything below is confirmed working by calling `Player.attack()` directly.

---

## The five that will bite you first

### A second damage path has started, and it does not work

`Scripts/Components/hitbox_component.gd` and `hurtbox_component.gd` (plus their scenes)
were added as an area-to-area alternative to the `Attack` sensor described below. Both
are on physics layer 128, which is new as of the current working tree:

```ini
3d_physics/layer_8="Components"
```

```gdscript
class_name HitboxComponent
extends Area3D

@export var damage: float = 5

func _on_area_entered(area: Area2D) -> void:        # Area2D in a 3D world
    if area is HurtboxComponent:
        var attack = Attack.new()
        attack.damage = damage
        area.take_damage(attack)
```

```gdscript
class_name HurtboxComponent
extends Area2D                                   # should be Area3D

@export var health_component: HealthComponent

func take_damage(attack: Attack):
    if health_component:
        health_component.damage(attack)           # HealthComponent has no damage()
```

**Nothing instances either component except `01sword.tscn`'s hitbox, and no hurtbox
exists anywhere in the project**, so this path has never executed. Three defects, all
confirmed by running Godot:

| | Problem | Error |
| --- | --- | --- |
| [P58](known-problems.md#p58--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node) | `extends Area2D` on an `Area3D` node | `Script inherits from native type 'Area2D', so it can't be assigned to an object of type 'Area3D'` |
| [P59](known-problems.md#p59--hurtbox-calls-a-healthcomponent-method-that-does-not-exist) | `health_component.damage(attack)` | `HealthComponent` only has `take_damage(amount: float)` |
| [P60](known-problems.md#p60--the-area-entered-handler-on-hitboxcomponent-is-typed-area2d) | `_on_area_entered(area: Area2D)` on an `Area3D` | Type mismatch on the signal |

**The design question is the interesting part.** The two paths disagree about who owns
damage — `Attack.damage` is `@export var damage := 1` and the existing path never sets
it, `HitboxComponent.damage` is a `float` defaulting to `5`,
`HurtboxComponent.take_damage` wants an `Attack` object, and
`HealthComponent.take_damage` wants a `float`. Three of those four disagree.

The new shape is arguably better — an area-to-area hitbox rather than a sensor swept
through the world, and the crit roll happens at the point of contact rather than in the
projectile. But pick **one** representation and converge both paths on **one** function,
or "what counts as a hit" has two answers in the codebase.

Note also that `Attack.new()` is called without adding the node to the tree, so
`_ready()` never runs and `hit_bodies` / the `body_entered` connection never exist. That
is fine if `Attack` is a pure damage descriptor, and a sign that it is being used as a
struct rather than a node.

## HealthComponent

`class_name HealthComponent`, `extends Node`.

```gdscript
@export var max_health := 10.0

var current_health: float

func _ready() -> void:
    current_health = max_health

func take_damage(amount: float) -> void:
    current_health -= amount;
    DebugUI.print("Hit for: " + str(amount));
    if current_health <= 0:
        pass

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
    for child in character.get_children():
        if child is HealthComponent:
            return child
    return null
```

**Verified behaviour:**

| Call | Result |
| --- | --- |
| `HealthComponent.new().max_health` | `10.0` |
| `take_damage(4.0)` from full | `current_health == 6.0` |
| `take_damage(5.0)` from `1.0` | `current_health == -4.0` — **no clamp** |
| `find_on(character_with_direct_child)` | the component |
| `find_on(character_with_nested_component)` | `null` |

Four gaps, all in [P53](known-problems.md#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies):

1. **The `if current_health <= 0: pass` branch is empty.** Nothing dies. There is
   no `died` signal, no `queue_free()`, no game-over. A defeated enemy keeps its
   `killed` signal and keeps blocking the room's clear check forever, because
   `BaseRoom` only decrements on `Enemy.killed` and nothing emits it from damage.
2. **`current_health` is not clamped**, so it runs negative. Any UI reading it will
   show `-4 / 10`.
3. **`max_health` is unrelated to `PlayerStats`.** The player has a
   `HealthComponent` whose `max_health` is the hardcoded `10.0`, and a
   `PlayerStats` whose `base_max_health` is also `10.0` — they are two different
   numbers that happen to agree. Equipping a `+40` health chest does nothing to
   the component the `Attack` actually damages. And the debug `E` handler
   increments `base_max_health` without touching `max_health`, so it has no effect
   on survival at all. `HealthComponent` needs to read `player_stats.total_max_health`.
4. **Healing does not exist**, and there is no `is_dead` query.

### `find_on()` only looks at direct children

That is the documented contract ("among a character's direct children") and it
works, but it means the component must be a **direct** child of the character root.
Both current users satisfy it:

- `skellington.tscn` → `Player/HealthComponent`
- `Slime.tscn` → `Slime/HealthComponent`

If you ever nest it — say, under a `Visuals` or `Rig` node for tidiness — every
attack will silently stop finding it. There is no `push_warning` for that case.

### `health_component.tscn` is an orphan

Both users attach `health_component.gd` to a **bare `Node`** created in the scene,
instead of instancing `Scenes/Components/health_component.tscn`. That means
`max_health` is set per-instance in the scene file rather than from one shared
default, and the scene has no referrers at all. Instantiating the scene instead
would be a small improvement with no behavioural change.

---

## Weapon

`class_name Weapon`, `extends Node`. On the player as `WeaponComponent`, wired
to `Player.player_weapon` by node path.

```gdscript
@export var attack_scene : PackedScene = preload("res://Scenes/Dynamics/Attack.tscn")

@export var attack_distance := 1.5
## Forward speed the attack adds on top of the wielder's velocity
@export var attack_speed := 1.0
@export var cooldown := 0.4
## Node whose rotation decides the attack direction, e.g. the character's model. Defaults to the wielder
@export var facing_node : Node3D
## Godot's forward is -Z. Enable if the facing node's front is +Z (like the player's skeleton)
@export var facing_positive_z := false

@onready var source : CharacterBody3D = get_owner()

var can_attack := true

func _ready() -> void:
    if facing_node == null:
        facing_node = source

func attack() -> void:
    if not can_attack:
        return
    can_attack = false
    get_tree().create_timer(cooldown).timeout.connect(func(): can_attack = true)

    var forward := facing_node.global_basis.z if facing_positive_z else -facing_node.global_basis.z
    forward.y = 0
    forward = forward.normalized()

    var spawned_attack : Attack = attack_scene.instantiate()
    spawned_attack.source = source
    get_tree().current_scene.add_child(spawned_attack)
    spawned_attack.global_position = source.global_position + forward * attack_distance
    spawned_attack.look_at(spawned_attack.global_position + forward, Vector3.UP)

    var inherited_velocity := Vector3(source.velocity.x, 0, source.velocity.z)
    spawned_attack.velocity = inherited_velocity + forward * attack_speed
    DebugUI.print("Attack Confirm")
```

**Verified defaults on the player's instance:**
`cooldown = 0.4`, `attack_distance = 1.5`, `attack_speed = 1.0`,
`facing_positive_z = true`, `facing_node = Player/skeleton`.

The spawn sequence is correct and the ordering matters in two places:

- **`get_tree().current_scene.add_child(...)` before setting `global_position`.** A
  node's `global_position` is only meaningful once it has a transform relative to
  a parent in the tree. Setting it on an orphan logs an error.
- **`add_child` to `current_scene`, not to the wielder.** The comment says it
  plainly: the attack must stay where it spawned rather than inheriting the
  player's motion. In-game `current_scene` is the `GameManager`, so attacks are
  siblings of the player under the world root.

### Aiming

`facing_node` defaults to the wielder and the player points it at
`../skeleton`. `facing_positive_z = true` is set **because** `skeleton.blend` is
imported pre-rotated 180° on Y, so the model's front is `+Z` while Godot's
convention is `-Z`. That is the same fact `Player.get_input()` compensates for
with its negated `look_at`.

The attack inherits the wielder's **horizontal** velocity, so a running attack
travels further. The comment notes this uses pre-collision velocity, which means
hugging a wall makes attacks behave oddly. Noted, not fixed.

### Things to know about `Weapon`

- **`source` is `get_owner()`.** That works because `WeaponComponent` is a child
  of the wielder inside an instanced scene, so `get_owner()` returns the scene
  root. Move the component to a different owner — a global `WeaponManager`, say —
  and `source` becomes `null`, which then makes every `Attack` damage its own
  wielder's target list.
- **The cooldown is a `SceneTreeTimer` with a lambda**, not a member variable, so
  it survives `queue_free()` of the wielder harmlessly. It also means there is no
  way to *cancel* a cooldown, and no `attack_cancelled` signal.
- **Nothing here reads `PlayerStats`.** `cooldown`, `attack_distance` and
  `attack_speed` are all fixed numbers on the component. `total_attack_speed`,
  `total_attack_size` and `total_attack` have no consumer. See
  [P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device).
- **`Attack.damage` is never set.** It stays at its scene default of `1` for every
  swing by every weapon. **Verified**: two swings against a `5.0`-health dummy took
  it to `4.0` then `3.0`.

---

## Attack

`class_name Attack`, `extends Area3D`. `preload`ed by `Weapon`, spawned at runtime.

```gdscript
@export var lifetime := 0.25
@export var damage := 1

# Set by the weapon on spawn: the character that made this attack, never damaged by it
var source: CharacterBody3D
# Set by the weapon on spawn: the wielder's velocity + the attack's own forward speed
var velocity := Vector3.ZERO
# Bodies already hit, so one attack can't damage the same target twice
var hit_bodies: Array[Node3D] = []

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
    global_position += velocity * delta

func _on_body_entered(body: Node3D) -> void:
    if body == source or body in hit_bodies:
        return
    hit_bodies.append(body)
    DebugUI.print("Hit " + body.name)
    var health := HealthComponent.find_on(body)
    if health:
        health.take_damage(damage)
```

Scene composition: a 3×3 `PlaneMesh` scaled `(1.5, 1, 1.5)` with an unlit-ish
red material, a `BoxShape3D` of `Vector3(3, 1, 3)` centred at `y = 1`,
`collision_layer = 0` and `collision_mask = 31`.

Design notes worth keeping:

- **`collision_layer = 0`** makes the attack a pure sensor: it cannot be blocked
  and cannot be queried by anything testing an attack layer. Correct.
- **`collision_mask = 31`** covers World, Player, Enemy, NPC and Interactable. It
  currently reaches the enemy only because the Slime sits on the `World` layer
  rather than the `Enemy` layer — see
  [Enemies → Collision](enemies.md#collision).
- **`hit_bodies` deduplicates.** `body_entered` fires once per entry, but an
  attack that passes through a body and out again would otherwise hit it twice if
  the shapes overlapped on re-entry. `body in hit_bodies` is an O(n) linear scan,
  which is fine for the two or three bodies an attack ever sees.
- **`self-exclusion via `source`.** The wielder is never damaged by its own swing,
  even though the mask includes the Player layer.
- **It moves in `_physics_process` by setting `global_position` directly** rather
  than using an `AnimatableBody3D` or a `CharacterBody3D`. It passes through
  geometry; that is intended.
- **The lifetime timer is a `SceneTreeTimer`,** so an attack in flight during a
  scene change still cleans itself up.

### Verified behaviour

Driving the real `game_manager.tscn` world and calling `Player.attack()`
directly:

```
Attack nodes added under GameManager  = 1   (lifetime 0.25s, so it is gone next frame)
dummy health after one attack          = 4.0   (from 5.0)
dummy health after two attacks         = 3.0
can_attack immediately after attack()  = false
second attack during cooldown          -> 0 new Attack nodes
Attack defaults: lifetime=0.25 damage=1 layer=0 mask=31
```

So the pipeline end to end — input hook → weapon → spawn → sensor → health →
subtract — is functional. Every remaining problem is a *wiring* problem.

---

## The wiring that is missing

| # | Gap | Where it should go |
| --- | --- | --- |
| 1 | `Attack.damage` is a hardcoded `1` | `Weapon.attack()` should set `spawned_attack.damage = player_stats.total_attack` |
| 2 | `cooldown` / `attack_distance` are fixed | Derive from `total_attack_speed` / `total_attack_size` |
| 3 | No crit roll | `total_crit_chance` / `total_crit_multi` have no consumer |
| 4 | `HealthComponent.max_health` ignores `PlayerStats` | Set it from `total_max_health` |
| 5 | Nothing dies | `take_damage` needs a `died` signal; `Enemy` should emit `killed` |
| 6 | No defence, no i-frames, no life steal | `total_defence`, `total_iframes`, `total_life_steal` have no consumer |
| 7 | Enemies never attack | `EnemyAttack` spawns nothing — see [P55](known-problems.md#p55--enemyattack-never-deals-damage) |
| 8 | The player cannot be damaged | Nothing spawns an `Attack` at the player |
| 9 | **The new hitbox/hurtbox path does not run** | Fix P58–P60, then pick one damage representation — see [above](#a-second-damage-path-has-started-and-it-does-not-work) |

A minimal working slice, in dependency order:

1. **Fix the input binding** (`16` → `-1` in `project.godot`). One character; the
   whole layer becomes reachable.
2. **Fix the hurtbox dimension** (P58). One line; the node currently cannot instantiate.
3. **Reconcile the two damage signatures** (P59, P60). Decide float vs `Attack`.
4. **Point `HealthComponent.max_health` at `PlayerStats`.** Add
   `max_health = player_stats.total_max_health` in `HealthComponent._ready()`, or
   better, make it a method the player calls after every `stats_changed`.
5. **Add `died` to `HealthComponent` and emit it**, then have `Enemy` connect it to
   its existing `killed` signal. That completes the death path and lets the debug
   `E`-kills be deleted.
6. **Put an enemy in a room** — and bake a `NavigationRegion3D` for it, or it
   cannot move. See
   [P19](known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die) and
   [P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere).
7. **Scale damage from stats.** `spawned_attack.damage = stats.total_attack`.
8. Then crit, defence, i-frames and life steal.

Steps 1–3 are small. Step 6 is the one that is actually work.

---

## Where combat code should live

| Thing | Where |
| --- | --- |
| Damage numbers, hitboxes | `Scripts/Combat/attack.gd` |
| Attack cadence and aiming | `Scripts/Components/weapon_component.gd` |
| Hit points and death | `Scripts/Components/health_component.gd` |
| A reusable sword/axe component | `Scenes/Components/` — instance `weapon_component.tscn` per weapon type |
| Per-weapon stat overrides | `@export` on `Weapon`, or a `Resource` per weapon (there is no weapon resource yet) |

Two structural notes if you extend this:

- **`Weapon` is a `Node`, not a `Resource`.** Every weapon in the game is
  therefore a scene instance rather than a data resource, which makes per-weapon
  tuning scene-editing. `ItemData.model` points at a `PackedScene`, so a
  `WeaponData : Resource` with `id`, `cooldown`, `attack_distance`, `attack_speed`
  and a `scene` reference would slot in cleanly if you want data-driven weapons.
- **`Scripts/Combat/attack.gd` is alone in its folder.** If the combat layer grows
  a projectile or an area-buff, move it next to `weapon_component.gd` or accept
  the folder.