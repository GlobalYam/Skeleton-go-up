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

| Autoload | Owns | Persists across scene changes? |
| --- | --- | --- |
| `InputManager` | Last-used device, controller family, cursor visibility, action glyphs | Yes |
| `RunManager` | Room pool, `current_depth`, `current_room`, `is_run_active` | Yes |
| `SaveManager` | `current_save`, save/load functions | Yes |
| `DebugUI` | On-screen log queue and visibility | Yes |
| `HitStopManager` | `Engine.time_scale` freeze and camera shake | Yes |
| `SettingsManager` | `user://settings.cfg` ConfigFile | Yes |
| `ItemRegistery` | `id → ItemData` dictionary; tag pool is scaffolded | Yes |
| `AudioManager` | Music and sound-effect playback | Yes |
| `TransitionScreen` | Scene transition overlay | Yes |
| `LoadingScreen` | Game-start loading overlay, scene loading and effect warmup | Yes |
| `PhantomCameraManager` | Phantom Camera addon singleton | Yes |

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

1. Collects the direct `Door3D` children of `Doors` into `doors`.
2. Collects direct `Marker3D` children of `ItemSpawnMarkers` into
   `item_spawners`.
3. Finds all descendants of class `Enemy`, counts only those with
   `counts_toward_room_clear = true`, and connects those `killed` signals.
4. Calls `on_room_cleared()` immediately if the count is zero.
5. Logs the room root name to `DebugUI`.

On clear it:

1. Optionally removes non-counted enemies whose
   `despawn_when_room_cleared` is enabled.
2. Asks `ItemFactory.pick_room_items()` for the room's items. `CHEST` mode
   creates one `LootChest` with rolled offers; `PICKUPS` mode creates rolled
   pickup instances.
3. Requests two choices from `RunManager`.
4. Gives each placed door one choice with `setup_door()`, in child order, which
   activates it, and shows the `RoomBanner`s under it as that room's type. Doors
   without a choice stay inactive and their banners stay plain and rolled up.

`Door3D` (`Scripts/Utility/Generation/door_3d.gd`, `@tool`) is a flat plane
placed by hand in the room. Its `size` export (width, height) sizes the plane
and the trigger box; its `depth` export is the trigger's thickness. The plane
shows in the editor, and in game only while the debug menu (`DebugUI`) is open.
The hub's door has `is_hub_door` set and is active from the start.

Only as many loot items as there are item markers can be spawned. The current
treasure scene's marker count caps its configured loot count.

### `Door3D`

`Scenes/Utility/Generation/door_3d.tscn` is an `Area3D` with a `Plane` mesh and a
box trigger, placed by hand under a room's `Doors`.

- `size` and `depth` (exports, `@tool`) set the plane and trigger by scaling the
  child nodes, so the door itself and the banners under it are never stretched.
- The plane is visible in the editor; in game it follows `DebugUI.visible`.
- `is_active` is false until `setup_door(data)` stores the `RoomData` and
  activates it.
- A normal door increments `RunManager.current_depth` and requests the target
  room. It acts only on a body in the `player` group.
- A hub door (`is_hub_door = true`) is active from the start and calls
  `RunManager.start_new_run()` instead.

### Player scene

`Scenes/Characters/Player/skellington.tscn` owns:

- `Player` body, `StatsComponent` (stats from `average_skeleton.tres`), `HealthComponent`,
  `InventoryManager`, `WeaponComponent`.
- `PlayerStateMachine` with Idle, Move, Dash, Hurt, and Death states.
- `PhantomCamera3D`, `Camera3D`, and `PhantomCameraHost`.
- `GameUI`, which contains HUD, inventory, pause menu, dialogue, and tooltips.
- `PlayerInteractComponent`.

The player scene is instantiated by `GameManager` and added directly under the
game manager, not under `LevelContainer`. Room changes do not free the player.

### UI scene tree

`Scenes/UI/game_ui.tscn` is a `Control` with `process_mode = ALWAYS`. Its
children are:

- `HUD` — segmented health bar, cash, and contextual interaction prompt.
- `InventoryPanel` — equipment, bag, stats sheet, tooltip.
- `ChestPanel` and `ShopPanel` — treasure chest choices and hub purchases.
- `DialogueBox` — shopkeeper text and a five-second timer.
- `PauseMenu` — Resume, Settings, Quit, and run-loss warning.

`PauseMenu` loads the main menu by path string instead of an exported
`PackedScene`. A static reference would form a cycle:
`pause_menu → main_menu → game_manager → player → game_ui → pause_menu`.
Godot cannot resolve that cycle and reports "Parse Error: Busy".

### Hub scene

`Scenes/Levels/hub.tscn` is a hand-built level with `base_room.gd` on its root
(`Hub`). It contains:

- `WorldEnvironment` (black sky, fog, glow). The game manager's
  `DirectionalLight3D` starts hidden, so the torches are the only lights.
- `SpawnPoint` at the player start, in front of the training dummy.
- `Shopkeeper` with its own `InteractComponent`.
- `Door3D` in the arch, with `is_hub_door = true` and
  `starting_room_data = 01Combat.tres`.
- `TrainingDummy`, a prop that takes hits and jerks on each one (see
  [Character plan, section 7](character-plan.md#7-props)).
- Set dressing: arch, decorative chest, display box, torches,
  and the `hub` node with the walls, stairs, floor and their collisions.

The hub has no `RoomData` assigned, so `BaseRoom` returns early in
`on_room_cleared()`: no loot spawning and no generated doors. It has no item
pickups.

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
| `Scenes/Levels/Rooms/Combat/01–10_combat_room.tscn` | Room resources | Combat scenes have enemy spawn areas; authored gargoyles in 07 |
| `Scenes/Levels/Rooms/Elite/01–03_elite_room.tscn` | Room resources | Enemy spawns; authored gargoyles/statue in 02 |
| `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` | Room resource | One reward marker; spawns a selectable chest from the explicit 12-item table; offers roll through `ItemFactory` |
| `Scenes/Levels/Rooms/Boss/01_boss_room.tscn` | Room resource | Enemy spawns and authored gargoyles; no unique boss character |
| `Scenes/Levels/Rooms/Dungeon/dungeon.tscn` | Treasure room | Geometry sub-scene |
| `Scenes/Characters/Enemies/bat_enemy.tscn` | Rooms with enemy spawn areas | Dynamically spawned `Bat` body |
| `Scenes/Characters/Enemies/ghost_enemy.tscn` | Elite rooms | Extra chaser enemy at qualifying depths |
| `Scenes/Characters/Enemies/walking_gargoyle_enemy.tscn` | Elite rooms | Extra chaser enemy at qualifying depths |
| `Scenes/Characters/Enemies/static_gargoyle_enemy.tscn` | Combat 07, Elite 02, Boss 01 | Stationary ranged enemy |
| `Scenes/Characters/Props/gargoyle_statue.tscn` | Decorative room placements | Static prop, excluded from enemy count |
| `Scenes/Characters/Enemies/Asset-Scenes/bat.tscn` | `bat_enemy.tscn` | Animated model |
| `Scenes/Characters/Enemies/Asset-Scenes/ghost.tscn` | `ghost_enemy.tscn` | Animated model |
| `Scenes/Characters/Enemies/Asset-Scenes/walking_gargoyle.tscn` | `walking_gargoyle_enemy.tscn` | Animated model (`gargoyle.glb` + `gargoyle_anim_tree.tres`) |
| `Scenes/Characters/NPC/Shopkeeper.tscn` | Hub | The wares shop: opens stock-backed shop; dialogue is the empty-stock fallback. Hidden by a `DebugOnly` child unless the debug menu is open |
| `Scenes/Characters/NPC/ring_shop.tscn` | Hub | Opens `RingShopPanel`; its keeper invites and waves goodbye (`ShopkeeperAnimations`); see [Rings](rings.md) |
| `Scenes/Components/health_component.tscn` | Player/enemy scenes | Node component |
| `Scenes/Components/weapon_component.tscn` | Player/enemy scenes | Attack spawner |
| `Scenes/Components/interact_component.tscn` | Pickups, loot chest, shopkeeper | Area3D |
| `Scenes/Components/player_interact_component.tscn` | Player | Area3D detector |
| `Scenes/Dynamics/Attack.tscn` | `Weapon` | Swing sprite and hitbox |
| `Scenes/Dynamics/fireball_3d.tscn` | `GargoyleEnemy` | Ranged projectile with visual, collision, and impact effects |
| `Scenes/Utility/Generation/door_3d.tscn` | Hub and `BaseRoom` | Transition trigger |
| `Scenes/Items/item_pickup.tscn` | Pickup-mode room loot, player drops, optional placed pickups | Pickup container |
| `Scenes/Items/loot_chest.tscn` | Treasure-room clear | Offers item choices through `ChestPanel` |
| `Assets/3D/import/Gear/Weapons/sword.glb`, `Assets/3D/asset_scenes/weapons/morningstar.tscn` (the glb scaled to 0.118) | Sword and Mace item `model` | Pickup and held models |
| `Scenes/Items/Armor/Head/01hat.tscn` | Hat item `model` | Visual model used at pickup |
| `Scenes/UI/game_ui.tscn` | Player scene | UI root |
| `Scenes/UI/hud.tscn` | Game UI | HUD |
| `Scenes/UI/inventory_panel.tscn` | Game UI | Inventory |
| `Scenes/UI/item_tooltip.tscn` | Inventory panel | Tooltip |
| `Scenes/UI/chest_panel.tscn` | Game UI | Treasure reward choice |
| `Scenes/UI/shop_panel.tscn` | Game UI | Hub purchases from `ShopStock` |
| `Scenes/UI/ring_shop_panel.tscn` | Game UI | Buy, upgrade, equip and unequip rings |
| `Scenes/UI/ring_slots_row.tscn` | Ring shop panel | The five worn rings |
| `Scenes/UI/item_comparison_view.tscn` | Chest/shop panels | Item stat preview |
| `Scenes/UI/slot_widget.tscn` | Inventory panel | Slot widget |
| `Scenes/UI/pause_menu.tscn` | Game UI | Pause menu |
| `Scenes/Utility/debug_ui.tscn` | Autoload | Hidden log |
| `Scenes/Environment/torch.tscn` | Hub, rooms | Decoration |

### Unused or legacy scenes

| Scene | Status |
| --- | --- |
| `Scenes/Levels/Rooms/base_room.tscn` | Template scene; not referenced by a `RoomData` |
| `Scenes/Levels/devroom.tscn` | Legacy test room; not referenced |
| `Scenes/Items/coin.tscn` | Visual only; not referenced |
| `Scenes/Items/Weapons/base_weapon.tscn` | Template weapon scene; not referenced |
| `Scenes/Components/hitbox_component.tscn` | Legacy area-to-area damage path; only embedded in unused weapon models |
| `Scenes/Components/hurtbox_component.tscn` | Legacy; not placed in any current character |

`Scenes/Items/Weapons/01sword.tscn` and `01axe.tscn` are used as **pickup
models**, not as equipped weapons. Their old `HitboxComponent` children are on
the Components layer (layer 8) and are inert in the current damage pipeline.
Do not assume those scenes define weapon damage.

---

## Data flow

### Stats and equipment

```text
stats.base (the player's PlayerStats)
    + stat strategies of the equipped InventoryItems, run in equip order
    = stats.total
          ├─ total.max_health → HUD bone count and initial health
          ├─ total.move_speed → player movement and dash
          ├─ total.attack → Weapon damage
          └─ total.stance → HealthComponent stagger threshold
```

The other stats on `stats.total` exist and are displayed (or are skipped by the
sheet when no row exists), but no player combat code reads them. Enemy AI also
reads `total.windup_time` and `total.recovery_time`. See
[Save and stats](save-and-stats.md) and [Stats roadmap](stats-plan.md).

Cash is a save-only field on the player's `PlayerStats` base sheet, not a
`CharacterStats` stat and not a strategy. `Player.get_cash()` reads
`PlayerStats.cash`; `add_cash()` and `spend_cash()` write it. The player loads
and saves it through `SaveManager`. The hub's `ShopPanel` spends this cash on its
configured `ShopStock`. The chest/shop runbook is a historical design document,
not a current-state checklist.

### Items

```text
Resources/Items/**/*.tres
    │  ItemRegistery scans at startup (tag pool scaffolded)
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
needed for restoring IDs from a save, ID uniqueness, and the planned tag pool.
The shop still creates plain `InventoryItem.new()` offers, so it does not roll.

### Rooms

```text
Resources/Rooms/**/*.tres
    │  RunManager recursively scans at startup
    ▼
room_pool: Array[RoomData]
    │  weighted roll by room_type
    ▼
get_next_choices() → Door3D.setup_door()
    │  player enters door
    ▼
GameManager instantiates RoomData.room_scene
```

`RunManager.room_pool` is also exported on the autoload scene and has 11 entries
serialized in `run_manager.tscn`, but `_ready()` clears it and rescans the folder.
Editing the exported array in the inspector has no runtime effect.

---

## Lifecycle and state

| Event | What changes | What is reset |
| --- | --- | --- |
| New process | Autoloads created, room/item scans run | All state |
| Play Game | `game_manager` scene loaded, player loads save | Scene-local state |
| Hub door entered | `RunManager` floor/depth reset, `is_run_active = true`, random combat room | Hub is freed |
| Room cleared | Loot and doors spawn | Nothing |
| Normal door entered | `current_depth` advances, next room requested | Current room is freed |
| Final post-boss treasure exit | `current_floor` increments, depth resets to 1, first combat room requested | Current room is freed |
| Player death | After 1.5 s, `end_run()` saves, then reloads the game scene | Run depth, room, run loot; player reloads the last save (cash, equipped items and rolls, rings) |
| Pause → Quit in hub | Saves, then changes to main menu | Scene state; save persists |
| Pause → Quit during run → confirm | `abandon_run()`, then main menu, **without saving** | Run progress, run items and cash earned in the run |
| Window close | Nothing explicit | Any unsaved progress |

The default generator has 10 room slots per floor, periodic treasure at depth
5, a boss at depth 10, then post-boss treasure before the next floor. The cycle
repeats; there is no terminal victory state.

The death reload is a full scene reload. It does **not** resume the run. The
player's inventory, base stats, and cash revert to the last save (or defaults
if no save exists); current health is reset to full. Run progress is not saved,
tracked as [NP-001](known-problems.md#np-001-no-run-save-or-resume).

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
  is why the inventory can open while paused; it is also why pause and inventory
  can get out of sync.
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
