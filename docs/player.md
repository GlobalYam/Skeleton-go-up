# Player

The player scene is `Scenes/Characters/Player/skellington.tscn`. It is a
`Character` (a `CharacterBody3D`, see `Scripts/Characters/character.gd`) in the `player` group with its stats in `average_skeleton.tres`,
a fixed isometric camera, a state machine, a weapon component, an inventory
manager, health, interaction, and the entire game UI.

---

## Scene layout

| Node | Role |
| --- | --- |
| `Player` (`Character`) | Movement, stats, cash accessors, save bridge, input |
| `average_skeleton.tres` (`PlayerStats`) | Base stats and saved cash, on the `StatsComponent`; listed below |
| `PhantomCamera3D` | Follow camera rig, orthographic, offset `(16, 28, 16)` |
| `Camera3D` | Actual camera, `top_level`, orthographic size `20` |
| `PhantomCameraHost` | Applies the Phantom Camera rig |
| `skeleton` | Animated model; the visible character |
| `CollisionShape3D` | Capsule, height 2.25 |
| `PlayerStateMachine` | Idle, Move, Dash, Hurt, Death |
| `GameUI` | HUD, inventory, pause, dialogue, tooltip |
| `PlayerInteractComponent` | 1.5 m sphere detecting interactables |
| `InventoryManager` | Equipment and 16-slot storage |
| `WeaponComponent` | Spawns the attack |
| `HealthComponent` | Current health: damage, healing, stagger, death |
| `PlayerAnimation` | Drives the model's walk animations from the movement, see below |

The player body is on layer 2 (Player) and masks 125: World, Enemy, NPC,
Interactable, Loot, and Hazard. It does not mask the Components layer.

---

## Default stats

The player's `StatsComponent` uses `Resources/Characters/Player/average_skeleton.tres`,
which writes out every stat:

| Stat | Base | Read by gameplay? |
| --- | --- | --- |
| Max health | 6 | Yes — HUD and initial health |
| Move speed | 10 | Yes — movement and dash |
| Attack | 1 | Yes — weapon damage |
| Attack speed | 10 | No |
| Attack size | 1 | No |
| Defence | 1 | No |
| Crit chance | 10 | No |
| Crit multiplier | 1.5 | No |
| I-frames | 10 | No |
| Life steal | 0 | No |
| Stance | 0 | Yes — damage accumulated before a stagger |
| Windup time | 0 | Player value; enemy AI reads its own |
| Recovery time | 0 | Player value; enemy AI reads its own |

The defaults in `character_stats.gd` are a rough default enemy, not the player's
numbers. Balance the player in `average_skeleton.tres`. The inventory scene has
sheet rows for the original ten stats only; `stance`, `windup_time`, and
`recovery_time` exist in the data and item strategies but have no sheet row yet.

Equipment changes these through the stat strategies in the player's
`StatsComponent` (`player.stats`): `stats.base` holds the numbers above,
`stats.total` the numbers after the strategies, which is what gameplay reads.
`PlayerStats` is the saved `base` sheet and adds cash plus item IDs, which are
not `CharacterStats` stats. See [Save and stats](save-and-stats.md).

---

## Movement

Input is read in `Player.get_input()`:

```text
WASD → Input.get_vector(...) → a diagonal world-space vector
```

The concrete mapping is:

| Key | World direction |
| --- | --- |
| `W` | `(-1, 0, -1)` normalized |
| `S` | `(1, 0, 1)` normalized |
| `A` | `(-1, 0, 1)` normalized |
| `D` | `(1, 0, -1)` normalized |

This looks diagonal in world X/Z, but the game uses a fixed camera looking from
`(16, 28, 16)` toward the player. With that camera basis, `W` is screen-up and
`D` is screen-right. The mapping is **constructed for this fixed isometric
angle**, not computed from the camera each frame. Rotating the camera rig would
make movement disagree with the screen. The player body itself never yaws; the
`skeleton` child is rotated to face the cursor (see `face_aim()` below).

Movement details:

- Horizontal velocity is set directly to `direction * total.move_speed`.
  There is no acceleration.
- When there is no input, velocity is moved toward zero by the full move speed
  once per physics frame. In practice the player stops almost immediately.
- Gravity is applied when not on the floor. There is no jump.
- `move_and_slide()` is called in `Player._physics_process`.
- `move()` does not turn the model. `Player.face_aim()` does: it turns the
  skeleton toward `get_aim_direction()` (the cursor) with `look_at`, instantly.
  The model's front is `+Z`, so the code targets `skeleton.position - aim`.
  `PlayerIdle` and `PlayerMove` call it every physics frame, so the player always
  looks where it aims, whichever way it walks. Hurt, death and dash do not call
  it: the dash faces its own direction (`face_direction()`), and facing the cursor
  resumes when it ends.
- Walk and swing animations are driven by `PlayerAnimation`, see
  [Animation](#animation). There is no hurt or death animation playback yet.

### Animation

The model scene (`Assets/Skeleton/skeleton.tscn`) has one `AnimationTree`,
`AnimationBlendTree`, under its `AnimationPlayer`:

```text
output <- DashBlend (Blend2) <- Attack (OneShot, right arm and spine) <- LocoMotion (BlendSpace2D)
                                                                      <- AttackAnim (Attack clip)
                             <- Dash (dash clip, one held pose)
```

`LocoMotion` has `idle` at (0, 0), `run` at (0, 1), `RunBack` at (0, -1),
`StrafeRight` at (1, 0) and `StrafeLeft` at (-1, 0): x is sideways (+ right), y
is forward (+ ahead). Its sync mode keeps the four 0.73 s walk clips in step
when they blend.

`PlayerAnimation` (`Scripts/Characters/Player/player_animation.gd`), a child of
the player, sets `parameters/LocoMotion/blend_position` every frame:

- The velocity is measured against the model's own axes, because the model faces
  the cursor, not the way it walks. The model's front is `+Z` and **its right
  hand is on `-X`**. The axes are normalized, so the model's scale does not
  matter.
- It is divided by `total.move_speed`, so walking lands on the edge of the blend
  space (the full clip), and limited to length 1, so the faster dash stays
  inside. Diagonals land between two clips, for example forward-right is about
  (0.71, 0.71), half `run` and half `StrafeRight`.
- The blend follows with `move_toward` at `blend_speed` (export, default 16
  units per second, so about 0.06 s from idle to running). The velocity changes at
  once, and without this the animation would jump.
- It only reads the velocity: facing is `Player.face_aim()`, movement is the
  states. It finds the tree under `%PlayerModel` itself, and looks the model up
  by unique name because the player's own `@onready` variables are not set yet
  when this child is ready.

The swing plays on the upper body only, over whatever the legs are doing:

- `Player.attack()` returns at once while `player_weapon.can_attack` is false,
  so a click during the cooldown neither attacks nor restarts the swing. When the
  weapon does attack, it calls `PlayerAnimation.play_attack()`, which sets
  `parameters/Attack/request` to `ONE_SHOT_REQUEST_FIRE`.
- The `Attack` OneShot's bone filter is the right arm, hand and fingers, the right
  shoulder and `spine_001` to `spine_003`. Those bones play the `Attack` clip
  (0.1 s); the legs, left arm and head keep the walk from `LocoMotion`.
- The OneShot has no fade in or out; it ends when the clip ends.
- The model faces the cursor, and the attack goes toward the cursor, so the swing
  always points where the attack lands.

### Collision asymmetry

Enemy bodies use layer 3 and mask World + Enemy. The player body's mask includes
Enemy, so the player is blocked by enemies while enemy body collision does not
include Player. Melee attacks and gargoyle fireballs use independent area masks.

---

## Camera

The camera is a Phantom Camera rig:

- Orthographic projection, size 20.
- Follow target is the player, with offset `(16, 28, 16)`.
- Follow damping is enabled, so the camera trails slightly during movement.
- Positional noise is used for hit-stop shake. `camera_3d.gd` sets the noise
  amplitude to 50 on `shake_on()` and 0 on `shake_off()`.
- The camera and rig are `top_level`, so they do not inherit player rotation.

The camera yaw is fixed. Aiming uses the same camera basis and an assumed tilted
orthographic view; see [Combat](combat.md).

---

## State machine

`PlayerStateMachine` is the shared `StateMachine`
(`Scripts/Utility/state_machine.gd`, see [Enemies](enemies.md#state-machine)).
The initial state is `PlayerIdle`, `hurt_state` is `PlayerHurt` and
`death_state` is `PlayerDeath`. States are looked up by lower-case node name.
The machine switches to Hurt on `HealthComponent.staggered` (unless already hurt
or dead) and to Death on `died`, from any state.

### Idle

- Zeroes velocity on entry.
- Faces the cursor every physics frame (`face_aim()`).
- Left mouse button (`attack`) calls `Player.attack()`.
- Any movement input transitions to `Move`.

### Move

- Faces the cursor and calls `player.move()` every physics frame.
- Left mouse button attacks.
- If velocity becomes exactly `Vector3.ZERO`, transitions to `Idle`.
- `Space` transitions to `Dash`.

### Dash

- Can only be entered from `Move`, so standing still and pressing `Space` does
  nothing.
- Locks direction and speed on entry:
  - direction is the current input direction;
  - if no input, the skeleton's front (`+Z`) is used. Since the dash is only
    entered from `Move`, a direction is almost always held; the fallback only
    applies if the key is released in the same frame;
  - speed is `total.move_speed * dash_multiplier` (export, 3, so 30 by default).
- Covers `dash_distance` (export, 6 m) at any move speed. Each physics frame adds
  `delta * dash_speed` to `dash_traveled`, and the last step is shortened to end
  exactly on the distance. The distance is counted, not measured, so dashing into
  a wall still ends. A faster player spends less time in the dash (0.2 s at 10 m/s).
- The cooldown counts from the start of the dash and is `dash_cooldown` (export,
  0.5 s) `* base.move_speed / total.move_speed`: faster means sooner.
- The model faces the dash direction. `PlayerAnimation.set_dashing()` shows the
  streak (`dash_mesh_object` in `player_model.tscn`) and eases in the dash pose
  over `dash_blend_time`. `exit()` turns both off, also when the dash is cut short.
- At the end it calls `move()` and transitions to `Idle` or `Move`.
- Collision layer 2 and mask 3 are off during the dash, so attacks do not reach
  the player and enemies do not block it.
- `Engine.time_scale` hit stop still affects the dash because it uses physics
  delta.

### Hurt

- On entry, zeroes velocity and prints current health.
- **There is no effective stun.** The `stun` field is a typed float and starts
  at `0.0`; the intended `stun = 0.12` is commented out. On the next physics
  frame `stun` becomes negative and the state transitions to `Idle`.
- Staggers while in Hurt are ignored; a killing hit goes to `Death` from the
  machine.
- No i-frames on exit.

### Death

- On entry, prints, rotates the whole player transform 1.5 radians around the
  X axis (falls over), and starts a 1.5-second respawn timer.
- When on the floor, zeroes velocity.
- When the timer expires, calls `RunManager.end_run()`.
- `end_run()` sets `is_run_active = false`, resets depth to 1, and reloads the
  current scene. The game scene is recreated, the hub returns, the player loads
  the last save, and the run is gone.

`R` (`reset`) calls `Player.kill()`, which deals the player's current health as
damage. This uses the normal damage and death path.

---

## Attack

Attacking is allowed only in `Idle` and `Move`. There is no attack while
dashing, hurt, dead, paused, or in the inventory.

`Player.attack()`:

1. Prints "Attack" to the debug log.
2. Calls `Weapon.attack(Player.get_aim_direction())`.

### Aim direction

`get_aim_direction()` picks the current input device:

- With keyboard/mouse it converts the mouse position into a horizontal world
  direction. It measures the mouse's screen offset from the player's body at
  `global_position + Vector3.UP * 1.0`, uses the camera's right axis and the
  horizontal part of its forward axis, and divides the vertical offset by
  `camera.global_basis.z.y` to correct for the camera's tilt. If the offset is
  zero, it falls back to the skeleton's front (`+Z`).
- With a controller it reads `aim_left/right/up/down` from the right stick and
  maps the stick vector through the same fixed isometric axes as movement. A
  deadzone ignores resting-stick noise. While the stick is neutral the player
  faces the movement direction, or keeps its current facing when standing still.
  The direction is always measured from the player. `get_aim_strength()` reports
  how far the stick is pushed, which the HUD uses to place and show the crosshair;
  the crosshair is hidden while the stick is inside the aiming deadzone.
- The dash also stores its direction as the controller's last aim, so the model
  keeps facing the way it moved until the stick is used again.

Because the camera is fixed and the player does not rotate, both paths work as
expected in the current view. A perspective or top-down camera would break the
mouse compensation. The controller reticle is drawn by the HUD from the player's
aim direction and capped at `HUD.controller_crosshair_distance` metres.

### Weapon

The player's `WeaponComponent` is instantiated from
`Scenes/Components/weapon_component.tscn` and reads
`Resources/Weapons/player_unarmed.tres`: damage 1, 3 × 3 m, 1.5 m forward, 2.0
travel speed (`attack_velocity`), 0.75 s recovery (the cooldown), white tint. See
[Combat](combat.md#weapons) for every field.

`player_unarmed` is the player's innate weapon. Holding the Sword or the Mace in
the main hand replaces it with that item's `WeaponData`; an empty main hand is
unarmed. The Bottle and Can go in the off-hand and do not change the attack. Items' `attack` bonuses still add to the
weapon's damage and `attack_speed` shortens the cooldown.

The weapon spawns `Attack.tscn` into the current level with damage
`data.damage + stats.get_bonus(attack)`, positions it `attack_distance` forward,
points it along the aim direction, and gives it inherited horizontal velocity plus
the weapon's travel speed (`attack_velocity`, raised by the stat of the same name). See [Combat](combat.md) for the hit pipeline.

---

## Interaction

`E` is handled in `Player._unhandled_input()`:

1. Calls `%PlayerInteractComponent.interact()`.
2. If `DebugUI.visible`, also adds `+1` to `max_health` and prints the new
   total.

`PlayerInteractComponent` is an `Area3D` with a 1.5 m sphere on mask 16
(Interactable). It stores the **last** `InteractComponent` area that entered and
shows the interaction icon. On interaction it:

- hides the icon;
- calls `interact()` on the stored area;
- clears the stored area.

If nothing is stored, it calls `GameUI.hide_all()`.

Limitations:

- Only one interactable is remembered. Overlapping pickups are resolved by the
  last area-entered event, and leaving it clears the icon even if another is
  still in range.
- After interacting, the icon stays hidden until the player leaves and re-enters
  the area.
- The interaction range is 1.5 m from the player's origin plus the target's own
  area radius; large models may look farther away than they are.
- `E` is also the debug cheat key when the console is visible.

---

## Inventory and save hooks

`Player._ready()`:

1. Connects `InventoryManager.stats_changed` to
   `_on_inventory_changed()`.
2. Calls `SaveManager.load_game(1)`.
3. Calls `_on_inventory_changed()` to sync worn-item strategies.
4. Calls `health.fill()` to start at full health.

`load_from_save_data(source)` replaces `stats.base` with a duplicate of the saved
`PlayerStats`, restores equipped and stored item IDs through `InventoryManager`,
and calls `_on_inventory_changed()` to rebuild `stats.total`. If the save is
missing or rejected, the numbers from `average_skeleton.tres` remain.

`populate_save_data(target)` copies every stat of `stats.base` (`copy_from`),
exports equipped and stored item IDs, and copies cash from the saved base sheet.
The saved cash is copied with the base sheet:

```gdscript
target.cash = get_cash()
```

`PlayerStats.cash` remains the only cash storage; the player exposes
`get_cash()`, `add_cash()`, and `spend_cash()` for reads and updates.

The save does **not** copy:

- current health;
- run depth or current room;
- kills or play time (those belong to `GameData`);
- stack quantities, affixes, or cooldowns.

`drop_item(item)` unequips the item if it is worn, removes it from storage, and
spawns an `ItemPickup` in front of the player. If the storage is full, an
equipped item cannot be unequipped, so the drop is aborted. A dropped stack is
recreated from its `ItemData`, so quantity and affixes are lost. The shared
acquire/replace/drop path in the guide adds `drop_item_instance()` for returned
old items.

Cash has one owner: `PlayerStats.cash`, reached as `(stats.base as
PlayerStats).cash`. `cash_changed` is a notification, not another store. Enemy
deaths award cash, the HUD reads the player's getter, and the hub's shop spends
cash on configured stock. There is no generated shop room.

For the exact save format and load timing, see
[Save and stats](save-and-stats.md).

---

## What the player system does well

- Movement is responsive and diagonal input is normalized.
- The fixed isometric camera follows with damping and can shake on hit stop.
- The state machine cleanly prevents attacking during hurt/death.
- Damage and death use the same `HealthComponent` path as enemies.
- Item strategies for max health, move speed, attack, and stance update immediately.
- Save-load restores the base stat sheet, cash, and item IDs on scene entry.

## What is missing or misleading

| Problem | Effect |
| --- | --- |
| Player animation is state/clip dependent | The `PlayerAnimation` controller exists; animation coverage and tuning remain limited |
| Hurt stun line commented out | Hurt state lasts one physics frame |
| No i-frames after a hit | Hurt lasts one frame, so hits can chain |
| Fixed weapon values | Equipped weapons only change damage |
| Max-health changes clamp but do not heal | Equipping a health item raises the maximum without restoring health |
| No generated `SHOP` room, selling, or item upgrades | Hub purchases from configured stock work and spend saved cash |
| No run save | Death reloads the last save and loses the run |
| Attack has no aim indicator | Aiming relies on the cursor and camera math |

The complete list is in [Known problems](known-problems.md).

*China #1*
