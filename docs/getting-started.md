# Getting started

This page covers opening the project, running it, and verifying that the build
is healthy. It also records the project settings that the rest of the docs refer
to.

---

## Requirements

| Requirement | Value |
| --- | --- |
| Engine | **Godot 4.7.2**, standard build |
| Language | GDScript only; C# is not required |
| Renderer | Forward+ |
| Physics | Jolt Physics |
| Main scene | `res://Scenes/UI/main_menu.tscn` |
| Project name | `NumbersGoUp` (folder `numbers-go-up`) |
| In-game title | `Skeleton Go UP!!!!` |

The project declares `config/features=PackedStringArray("4.7", "Forward Plus")`.
Opening it with an older Godot 4.x release may work for some files but is not
the supported setup. Use 4.7.2 when reproducing bugs.

---

## Open the project

1. Install **Godot 4.7.2**.
2. Launch Godot, choose **Import**, and select `project.godot`.
3. Let the first import finish. The project uses several editor addons, so the
   first open can take a minute.
4. Press **F5**. The main menu appears.

The main menu's **Play Game** button hands off to the `LoadingScreen` autoload
(`Scenes/UI/loading_screen.tscn`). It shows a black overlay, loads
`res://Scenes/Managers/game_manager.tscn`, instantiates the on-demand effects
and item models once to warm their materials and rendering pipelines, then
reveals the game. See [Effects, warmup](effects.md#startup-warmup). The game
manager creates the player, keeps the hub under `LevelContainer`, and receives
room changes from `RunManager`. The loader runs only when starting from the
main menu; room-to-room changes still use `TransitionScreen`.

**Quit** closes the process. There is no separate "load game" button: the player
always loads `user://save_slot_1.tres` when the game scene starts.

### If resources appear missing

- Close the editor.
- Delete the generated `.godot/` directory.
- Reopen the project and let it re-import.

`.godot/` is gitignored. Do not commit it.

---

## Controls

All bindings live in `project.godot`. There is no in-game rebinding UI.
`InputManager` switches between keyboard/mouse and controller from the last
device used, hides the cursor for controller play, and picks Xbox or PlayStation
glyphs from the controller name.

| Action | Keyboard/mouse | Controller | Behaviour |
| --- | --- | --- | --- |
| Move | `WASD` | Left stick / D-pad | Move along the camera's screen directions |
| Aim | Mouse cursor | Right stick | Aim from the player; the controller keeps its last direction at neutral |
| `dash` | `Space` | `A` / Cross | Short speed burst while moving |
| `attack` | Left mouse button | `B` / Circle | Spawn a swing toward the aim direction |
| `interact` | `E` | `X` / Square | Pick up loot, open treasure chests, browse the hub shop |
| `pause` | `Esc` | Start / Options | Open/close the pause menu; B closes most overlays |
| `toggle_inventory` | `Tab` or `I` | `Y` / Triangle | Open/close the inventory and pause the tree |
| Inventory part | `[` or `]` | LB / RB or L1 / R1 | Inspect the next body part in the inventory |
| Inventory rotation | Right-drag | Right stick | Turn the character preview in the inventory |
| Inventory drop | Drop button | `A` / Cross | Drop the inspected equipment |
| `toggle_console` | `§` (physical key 167, `KEY_SECTION`) | Back | Show/hide the debug log; backtick is **not** bound |
| `reset` | `R` | — | Kill the player, which reloads the game scene |

`attack` is an `InputEventMouseButton` with `button_index = 1` and
`device = -1`, so it works with any pointing device. It also accepts the
controller's `B` / Circle button.

### Debug behaviours that ship with the build

The debug console starts hidden (`DebugUI.visible = false`). When it is made
visible with the toggle key:

- `E` adds `+1` to the player's `max_health` (a permanent stat change for
  the current session, and it can be saved).
- Every loaded enemy checks `E` and kills itself. One press can clear the room.
- Room and inventory messages become visible, but only for five seconds each.
- `R` rerolls the offers in an open treasure chest's reward panel from the
  room's loot table.

These behaviours are debug-only but are present in normal builds. See
[Known problems](known-problems.md#np-023-debug-console-cheats-ship-enabled).

---

## Project settings

### Autoloads

The project has eleven autoloads. Their order matters at startup.

| Autoload | Source | Purpose |
| --- | --- | --- |
| `PhantomCameraManager` | `addons/phantom_camera/scripts/managers/phantom_camera_manager.gd` | Camera addon singleton |
| `InputManager` | `Scripts/Managers/input_manager.gd` | Tracks the active device, cursor, and controller glyphs |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` / `Scripts/Utility/debug_ui.gd` | Hidden in-game log overlay; also provides `DebugUI.print` |
| `RunManager` | `Scenes/Managers/run_manager.tscn` / `Scripts/Utility/Generation/run_manager.gd` | Room pool, depth, room choices, run start/end |
| `SaveManager` | `Scripts/Managers/save_manager.gd` | Reads/writes the single save slot |
| `SettingsManager` | `Scripts/Managers/settings_manager.gd` | Writes `user://settings.cfg`; applies nothing yet |
| `HitStopManager` | `Scripts/Managers/hit_stop_manager.gd` | Freezes `Engine.time_scale` briefly and shakes the camera |
| `ItemRegistery` | `Scripts/Managers/item_registery.gd` | Scans `res://Resources/Items/` for `ItemData` IDs |
| `AudioManager` | `Scenes/Managers/audio_manager.tscn` | Music and sound-effect playback |
| `TransitionScreen` | `Scenes/UI/transition_screen.tscn` | Scene transition overlay |
| `LoadingScreen` | `Scenes/UI/loading_screen.tscn` | Game-start loading overlay and effect warmup |

`ItemRegistery` is misspelled in the project settings and in every call site.
The misspelling is part of the current API; renaming it requires changing the
autoload name and all references together.

### Physics layers

The names come from `project.godot`:

| Layer | Name | Current use |
| --- | --- | --- |
| 1 | World | World geometry |
| 2 | Player | Player `CharacterBody3D` |
| 3 | Enemy | Bat, ghost, and gargoyle character bodies |
| 4 | NPC | Shopkeeper body |
| 5 | Interactable | `InteractComponent` areas |
| 6 | Loot | Reserved; not used by current pickup logic |
| 7 | Hazard | Reserved |
| 8 | Components | Legacy hitbox/hurtbox areas |

Concrete masks in the current scenes:

- Player: `collision_layer = 2`, `collision_mask = 125` (World, Enemy, NPC,
  Interactable, Loot, Hazard — not Components).
- Enemy bodies: layer 4 (Enemy), mask 5 (World + Enemy).
- Gargoyle fireball: layer 0, mask 3 (World + Player).
- Player attack: `collision_layer = 0`, `collision_mask = 31` (layers 1–5).
- Interactable areas: layer 16 (layer 5), mask 0.
- Player interaction area: layer 0, mask 16.
- Door: `collision_mask = 2`, default collision layer.
- Shopkeeper body: layer 8 (NPC), mask 3 (World + Player).

The player's mask includes Enemy, while enemy bodies do not include Player in
their mask. The fireball uses its own mask and ignores enemy bodies.

### Editor plugins

The project enables these plugins in `project.godot`:

| Plugin | Version | Use |
| --- | --- | --- |
| GDQuest GDScript Formatter | 0.26.0 | Formatting |
| Todo Manager | 2.7.0 | TODO dock |
| Phantom Camera | 0.11.0.3 | Runtime camera and editor tools |
| Project Time Tracker | 3.0.0 | Local time tracking; writes to a gitignored file |
| Script-IDE | 2.2.5 | Script tabs/outline |

The Phantom Camera plugin owns `PhantomCamera3D`, `PhantomCameraHost`, and the
camera noise resource used by the hit-stop shake. Removing the plugin breaks the
player scene.

---

## First launch and save location

On first launch there is no save. The player's stats come from
`Resources/Characters/Player/average_skeleton.tres`:

| Stat | Default |
| --- | --- |
| Max health | 6 |
| Move speed | 10 |
| Attack | 1 |
| Attack speed | 10 |
| Attack size | 1 |
| Defence | 1 |
| Crit chance | 10 |
| Crit multiplier | 1.5 |
| I-frames | 10 |
| Life steal | 0 |
| Stance | 0 |
| Windup time | 0 |
| Recovery time | 0 |

Cash starts at `0` and is stored on the saved `PlayerStats.cash` field. It is
not a `CharacterStats` stat. The player loads and saves this base sheet through
`SaveManager`.

The save file is written to:

```text
user://save_slot_1.tres
```

On Linux that is usually:

```text
~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_1.tres
```

The project name is part of that path. Changing `config/name` in
`project.godot` moves the `user://` directory and makes existing saves appear
missing. The slot number is hardcoded to `1` in the player load, the pause-menu
save, and `RunManager.end_run()`, so there is exactly one slot. The save format
is version **6**; a version-5 file from an older checkout is rejected, not
migrated.

The defaults in `character_stats.gd` are a rough default enemy. Balance the
player in `average_skeleton.tres`, not there.

---

## Smoke test

These checks are useful after importing, moving files, or changing settings.

### Headless boot

From the repository root, with Godot on `PATH`:

```bash
godot --headless --path . --quit-after 5
```

A healthy headless boot prints the engine version, room and item counts, and
save-path line, then exits with code 0. Current counts are:

```text
Loaded 17 rooms into the pool.
ItemRegistry: 12 items
Save file location for kasper: ...
```

If the counts differ, room or item content may have changed; both counts are
dynamic and expected to change when resources are added or removed. A missing
save on first launch is normal.

### In-game smoke test

Run this after fixing the cash/stat regression above.

1. Main menu → **Play Game**. The hub appears.
2. Browse the shopkeeper's wares and test the training dummy. The hub has no
   free item pickups; treasure-room chests and the hub shop are item sources.
3. Press `Tab`; the inventory opens and the game pauses. Equip an item with
   left click, hover for a tooltip, close with `Tab`.
4. Walk into the hub door. A run starts in a random combat room.
5. Rooms with enemy spawn areas add bats according to floor/depth. Elite rooms
   may add ghosts; some encounters also contain gargoyles. Kill the counted
   enemies to activate the doors, then continue through the floor route.
6. Open the pause menu with `Esc`. If `RunManager.is_run_active` is true, the
   Quit button shows a warning that the run will be lost.
7. Let an enemy kill you or press `R`. The player falls, the game scene reloads,
   and the last saved player data is loaded; run progress itself is not resumed.

Things that are expected *not* to happen yet: a terminal win screen, a saved
run position, or a generated `SHOP` room and fully functional settings system.

---

## Folder map

| Path | Contents |
| --- | --- |
| `Assets/` | 2D UI, effects, models, materials, weapons, Easter-egg textures |
| `Resources/` | Room, item, enemy, player, and game-data `.tres` resources |
| `Scenes/` | Characters, components, levels/rooms, items, managers, UI, utility |
| `Scripts/` | GDScript grouped by feature |
| `addons/` | Vendored editor plugins; do not edit unless updating a plugin |
| `docs/` | This documentation |
| `project.godot` | Input map, autoloads, layers, renderer, plugins |

Important resource roots:

- `Resources/Rooms/` — recursively scanned at startup; every `RoomData` found
  is added to the run pool.
- `Resources/Items/` — recursively scanned at startup; every `ItemData` found is
  registered by `id`.
- `Resources/Characters/Enemy/` — `bat_stats.tres`, `ghost_stats.tres`.
- `Resources/Characters/Player/average_skeleton.tres` — the player's stats.

---

## Common problems

| Symptom | Likely cause |
| --- | --- |
| "No save at: user://save_slot_1.tres" | First launch, or project name changed |
| Save was ignored after an update | A newer save version is discarded; older v6/v7 saves migrate to v8. Back up the file before changing the schema |
| Room count is wrong | A `.tres` under `Resources/Rooms/` is missing, extra, or not a `RoomData` |
| Item count is wrong | A `.tres` under `Resources/Items/` is missing, extra, or has an empty/duplicate `id` |
| Player spawns at the world origin | The room is missing a direct child `SpawnPoint` |
| Player falls through the room | Missing floor collision |
| Enemy stands still | Missing/broken `NavigationRegion3D` or no baked navigation mesh |
| Room never opens doors | An enemy is present but not a class `Enemy`, or its `killed` signal is not reaching `BaseRoom` |
| Can't see where a door leads | The door has no `RoomBanner` children; doors themselves are invisible unless the debug menu is open |
| Inventory changes vanish after quitting mid-run | The pause-menu quit path warns and does not save; only a hub quit or `RunManager.end_run()` saves |
| Settings do nothing | Settings are not implemented |

For a complete list, see [Known problems](known-problems.md).

*China #1*
