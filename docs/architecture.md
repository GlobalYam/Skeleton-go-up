# Architecture

This page describes what owns what, how the game moves from the menu to a run
and back, and which scenes are actually used. It is a map of the current code,
not a proposed architecture.

---

## High-level flow

```text
Main menu (Scenes/UI/main_menu.tscn)
    │  Play Game
    ▼
LoadingScreen (Scenes/UI/loading_screen.tscn)
    │  loads game_manager.tscn, warms effect catalog + item models
    ▼
Game manager (Scenes/Managers/game_manager.tscn)
    ├─ Hub (Scenes/Levels/hub.tscn) under LevelContainer
    ├─ Player (Scenes/Characters/Player/skellington.tscn)
    └─ LevelContainer
           │  hub door entered
           ▼
      RunManager.start_new_run()
           │  room_change_requested
           ▼
      GameManager clears LevelContainer and item pickups
           │  instantiates room_scene as BaseRoom
           ▼
      BaseRoom counts enemies
           ├─ enemies remain → wait for killed signals
           └─ none → on_room_cleared()
                         ├─ spawn room loot
                         └─ spawn doors for RunManager.get_next_choices()
           │  door entered
           ▼
       advance depth, or start the next floor after boss/treasure
            │  repeat until death or quit
           ▼
      Player death → RunManager.end_run() → reload game_manager scene
           │  hub + player recreated, last save loaded
           ▼
      Hub again
```

There is no return-to-hub door during a run. A run ends only by death or by
quitting to the main menu.

---

## Autoloads and global state

Order follows `project.godot`.

| Autoload | Owns | Persists across scene changes? |
| --- | --- | --- |
| `PhantomCameraManager` | Phantom Camera addon singleton | Yes |
| `InputManager` | Last-used device, controller family, cursor visibility, action glyphs | Yes |
| `DebugUI` | On-screen log queue and visibility | Yes |
| `RunManager` | Room pool, `current_depth`, `current_room`, `is_run_active` | Yes |
| `SaveManager` | `current_save`, save/load functions | Yes |
| `SettingsManager` | `user://settings.cfg` ConfigFile; applies audio, display, render scale and outlines (pixel filter is a no-op) | Yes |
| `HitStopManager` | `Engine.time_scale` freeze and camera shake | Yes |
| `FloatingTexts` | Pool of floating texts (damage numbers, heals, barks) on canvas layer -1 | Yes |
| `ItemRegistery` | `id → ItemData` dictionary and tag pools | Yes |
| `AudioManager` | Music and sound-effect playback | Yes |
| `TransitionScreen` | Room-to-room transition overlay | Yes |
| `LoadingScreen` | Game-start loading overlay, scene loading and effect warmup | Yes |

### Why `RunManager` state matters

The main menu and the next game scene reuse the same autoload instance, so run state
survives a quit to the menu unless something resets it. The pause menu's warning Quit
calls `RunManager.abandon_run()`, which ends the run without saving; before 2026-12-02
it did not, and a later Quit in the hub warned and skipped saving
([NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active), fixed).

### Why `SaveManager` state matters

`SaveManager.current_save` is replaced only by a successful load or save. A
version-mismatched save returns `false` and leaves the previous/default value in
place. The player then keeps the stats it received from its scene defaults or
its previous load.

---

## Scene ownership

### `GameManager`

`Scenes/Managers/game_manager.tscn` is the run container.

- Exports `game_data: GameData` and `player_scene: PackedScene`.
- On `_ready` it instantiates the player, adds it as a child, and places it at
  the hub's `SpawnPoint`.
- Connects `RunManager.room_change_requested` to its room-loading method.
- On a room change it frees every child of `LevelContainer`, frees every node in
  the `item_pickup` group, then instantiates the requested `RoomData.room_scene`.
- It sets `new_level.room_data = data` **before** adding the room, so
  `BaseRoom._ready()` can spawn loot.
- It positions the player at the new room's direct child `SpawnPoint`, copying
  position and rotation. Without a `SpawnPoint`, the player is placed at
  `Vector3.ZERO`.
- It tracks `accumulated_play_time` and has kill-stat fields, but only play time
  is populated; nothing calls `enemies_killed()`.

The hub is an ordinary child of `LevelContainer`. The first room change frees it.
The `hub` member still points at the freed node, but `get_spawn_point()` is only
called during initial `_ready`, before that happens.

### `BaseRoom`

Every run-room scene has `Scripts/Utility/Generation/base_room.gd` on its root.
`BaseRoom` is a `Node`, not a `Node3D`, so room roots are `Node3D` with the
script attached.

On `_ready` it:

1. Collects the direct `DoorPortal` children of `Doors` into `doors`.
2. Collects direct `Marker3D` children of `ItemSpawnMarkers` into
   `item_spawners`.
3. Spawns the room's regular/elite enemies at `EnemySpawnArea` points.
4. Finds all descendants of class `Enemy`, scales them for the floor, counts
   only those with `counts_toward_room_clear = true`, and connects those
   `killed` signals.
5. Hands out combat tokens and calls `on_room_cleared()` immediately if the
   counted enemy total is zero.
6. Logs the room root name to `DebugUI`.

On clear it:

1. Optionally removes non-counted enemies whose
   `despawn_when_room_cleared` is enabled.
2. Asks `ItemFactory.pick_room_items()` for the room's items. `CHEST` mode
   creates one `LootChest` with rolled offers; `PICKUPS` mode creates rolled
   pickup instances.
3. Requests the next choices from `RunManager` (a combat/elite pair, or the
   boss/treasure options near the end of a floor).
4. Gives each placed door one choice with `setup_door()`, in child order, which
   activates it and passes whether the door changes floor; it also shows the
   `RoomBanner`s under it as that room's type. Doors without a choice stay
   inactive and their banners stay plain and rolled up.

Only as many pickup-mode loot items as there are item markers can be spawned.
The chest uses the first marker. The current treasure scene's marker count caps
its configured loot count.

### `DoorPortal`

`Scenes/Utility/Generation/door_portal.tscn` is an `Area3D` with a door asset,
`DoorBars`, a box trigger, and a debug `Plane`, placed by hand under a room's
`Doors` (or directly under the hub).

- Scaling the `DoorPortal` node resizes the asset, bars, trigger and plane
  together; there are no separate `size`/`depth` exports.
- The plane is visible in the editor; in game it follows `DebugUI.visible`.
  `door_visible` can hide the door asset itself.
- `is_active` is false until `setup_door(data, floor_exit)` stores the
  `RoomData` and activates it; `DoorBars` plays its opening animation.
- `Blocker` is a `StaticBody3D` (layer World) with the trigger's box. It keeps
  the player and enemies out of a locked doorway, and is switched off (deferred)
  when the door opens or, for a hub door, at `_ready`. Before 2026-12-07 a locked
  door had no collision, so the player could walk into the doorway.
- A normal door calls `RunManager.advance_depth(target, floor_exit)` and then
  requests the target room. It acts only on a body in the `player` group.
- A hub door (`is_hub_door = true`) is active from the start, refills the
  player's health, and calls `RunManager.start_new_run()` instead.

### Player scene

`Scenes/Characters/Player/skellington.tscn` owns:

- `Player` body, `StatsComponent` (stats from `average_skeleton.tres`), `HealthComponent`,
  `InventoryManager`, `WeaponComponent`, and `RingComponent`.
- `PlayerStateMachine` with Idle, Move, Dash, Hurt, and Death states.
- `PhantomCamera3D`, `Camera3D`, and `PhantomCameraHost`.
- `PlayerModel` with `EquipmentVisuals`, which attaches equipped armour, hats,
  and held weapons to the skeleton.
- `GameUI`, which contains the HUD, inventory, pause menu, dialogue, tooltips,
  and the chest/shop/ring-shop/weapon-rack panels.
- `PlayerInteractComponent`.

The `WeaponComponent` has an innate unarmed `WeaponData`; equipping a
`WeaponItemData` swaps in the held weapon's damage, reach, cooldown, size and
swing.

The player scene is instantiated by `GameManager` and added directly under the
game manager, not under `LevelContainer`. Room changes do not free the player.

### UI scene tree

`Scenes/UI/game_ui.tscn` is a `Control` with `process_mode = ALWAYS`. Its
children are:

- `HUD` — segmented health bar, cash, and contextual interaction prompt.
- `Inventory` (`inventory_UI.tscn`) — equipment, stat sheet and tooltip.
- `RewardPanel` — treasure chest choices.
- `ShopPanel`, `RingShopPanel`, and `WeaponRackPanel` — wares, ring, and weapon
  purchases.
- `DialogueBox` — shopkeeper text and a five-second timer.
- `PauseMenu` — Resume, Settings, Quit, and run-loss warning. Its
  `SettingsPanel` is shared with the main menu.

`PauseMenu` loads the main menu by path string instead of an exported
`PackedScene`. A static reference would form a cycle:
`pause_menu → main_menu → game_manager → player → game_ui → pause_menu`.
Godot cannot resolve that cycle and reports "Parse Error: Busy".

### Hub scene

`Scenes/Levels/hub.tscn` is a hand-built level with `base_room.gd` on its root
(`Hub`). It contains:

- The game manager's `WorldEnvironment` supplies a black sky and enables
  volumetric fog (density 0 in the scene). The hub has its own visible
  `DirectionalLight3D`, while the game manager's directional light starts
  hidden; torches add local light.
- `SpawnPoint` at the player start, in front of the training dummy.
- `Shopkeeper` with its own `InteractComponent`, `stock_every_item = true`, and
  a `DebugOnly` child that hides the wares shop unless the debug console is
  open.
- `RingShop` and `WeaponRack`, the normal hub shops.
- `LootChest` with `hub_reward = true` and `hub_loot_room = 01Treasure.tres`;
  it offers one item while an unclaimed boss reward is pending. The pending flag
  is saved in `GameData.is_hub_chest_unlocked`, restored on load, and cleared when
  the chest is claimed.
- `DoorPortal` directly under the hub root, with `is_hub_door = true`.
- `TrainingDummy`, a prop that takes hits and jerks on each one (see
  [Character plan, section 7](character-plan.md#7-props)).
- Set dressing: arch, display box, torches, pots, coins, and the `hub` node with
  the walls, stairs, floor and their collisions.

The hub has no `room_data` assigned on the scene instance, so `BaseRoom`
returns early in `on_room_cleared()`: no loot spawning and no generated doors.
Its root does use `base_room.gd`, and `Hub.tres` exists in the pool, but the
`HUB` room type is never rolled. It has no free item pickups.

---

## Scene inventory

### Used scenes

| Scene | Used by | Notes |
| --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | Main scene | Hands off to `LoadingScreen` on Play |
| `Scenes/UI/loading_screen.tscn` | Autoload | Game-start loading overlay, scene loading and effect warmup |
| `Scenes/Managers/game_manager.tscn` | LoadingScreen | Run container |
| `Scenes/Managers/run_manager.tscn` | Autoload | Script is the actual state owner |
| `Scenes/Characters/Player/skellington.tscn` | Game manager | Player, camera, UI |
| `Scenes/Levels/hub.tscn` | Game manager, `Hub.tres` | Hub |
| `Scenes/Levels/Rooms/Combat/01–11_combat_room.tscn` | Room resources | Enemy spawn areas; authored gargoyles in 04, 07 and 08 |
| `Scenes/Levels/Rooms/Elite/01–03_elite_room.tscn` | Room resources | Enemy spawns; authored gargoyle/statue in 02 |
| `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` | Room resource | One reward marker; spawns a selectable chest from the `treasure` tag pool; offers roll through `ItemFactory` |
| `Scenes/Levels/Rooms/Boss/01_boss_room.tscn` | Room resource | Enemy spawns and authored gargoyles; adds the big-boss placeholder on qualifying floors |
| `Scenes/Levels/Rooms/Debug/enemy_gallery_room.tscn` | `EnemyGallery.tres` | Debug-only enemy showcase, reached through the room picker |
| `Scenes/Levels/Rooms/Dungeon/dungeon.tscn` | Treasure room | Geometry sub-scene |
| `Scenes/Characters/Enemies/bat_enemy.tscn` | Regular room spawns | Dynamically spawned `Bat` body |
| `Scenes/Characters/Enemies/wizard_enemy.tscn` | Regular room spawns | Humanoid caster with a wizard loadout |
| `Scenes/Characters/Enemies/knight_enemy.tscn` | Regular room spawns | Humanoid melee enemy with a knight loadout |
| `Scenes/Characters/Enemies/rogue_enemy.tscn` | Regular room spawns | Humanoid melee enemy with a rogue loadout |
| `Scenes/Characters/Enemies/wild_card_enemy.tscn` | Boss rooms | Big-boss placeholder scene |
| `Scenes/Characters/Enemies/ghost_enemy.tscn` | Elite rooms | Extra chaser enemy at qualifying depths |
| `Scenes/Characters/Enemies/walking_gargoyle_enemy.tscn` | Elite rooms | Extra chaser enemy at qualifying depths |
| `Scenes/Characters/Enemies/static_gargoyle_enemy.tscn` | Combat 04/07/08, Elite 02, Boss 01 | Stationary ranged enemy |
| `Scenes/Characters/Props/gargoyle_statue.tscn` | Boss room | Static prop, excluded from enemy count |
| `Scenes/Characters/Props/training_dummy_prop.tscn` | Hub | Hittable training prop |
| `Scenes/Characters/Props/pot_01–04_prop.tscn` | Hub and rooms | Hittable set dressing |
| `Scenes/Characters/Enemies/Asset-Scenes/bat.tscn` | `bat_enemy.tscn` | Animated model |
| `Scenes/Characters/Enemies/Asset-Scenes/ghost.tscn` | `ghost_enemy.tscn` | Animated model |
| `Scenes/Characters/Enemies/lil_guy_enemy.tscn` | Knight, rogue and wild-card inherited scenes | Shared humanoid enemy base |
| `Scenes/Characters/Enemies/Asset-Scenes/lilGuy_enemy.tscn` | `wizard_enemy.tscn` | Animated model |
| `Scenes/Characters/Enemies/Asset-Scenes/ModularGuy_enemy.tscn` | `lil_guy_enemy.tscn` | Animated humanoid base |
| `Scenes/Characters/Enemies/Asset-Scenes/walking_gargoyle.tscn` | `walking_gargoyle_enemy.tscn` | Animated model (`gargoyle.glb` + `gargoyle_anim_tree.tres`) |
| `Scenes/Characters/NPC/Shopkeeper.tscn` | Hub | The wares shop: opens stock-backed shop; dialogue is the empty-stock fallback. Hidden by a `DebugOnly` child unless the debug menu is open |
| `Scenes/Characters/NPC/ring_shop.tscn` | Hub | Opens `RingShopPanel`; its keeper invites and waves goodbye (`ShopkeeperAnimations`); see [Rings](rings.md) |
| `Scenes/Characters/NPC/weapon_rack.tscn` | Hub | Opens `WeaponRackPanel`; unlocks weapons once, then holds them for free |
| `Scenes/Components/health_component.tscn` | Player/enemy scenes | Node component |
| `Scenes/Components/weapon_component.tscn` | Player/enemy scenes | Attack spawner |
| `Scenes/Components/interact_component.tscn` | Pickups, loot chest, shops | Area3D |
| `Scenes/Components/player_interact_component.tscn` | Player | Area3D detector |
| `Scenes/Dynamics/Attack.tscn` | `Weapon` | Swing sprite and hitbox |
| `Scenes/Dynamics/fireball_3d.tscn` | `GargoyleEnemy` | Ranged projectile with visual, collision, and impact effects |
| `Scenes/Utility/Generation/door_portal.tscn` | Hub and `BaseRoom` | Transition trigger |
| `Scenes/Items/item_pickup.tscn` | Pickup-mode room loot, player drops | Pickup container |
| `Scenes/Items/loot_chest.tscn` | Treasure-room clear, hub reward | Offers item choices through `RewardPanel` |
| `Scenes/Items/coin.tscn` | Combat 11, Elite 03 | Visual coin prop |
| `Scenes/Items/coin_drop.tscn` | `Coin.drop()` | Dropped coin with sparkle, drop burst and pickup ring |
| Item `model` scenes under `Assets/3D/` (for example `Environment/sword.tscn` and `weapons/morningstar.tscn`) | Weapon/equipment `model` and visual profiles | Pickup and held models |
| `Scenes/UI/game_ui.tscn` | Player scene | UI root |
| `Scenes/UI/hud.tscn` | Game UI | HUD |
| `Scenes/UI/inventory_UI.tscn` | Game UI | Inventory |
| `Scenes/UI/item_tooltip.tscn` | Comparison views; legacy inventory layout | Tooltip |
| `Scenes/UI/reward_ui.tscn` | Game UI | Treasure chest reward choice |
| `Scenes/UI/shop_panel.tscn` | Game UI | Debug wares purchases from `ShopStock` |
| `Scenes/UI/ring_shop_panel.tscn` | Game UI | Buy, upgrade, equip and unequip rings |
| `Scenes/UI/ring_slots_row.tscn` | Ring shop panel | The five worn rings |
| `Scenes/UI/weapon_rack_panel.tscn` | Game UI | Unlock, take, and put away weapons |
| `Scenes/UI/item_comparison_view.tscn` | Chest/shop/rack panels | Item stat preview |
| `Scenes/UI/pause_menu.tscn` | Game UI | Pause menu |
| `Scenes/UI/settings_panel.tscn` | Main menu, pause menu | Shared settings panel |
| `Scenes/Utility/debug_ui.tscn` | Autoload | Hidden log |
| `Scenes/Environment/torch.tscn` | Hub, rooms | Decoration |

### Unused or legacy scenes

| Scene | Status |
| --- | --- |
| `Scenes/Levels/Rooms/base_room.tscn` | Template scene; not referenced by a `RoomData` |
| `Scenes/Levels/devroom.tscn` | Legacy test room; not referenced |
| `Scenes/Items/healing_pool.tscn` | Legacy test pickup; not referenced |
| `Scenes/Items/Weapons/base_weapon.tscn` | Template weapon scene; not referenced |
| `Scenes/Components/hitbox_component.tscn` | Legacy area-to-area damage path; not placed in current scenes |
| `Scenes/Components/hurtbox_component.tscn` | Legacy; not placed in any current character |
| `Scenes/UI/inventory_panel.tscn` | Legacy inventory layout; the player uses `inventory_UI.tscn` |
| `Scenes/UI/slot_widget.tscn` | Only used by the legacy `inventory_panel.tscn` |
| `Scenes/UI/chest_panel.tscn` | Legacy chest layout; the game uses `reward_ui.tscn` |
| `Scenes/Characters/Enemies/Asset-Scenes/bigGuy.tscn` | Unreferenced animation asset |
| `Scenes/sandbox/*.tscn` | Editor sandbox scenes; not part of the game flow (their shaders are referenced elsewhere) |

Weapon item scenes now come from each item's `model` and `visual_profile`
(`EquipmentVisuals` strips collision nodes when it attaches a cosmetic). There
are no current `01sword.tscn`/`01axe.tscn` scenes to treat as damage dealers.

---

## Data flow

### Stats and equipment

```text
stats.base (the player's PlayerStats)
    + equipped item strategies, run in equip order
    + ring strategies, repeated once per ring level
    = stats.total
          ├─ total.max_health → HUD bone count and initial health
          ├─ total.move_speed → player movement and dash
          ├─ total.attack/strength/damage_percent → Weapon.get_damage()
          ├─ total.attack_speed → Weapon.get_cooldown()
          ├─ total.attack_velocity/attack_size → attack travel and hitbox
          ├─ total.crit_chance → attack crit roll
          ├─ total.cash_gain → extra coins per kill
          └─ total.stance → HealthComponent stagger threshold
```

Enemy AI also reads `total.windup_time` and `total.recovery_time`; enemies use
`body_size` for model and collision scaling. Defence, i-frames and life steal
are stored but not read. `crit_multi` is not used by the normal weapon crit
(which doubles damage) and is only read by a fixed-damage strategy. See
[Save and stats](save-and-stats.md) and [Stats roadmap](stats-plan.md).

Cash is a save-only field on the player's `PlayerStats` base sheet, not a
`CharacterStats` stat and not a strategy. `Player.get_cash()` reads
`PlayerStats.cash`; `add_cash()` and `spend_cash()` write it. The player loads
and saves it through `SaveManager`. `ShopPanel`, `RingShopPanel` and
`WeaponRackPanel` spend this cash. The chest/shop runbook is a historical design
document, not a current-state checklist.

### Items

```text
Resources/Items/**/*.tres
    │  ItemRegistery scans at startup and builds tag pools
    ▼
id → ItemData dictionary
    │  ItemFactory.create() on chest/pickup
    ▼
InventoryItem { data, rolled_stats, roll_seed }
    │  Player/Inventory use item.get_strategies()
    ▼
SaveGame.player_stats.single_equipment_ids + item_rolls
```

Item pickups carry a direct `ItemData`/`InventoryItem` reference; the registry is
needed for restoring IDs from a save, ID uniqueness, tag pools, and loot
weighting. The wares shop and weapon rack create plain `InventoryItem.new()`
offers, so those purchases do not roll random stats.

### Rooms

```text
Resources/Rooms/**/*.tres
    │  RunManager recursively scans at startup
    ▼
room_pool: Array[RoomData]
    │  choice by room_type (combat/elite, boss, treasure)
    ▼
get_next_choices() → DoorPortal.setup_door()
    │  player enters door
    ▼
GameManager instantiates RoomData.room_scene
```

`RunManager.room_pool` is exported on the autoload scene, but `_ready()` clears
it and rescans the folder. Editing the exported array in the inspector has no
runtime effect. The scan includes `HUB` and `DEBUG` resources; neither type is
picked by the run generator.

---

## Lifecycle and state

| Event | What changes | What is reset |
| --- | --- | --- |
| New process | Autoloads created, room/item scans run | All state |
| Play Game | `LoadingScreen` loads `game_manager`, warms effects/item models, then reveals it; the player loads the save | Scene-local state |
| Hub door entered | `RunManager` floor/depth reset, `is_run_active = true`, random combat room | Hub is freed |
| Room cleared | Enemies despawn if configured, loot and doors spawn | Nothing |
| Normal door entered | `current_depth` advances (+1 combat, +`elite_skip` elite, or to the boss depth), next room requested | Current room is freed |
| Final post-boss treasure exit | `current_floor` increments, depth resets to 0, first combat room requested | Current room is freed |
| Player death | After 1.5 s, coins are collected, run items are cleared, `end_run()` saves and reloads the game scene | Run depth, room, run loot; cash/base stats are saved, rings and unlocked weapons persist |
| Pause → Quit in hub | Saves, then changes to main menu | Scene state; save persists |
| Pause → Quit during run → confirm | `abandon_run()`, then main menu, **without saving** | Run progress, run items and cash earned in the run |
| Window close | Nothing explicit | Any unsaved progress |

The default generator has 10 room slots per floor, one boss at depth 10, one
post-boss treasure, then the next floor. Periodic treasure is disabled in the
current config (`treasure_every_n_rooms = 0`). The cycle repeats; there is no
terminal victory state.

The death reload is a full scene reload. It does **not** resume the run. Before
saving, `PlayerDeath` clears the backpack and run equipment except the
main-hand weapon, so run loot is lost while rings and unlocked weapons persist.
Current health is reset to full. Run progress is not saved, tracked as
[NP-001](known-problems.md#np-001-no-run-save-or-resume).

---

## Architectural constraints and gotchas

- **Only one player.** `get_tree().get_first_node_in_group("player")` is used
  throughout. A second player would break interaction, save, hit-stop, and HUD
  assumptions.
- **Only one game manager.** Save and room loading use the first node in the
  `game_manager` group.
- **Room roots must be `BaseRoom`.** `GameManager` casts the instantiated root to
  `BaseRoom`; a root without the script causes a null access when `room_data` is
  assigned.
- **Room resources are discovered by folder scan.** Adding a resource to the
  exported pool is not enough and is overwritten.
- **Item resources are discovered by folder scan.** An item saved elsewhere is
  not registered and cannot be restored from a save by ID.
- **The hub is not a room in the generation sense.** It has its own scene and
  its own door. Its root has the `BaseRoom` script but no `RoomData`.
- **UI is `process_mode = ALWAYS`.** The pause menu and game UI continue to
  process while the tree is paused. The player, enemies, and world do not. This
  is why the inventory can open while paused. `GameUI` coordinates modals and the
  pause menu; do not add a second pause owner.
- **The player's stats component survives only as long as the player scene.**
  On death the scene reloads and `_ready` loads the save again. The saved base
  sheet (including cash) is not an autoload.
- **No run data is stored on `RunManager` for saving.** Depth, current room, and
  active flag are session-only.

---

## Where to look next

- For room creation and the exact marker/resource contract, see
  [Adding a room](guides/adding-rooms.md).
- For item creation and obtainability, see
  [Adding an item](guides/adding-items.md).
- For the layer and enemy issues summarized above, see
  [Known problems](known-problems.md).

*China #1*
