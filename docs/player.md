# Player

The player scene is `Scenes/Characters/Player/skellington.tscn`. It is a
`Character` (a `CharacterBody3D`, see `Scripts/Characters/character.gd`) in the `player` group with its stats in `average_skeleton.tres`,
a fixed isometric camera, a state machine, a weapon component, an inventory
manager, equipment visuals, health, interaction, and the entire game UI.

---

## Scene layout

| Node | Role |
| --- | --- |
| `Player` (`Character`) | Movement, stats, cash accessors, save bridge, input |
| `average_skeleton.tres` (`PlayerStats`) | Base stats and saved cash, on the `StatsComponent`; listed below |
| `PhantomCamera3D` | Follow camera rig, orthographic, offset `(16, 28, 16)` |
| `Camera3D` | Actual camera, `top_level`, orthographic size `20`, `v_offset` 0.5 |
| `PhantomCameraHost` | Applies the Phantom Camera rig |
| `PlayerModel` | Animated model; the visible character |
| `EquipmentVisuals` | Under the model's skeleton: draws worn and held gear from each item's visual profile |
| `CollisionShape3D` | Capsule, height 2.25 |
| `PlayerStateMachine` | Idle, Move, Dash, Hurt, Death |
| `GameUI` | HUD, inventory, pause, dialogue, tooltip |
| `PlayerInteractComponent` | 1.5 m sphere detecting interactables |
| `InventoryManager` | Equipment and 16-slot storage |
| `WeaponComponent` | Spawns the attack |
| `HealthComponent` | Current health: damage, healing, stagger, death |
| `RingComponent` | The five ring slots and their levels |
| `DamageNumberComponent` | Shows damage taken as red floating text, from the health component's `hit` signal |
| `PlayerAnimation` | Drives the model's walk animations from the movement, see below |
| `CooldownRing` | Attack and dash cooldowns as arcs on the floor, see [Cooldown ring](#cooldown-ring) |

The player body is on layer 2 (Player) and masks 125: World, Enemy, NPC,
Interactable, Loot, and Hazard. It does not mask the Components layer.

---

## Default stats

The player's `StatsComponent` uses `Resources/Characters/Player/average_skeleton.tres`.
That resource writes only max health, move speed, windup time and recovery time;
the rest come from the defaults in `character_stats.gd`:

| Stat | Base | Read by gameplay? |
| --- | --- | --- |
| Max health | 6 | Yes — HUD, initial health, death |
| Invincibility after a hit | 0.5 s (`HealthComponent.invincibility_time` on the player's scene) | No — every other hit in that time is ignored (enemy attacks, barrages, conditions such as Bleed); `kill()` goes through. 0 on enemies. The `iframes` stat is still unused |
| Move speed | 10 | Yes — movement and dash |
| Attack | 1 | Only its bonus — weapons own their base damage |
| Strength | 0 | Yes — scaled by each weapon's `strength_scaling` |
| Damage percent | 0 | Yes — multiplies the weapon's whole damage |
| Attack speed | 0 | Yes — shortens the weapon cooldown |
| Attack velocity | 0 | Yes — flat m/s added to attack travel |
| Attack size | 1 | Yes — multiplies the weapon's hitbox |
| Defence | 1 | No |
| Crit chance | 10 | Yes — every weapon can crit |
| Crit multiplier | 1.5 | Only the Broken Sword's fixed-damage crit; normal crits are ×2 |
| I-frames | 10 | No |
| Life steal | 0 | No |
| Cash gain | 0 | Yes — extra coins per kill (the Crown's on-hit coins are separate) |
| Body size | 1 | No on the player |
| Stance | 0 | Yes — damage accumulated before a stagger |
| Windup time | 0 | Player value; enemy AI reads its own |
| Recovery time | 0 | Player value; enemy AI reads its own |

The defaults in `character_stats.gd` are a rough default enemy, not the player's
numbers. Balance the player in `average_skeleton.tres`; because it only overrides
four values, changing a `CharacterStats` default also changes the player's
unlisted stats. The live stat sheet shows max health, move speed, the attack
bonus, strength, attack speed, attack velocity, attack size, crit chance and cash
gain. It omits damage percent, defence, crit multiplier, i-frames, life steal,
body size, stance, windup and recovery (see
[NP-034](known-problems.md#np-034-some-stats-are-missing-or-misformatted-in-the-ui)).

Equipment changes these through the stat strategies in the player's
`StatsComponent` (`player.stats`): `stats.base` holds the numbers above,
`stats.total` the numbers after the strategies, which is what gameplay reads.
`PlayerStats` is the saved `base` sheet and adds cash, item IDs and rolls, ring
levels, unlocked weapon IDs and recovery pickups, which are not `CharacterStats`
stats. See [Save and stats](save-and-stats.md).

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
`PlayerModel` child is rotated to face the cursor (see `face_aim()` below).

Movement details:

- Horizontal velocity is set directly to `direction * total.move_speed`.
  There is no acceleration.
- When there is no input, velocity is moved toward zero by the full move speed
  once per physics frame. In practice the player stops almost immediately.
- Gravity is applied when not on the floor. There is no jump.
- `move_and_slide()` is called in `Player._physics_process`.
- `move()` does not turn the model. `Player.face_aim()` does: it turns the
  `PlayerModel` toward `get_aim_direction()` (the cursor) with `look_at`, instantly.
  The model's front is `+Z`, so the code targets `PlayerModel.global_position - aim`.
  `PlayerIdle` and `PlayerMove` call it every physics frame, so the player always
  looks where it aims, whichever way it walks. Hurt, death and dash do not call
  it: the dash faces its own direction (`face_direction()`), and facing the cursor
  resumes when it ends.
- Walk and swing animations are driven by `PlayerAnimation`, see
  [Animation](#animation). There is no hurt or death animation playback yet.

### Animation

The model scene (`Scenes/Characters/Player/player_model.tscn`, an instance of
`Assets/Skeleton/Skelly.glb` with added gear and animation nodes) has one
`AnimationTree`, `AnimationBlendTree`, under its `AnimationPlayer`:

```text
output <- DashBlend (Blend2) <- hand closed (Blend2) <- Attack (OneShot, right arm) <- LocoMotion (BlendSpace2D)
                                                                                    <- AttackAnim (Attack clip)
                                                   <- hand (run clip, 0.01 s timeline)
                             <- Dash (dash clip, one held pose)
```

`hand closed` holds both hands' finger bones (filter) in the `hand` pose, so both hands are
fists round what they hold (the left one since 2026-12-10).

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
- The `Attack` OneShot's bone filter is the right shoulder, upper arm, forearm,
  hand and fingers. Those bones play the `Attack` clip (0.1 s); the legs, left arm
  and head keep the walk from `LocoMotion`.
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
  amplitude to its `amplitude` export (10 by default) on `shake_on()` and 0 on
  `shake_off()`.
- The camera and rig are `top_level`, so they do not inherit player rotation.
- `tween_on_load` is off: the rig used to tween for 1 s from the scene's default
  camera when the game started (a zoom). `PlayerIntro` also calls
  `teleport_position()` once the player is on the spawn point, so damping does
  not slide the camera over either.

The camera yaw is fixed. Aiming uses the same camera basis and an assumed tilted
orthographic view; see [Combat](combat.md).

---

## State machine

`PlayerStateMachine` is the shared `StateMachine`
(`Scripts/Utility/state_machine.gd`, see [Enemies](enemies.md#state-machine)).
The initial state is `PlayerIntro`, `hurt_state` is `PlayerHurt` and
`death_state` is `PlayerDeath`. States are looked up by lower-case node name.
The machine switches to Hurt on `HealthComponent.staggered` (unless already hurt
or dead) and to Death on `died`, from any state.

### Intro

`player_intro.gd` (`PlayerIntro`): Skelly falls into the hub every time it
loads, the player's first state. No moving, attacking, dashing or interacting
(`Player.intro_playing`) until it ends; then Idle.

- **Speed:** `first_speed` 1.0 and `first_lead` 2.1 s from the main menu;
  `respawn_speed` 2.0 and `respawn_lead` 0.7 s when back from a run.
  `RunManager.end_run()` sets `hub_entry_after_run` (not saved) before reloading,
  and the intro clears it.
- **Timing:** the impact comes `lead` seconds after the hub appears. The fall
  sound (`falling.wav`, 2.1 s) is started so that it ends at the impact (its start
  is cut when the lead is shorter). The model is hidden until the fall animation
  has to start for its landing to meet the impact: `landing_time` (below 0: the
  end of the fall animation, 16 frames at 30 fps) divided by the speed. A lead
  shorter than that starts the animation partway in.
- **Facing:** `turn_around` turns the model 180° before the fall.
- **Fade:** from black over `fade_time` 1 s on the first start only
  (`fade_on_respawn` off), a CanvasLayer (layer 50, under the loading screen's
  100) freed when done.
- **Waiting:** nothing starts while the main menu's loading screen is up (its
  `Backdrop` is visible). Then the fade starts, and the intro's clock (fall sound,
  animation) `fade_lead` 0.5 s into it.
- **Volume:** the fall sound swells from `fall_swell_db` (−18 dB) below the
  audio manager's Intro Fall volume (−6 dB) up to it at the impact, evenly in dB;
  on respawn it starts partway up. The thud is the Intro Thud entry (0 dB). Both
  files and volumes are set in the audio manager (see [Audio](audio.md)).
- **Camera:** with the fade, the camera starts `camera_drop` 4 m higher (its
  `follow_offset`) and comes down over `camera_drop_time` 2.5 s, easing to a stop
  (cubic ease-out); the offset is put back when the intro ends.
- **Music:** the hub song starts at the landing (`hub_audio.gd` leaves it to the
  intro while one plays) and swells from silence to its own volume over
  `music_fade_in` 3 s, even in loudness. The Music bus keeps the player's setting.
- **Impact:** the thud, `landing_dust.tscn` at the feet (24 grey-brown
  crackle sprites thrown out low and slowed hard), a `shake_time` 0.3 s camera
  shake, then `impact_animation` if set.
- **Animations:** played straight on the model's `AnimationPlayer` with the
  `AnimationTree` off, switched back on at the end; the tree has no intro nodes.
  `fall_animation` is `Fall` and `impact_animation` is `Getup`: slices of
  `FallIntro` made in the `Skelly.glb` import settings (frames 0-16 and 17-258,
  0.53 s and 8.03 s); the whole `FallIntro` is no longer imported. One animation
  alone also works: `impact_animation` empty and `landing_time` at its landing.

### Idle

- Zeroes velocity on entry.
- Faces the cursor every physics frame (`face_aim()`).
- Left mouse button (`attack`) calls `Player.attack()`.
- Any movement input transitions to `Move`.

### Move

- Faces the cursor and calls `player.move()` every physics frame.
- Left mouse button attacks.
- If velocity becomes exactly `Vector3.ZERO`, transitions to `Idle`.
- A footstep sound every `step_distance` (3 m) walked on the floor, the first
  half a stride in (see [Audio](audio.md#player-sounds)).
- `Space` transitions to `Dash` when the dash cooldown is ready.

### Dash

- Can only be entered from `Move`, so standing still and pressing `Space` does
  nothing.
- Plays the dash swoosh once on entry.
- Locks direction and speed on entry:
  - direction is the current input direction;
  - if no input, the model's front (`+Z`) is used. Since the dash is only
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
- With a `SpinDashStrategy` (Childhood Joy) the dash looks like it did before
  2026-11-30 instead: no streak or pose, the model spins round at `spin_speed`
  (20 rad/s) and faces the dash direction again in `exit()`.
- A `DashCooldownStrategy` changes the cooldown after move speed; every dash
  fires the on-dash trigger (`TriggerEffectStrategy`).
- At the end it calls `move()` and transitions to `Idle` or `Move`.
- A `DashLengthStrategy` on the player can change the distance; a
  `DashDamageStrategy` makes the dash damage each enemy it overlaps once, using
  the player's weapon damage as its base. Without one the dash deals no damage.
- Collision layer 2 and mask 3 are off during the dash, so attacks do not reach
  the player and enemies do not block it.
- `Engine.time_scale` hit stop still affects the dash because it uses physics
  delta; a zero-delta step does not move the player.

### Hurt

- On entry, zeroes velocity and prints current health.
- **There is no effective stun.** The `stun` field is an uninitialized float and
  starts at `0.0`; the intended `stun = 0.12` is commented out. The first physics
  frame makes it negative and the next transitions to `Idle`. Later hurts can exit
  even faster because it is never reset.
- Staggers while in Hurt are ignored; a killing hit goes to `Death` from the
  machine.
- No i-frames on exit.

### Death

On entering, all music (the run's tracks and the hub song) fades out over
`music_fade_time` (0.4 s), then the audio manager's Player Death sound
(`evilDeath.wav`) plays (see [Audio](audio.md#player-sounds)).

- On entry, the player's death effect bursts (`Character.spawn_death_effect()`,
  no coins), the body meshes (`EquipmentVisuals.own_meshes()`) are hidden and the
  broken skeleton (`Assets/Skeleton/skeleton_broken/skeleton_broken.tscn`, 70
  RigidBody3D pieces, collision layer 0) is put in their place and thrown apart
  like a pot: each piece out from the body's middle (`burst_strength` 3.0), up
  (`burst_lift` 3.5 × 0.6-1) and spinning (`burst_spin` 12 rad/s at most per axis).
  It takes the body mesh's place and size: physics bodies can't be scaled, so the
  scale goes on each piece's mesh and shape. The pieces start `start_lift` (0.1 m)
  higher and use continuous collision so none sink into the floor, and get the
  character outline. A dense puff hides the swap: `swap_bursts` (3) copies of
  `swap_effect` (the death burst) in `swap_radius` (0.4 m). Worn and held items
  dissolve (`Dissolve`, `item_dissolve_time` 0.6 s, `item_dissolve_color`). No
  death sound yet.
- When on the floor, zeroes velocity.
- After `screen_delay` (1.2 s) the death screen (`Scenes/UI/death_screen.tscn`,
  `DeathScreen`) fades in: "You died", the floor reached and a "Back to the hub"
  button. Pressing it collects every coin in the level, clears the run's items
  (`InventoryManager.clear_run_items()`), then calls `RunManager.end_run()`.
  The pieces stay on the floor until the scene reloads.
- `end_run()` saves, sets `is_run_active = false`, resets depth and floor to 1,
  and reloads the current scene. The game scene is recreated, the hub returns, the
  player loads the last save, and the run is gone.

`R` (`reset`) calls `Player.kill()`, which deals the player's current health as
damage through the normal damage and death path. It only works while the debug
menu is open.

---

## Attack

Attacking is allowed only in `Idle` and `Move`. There is no attack while
dashing, hurt, dead, paused, or in the inventory. The states check
`Input.is_action_pressed("attack")`, so holding the button attacks again as soon
as the weapon's cooldown ends; `Weapon.can_attack` suppresses the click(s) that
come too early.

`Player.attack()`:

1. Returns at once while the weapon is cooling down.
2. Prints "Attack" to the debug log.
3. Calls `Weapon.attack(Player.get_aim_direction())`.
4. Calls `PlayerAnimation.play_attack()` so the upper-body swing matches a real
   attack.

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
`Resources/Weapons/unarmed/player_unarmed.tres`: damage 1, 2 × 2 m, 1.5 m
forward, 2.0 travel speed (`attack_velocity`), 0.75 s recovery (the cooldown),
white tint. See [Combat](combat.md#weapons) for every field.

`player_unarmed` is the player's innate weapon. Holding any weapon item (Sword,
Mace, Dagger, Halberd, Ghetto Bludgeon or Broken Sword) in the main hand replaces
it with that item's `WeaponData`; an empty main hand is unarmed. The Bottle and Can
go in the off-hand and never change the attack. Items' `attack` bonuses still add
to the weapon's damage, and strength, damage percent, attack speed, attack
velocity, attack size and crit chance all apply on top of the weapon's own values.

The weapon spawns `Attack.tscn` into the current level with damage from
`Weapon.get_damage()` (`data.damage + attack bonus + strength × strength_scaling`,
then `damage_percent`), positions it `attack_distance` forward at
`Weapon.attack_height` (1 m by default), points it along the aim direction, and
gives it inherited horizontal velocity plus the weapon's travel speed
(`attack_velocity`, raised by the stat of the same name). See [Combat](combat.md)
for the hit pipeline.

---

### Cooldown ring

`CooldownRing` (`Scenes/Characters/Player/cooldown_ring.tscn`) shows the cooldowns in the world
instead of on the HUD: two thin arcs just above the player's feet, 2 m across. The outer, bone
white arc is the attack (`WeaponComponent.cooldown_left`), the inner, blue one the dash
(`Player.dash_cooldown`). An arc only shows while its cooldown runs, fills clockwise, pulses
when ready and fades; cooldowns under 0.3 s (the dagger's) never show, so fast weapons don't
flicker. It only reads the timers. It is a configured [TimerRing](effects.md#timer-ring): the
two arcs, their colours and radii are `TimerRingArc` resources in that scene.

## Interaction

`E` is handled in `Player._unhandled_input()`:

1. Calls `%PlayerInteractComponent.interact()`.
2. Does nothing else. (`R` is the debug-only kill key.)

`PlayerInteractComponent` is an `Area3D` with a 1.5 m sphere on mask 16
(Interactable). It keeps every `InteractComponent` area in range and, every frame,
picks the best visible target: highest `priority` first, then the closest. A target
with an empty prompt is skipped, and no target is chosen while a UI modal is open.
On interaction it:

- clears the current target and hides the prompt;
- calls `interact()` on it;
- re-picks the target on the next frame.

Limitations:

- The range is 1.5 m from the player's origin plus the target's own area radius;
  large models may look farther away than they are.
- Overlapping interactables are resolved by `Area3D.priority` (pickups 20, chests
  10, NPCs 0), then distance.
- The prompt is cleared while an inventory, chest, shop or other `GameUI` modal
  is open. Pausing freezes the component where it is.
- `E` is also the debug kill key for enemies while the console is visible, and `N`
  skips the current room.

---

## Inventory and save hooks

`Player._ready()`:

1. Connects `InventoryManager.stats_changed` to
   `_on_inventory_changed()`.
2. Calls `SaveManager.load_game(1)`.
3. Calls `_on_inventory_changed()` to sync worn-item strategies.
4. Calls `health.fill()` to start at full health.

`load_from_save_data(source)` replaces `stats.base` with a duplicate of the saved
`PlayerStats`, restores the equipped items and their rolls, the ring levels and
slots, applies the rings, rebuilds `stats.total`, unlocks a currently held weapon
for older saves, and drops any recovery pickups the save recorded. If the save is
missing or rejected, the numbers from `average_skeleton.tres` remain.

`populate_save_data(target)` copies every stat of `stats.base` (`copy_from`), then
exports cash, the equipped item IDs (`single_equipment_ids`), their rolls, the
five ring levels and equipped rings, and the unlocked weapon IDs. Storage is not
saved while the backpack is disabled. The saved cash is copied with the base
sheet:

```gdscript
target.cash = get_cash()
```

`PlayerStats.cash` remains the only cash storage; the player exposes
`get_cash()`, `add_cash()`, and `spend_cash()` for reads and updates.

The save does **not** copy:

- current health;
- run depth or current room;
- kills or play time (those belong to `GameData`);
- stored items (the backpack is disabled; restore only fills equipped slots);
- cooldowns.

`drop_item(item)` removes the item from its equipment slot or hat stack, or from
storage, and spawns an `ItemPickup` in front of the player through
`drop_item_instance()`. The pickup is set up from the same `InventoryItem`, so a
dropped stack or rolled item keeps its quantity and rolls. Old items returned by
an acquire/replace are dropped the same way.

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
- Item strategies for health, speed, damage, attack timing/size, crit and cash update immediately.
- Worn gear is drawn through each item's visual profile; hats stack on the head.
- Aim works with both the mouse and the right stick, and the controller has a HUD crosshair.
- Save-load restores the base stat sheet, cash, equipped items and rolls, rings, unlocked weapons, and item IDs on scene entry.

## What is missing or misleading

| Problem | Effect |
| --- | --- |
| Player animation is state/clip dependent | The `PlayerAnimation` controller exists; animation coverage and tuning remain limited |
| Hurt stun line commented out | Hurt state lasts about one physics frame |
| No i-frames after a hit | Hurt lasts one frame, so hits can chain |
| Defence and life steal are unused | Items that grant them have no combat effect |
| Max-health changes clamp but do not heal | Equipping a health item raises the maximum without restoring health |
| Damage percent is not shown on the live stat sheet | Items that multiply all damage cannot be compared in the sheet |
| No generated `SHOP` room, selling, or item upgrades | Hub purchases from configured stock work and spend saved cash |
| No run save | Death reloads the last save and loses the run |
| No mouse aim indicator | Mouse aiming relies on the cursor and camera math; the controller has a crosshair |

The complete list is in [Known problems](known-problems.md).

*China #1*
