# Conventions and gotchas

This page records the patterns the project actually uses, the constraints that
are easy to break, and the checks that catch the mistakes this codebase has
already made. It is written for someone adding content or changing a system
without rewriting the project.

The guides for the two common content tasks are
[Adding a room](guides/adding-rooms.md) and
[Adding an item](guides/adding-items.md).

---

## Engine and project assumptions

- **Godot 4.7.2**, standard build, GDScript only.
- Renderer: **Forward+**.
- Physics: **Jolt Physics**.
- Main scene: `res://Scenes/UI/main_menu.tscn`.
- Project name: `NumbersGoUp`.
- The game is a prototype. Systems are allowed to be partial, but the docs and
  the issue register must say so.

Do not commit `.godot/`, `.import/`, exported builds, or editor temporary files.
Do not edit `addons/` unless you are updating a vendored plugin; those files are
third-party and are not part of the game's conventions.

---

## Folder layout

| Path | Contents |
| --- | --- |
| `Assets/` | Models, materials, textures, UI art, effects, Easter eggs |
| `Resources/` | `.tres` resources for rooms, items, enemies, player, game data |
| `Scenes/` | Scenes grouped by feature: characters, components, levels, UI, utility |
| `Scripts/` | GDScript grouped by feature |
| `addons/` | Vendored editor plugins |
| `docs/` | This documentation |
| `project.godot` | Input map, autoloads, layers, plugins, renderer |

Resource discovery is folder-based, not list-based:

- every `RoomData` `.tres`/`.res` under `Resources/Rooms/` is scanned into the
  run pool;
- every `ItemData` `.tres`/`.res` under `Resources/Items/` is registered by ID.

Moving a resource out of those roots makes it disappear from the game. The
exported `RunManager.room_pool` array in the inspector is overwritten at startup;
editing it has no runtime effect.

---

## GDScript style in this project

Observed and expected:

- **Tabs** for indentation, as in the existing scripts.
- `snake_case` for files, functions, variables, signals, and node names.
- `PascalCase` for `class_name` types and scene root names.
- `SCREAMING_SNAKE_CASE` for constants.
- `@export` for values that designers should tune in the inspector.
- `@onready` for child lookups.
- `class_name` on reusable types (`Player`, `Enemy`, `BaseRoom`, `RoomData`,
  `ItemData`, `InventoryManager`, `EquipmentData`, and so on).
- Autoload scripts generally do **not** declare a `class_name`; they are
  addressed through the autoload name (`RunManager`, `SaveManager`, `DebugUI`,
  `ItemRegistery`, `HitStopManager`, `SettingsManager`).
- Signals use past-tense or event names: `health_changed`, `cash_changed`,
  `stats_changed`, `state_changed`, `room_change_requested`,
  `inventory_rejected`, `killed`.
- Debug output goes through `DebugUI.print()` for in-game logs and `print()` for
  boot-time or diagnostic output.
- Comments explain intent and known hacks. Several `TODO`/`FIXME` comments mark
  real gaps; do not delete them without addressing the gap.

There is no formatter-enforced style beyond the GDQuest formatter plugin. Match
the surrounding file rather than reformatting unrelated code.

### Names that are easy to get wrong

| Correct name | Common mistake |
| --- | --- |
| `ItemRegistery` | `ItemRegistry` (the autoload is misspelled everywhere) |
| `SpawnPoint` | `SpawnPosition` (all current rooms use `SpawnPoint`) |
| `Doors` | Any other parent name |
| `ItemSpawnMarkers` | Any other parent name |
| `EquipmentSlot.Type.RING_1` / `RING_2` | `RING1` / `RING2` |
| `room_type` | `type` (reserved/shadowing) |

The `ItemRegistery` spelling is part of the public autoload API. Renaming it
requires changing the autoload registration and every call site together.

---

## Scene ownership

Keep these ownership rules intact:

- **One player.** The first node in the `player` group is the player for
  interaction, HUD, save, hit stop, and camera. A second player breaks the
  assumptions.
- **One game manager.** Save and room loading use the first node in the
  `game_manager` group.
- **The player owns the UI.** `GameUI` is a child of `skellington.tscn`, not a
  separate autoload. It is recreated with the player.
- **The game manager owns the level.** `LevelContainer` holds the hub and then
  the current room. Room changes free its children.
- **`BaseRoom` owns room clear logic.** Every run-room root must have
  `base_room.gd`. `GameManager` casts the instantiated root to `BaseRoom` and
  then assigns `room_data`; a root without the script causes a null access.
- **The hub is not a generated room.** Its root uses `base_room.gd` but the
  instance has no `room_data`. It is a hand-built scene with its own door,
  debug-only wares shopkeeper, ring shop, weapon rack, reward chest and spawn
  point. It is loaded directly by `GameManager`, not selected from the room
  pool, even though `Hub.tres` exists.
- **Rooms are added after `room_data` is assigned.** This ordering is what lets
  `BaseRoom._ready()` spawn loot.
- **Rooms do not own the player or UI.** They only provide geometry, markers,
  enemies, and optional navigation.

### Avoid static scene dependency cycles

This project has already broken once with a cycle:

```text
pause_menu → main_menu → game_manager → player → game_ui → pause_menu
```

Godot cannot resolve a cycle between text resources. The second file fails with:

```text
ERROR: scene/resources/resource_format_text.cpp - Parse Error: Busy.
ERROR: Failed loading resource: res://...
```

Because autoloads load at boot, one cycle can look like a project-wide failure.

Rules:

- If scene A can reach scene B, do not give B a static `@export PackedScene` or
  `preload()` pointing back to A.
- Prefer runtime lookup by group, autoload, or path string for back-references.
  `PauseMenu` loads the main menu via
  `res://Scenes/UI/main_menu.tscn` for exactly this reason.
- `class_name` alone does not create a scene dependency; a `preload` or an
  exported `PackedScene` does.
- When adding a new global reference, ask which scene will instantiate it and
  which scene it can reach.

---

## Autoloads

The autoload order in `project.godot` is:

| Order | Autoload | Role |
| --- | --- | --- |
| 1 | `PhantomCameraManager` | Camera plugin singleton |
| 2 | `InputManager` | Last-used input device, cursor, and controller glyphs |
| 3 | `DebugUI` | Hidden log overlay |
| 4 | `RunManager` | Room pool, depth, choices, run state |
| 5 | `SaveManager` | Save/load one slot |
| 6 | `SettingsManager` | Settings file; applies audio, display, render scale and outlines (pixel filter is a no-op) |
| 7 | `HitStopManager` | Time freeze and camera shake |
| 8 | `ItemRegistery` | Item ID registry and tag pools |
| 9 | `AudioManager` | Music and sound playback |
| 10 | `TransitionScreen` | Room-to-room transition overlay |
| 11 | `LoadingScreen` | Game-start loading overlay, scene loading and effect warmup |

Order matters at startup. The room and item scans run in `_ready`; the player
loads the save when the game scene is created, after autoloads are ready.

Do not put scene-specific state in an autoload unless it must survive a scene
reload. `RunManager` and `SaveManager` survive; player stats and inventory do
not.

---

## Resource identity and UIDs

Godot 4 stores resource UIDs in `.uid` files and in `.tscn`/`.tres` references.
The project uses UIDs extensively.

- Move and rename scenes/resources through the **FileSystem dock**, not the OS
  file manager, so Godot updates references.
- Do not hand-edit UIDs.
- Do not delete a `.uid` file for a script that is still referenced.
- Do not reuse an item `id` after deleting an item; saves use IDs as their only
  item reference.
- Do not rename `RoomData.room_name` expecting a save migration; run state is
  not saved, but logs and the debug room picker use it.
- Keep item resources under `Resources/Items/` and room resources under
  `Resources/Rooms/`; the scans are recursive but rooted there.
- `.tres` is preferred. Both the item registry and the room scan accept `.tres`
  and `.res`.

When a resource is duplicated in the editor, give it a new `id` and a new
`room_name`, then update the scene/resource references. Duplicating a scene does
not automatically update an exported `PackedScene` field elsewhere.

---

## Physics layers and collision

Layer values from `project.godot`:

| Layer | Bit value | Name | Current use |
| --- | --- | --- | --- |
| 1 | 1 | World | World geometry |
| 2 | 2 | Player | Player body |
| 3 | 4 | Enemy | Enemy character bodies |
| 4 | 8 | NPC | Shopkeeper body |
| 5 | 16 | Interactable | `InteractComponent` areas |
| 6 | 32 | Loot | Reserved; pickups do not use it |
| 7 | 64 | Hazard | Reserved |
| 8 | 128 | Components | Legacy hitbox/hurtbox areas |

Concrete current masks:

- Player body: layer 65538 (layer 2 plus unnamed layer 17), mask 125 (World,
  Enemy, NPC, Interactable, Loot, Hazard).
- Enemy body: `collision_layer = 4` (Enemy bit; layer 3), mask 5
  (World + Enemy).
- Attack: `collision_layer = 0`, mask 6 (Player + Enemy).
- Interactable area: `collision_layer = 16` (Interactable bit; layer 5), mask 0.
- Player interaction area: layer 0, mask 16 (Interactable bit).
- Door: default collision layer, mask 65538 (layer 2 plus unnamed layer 17).
- Shopkeeper body: `collision_layer = 8` (NPC bit; layer 4), mask 3
  (World, Player).

Rules:

- Set a body's layer to what it **is**, and its mask to what it should collide
  with. Enemy bodies are on the Enemy layer (4) but their mask is World + Enemy,
  so enemies do not collide with the player.
- Interaction areas use layer 5 and no mask; the player detector uses mask 5.
- Attack masks should include only intended damage targets. The current mask 6
  is Player + Enemy, so attacks do not hit NPC/interactable or world geometry.
- Test physical collision separately from attack collision. Enemies can pass
  through the player because the player's mask includes Enemy but the enemy mask
  does not include Player.
- The player mask and door mask also include an unnamed layer 17
  (value 65536); keep both in step if you change player detection.

---

## Pausing, process modes, and timers

`GameUI` and `PauseMenu` use `process_mode = Always` (3). Their children inherit
it, so the HUD, inventory, tooltips, and pause buttons keep processing while
`SceneTree.paused = true`. The player, enemies, attacks, and world nodes use the
default pausable mode and stop.

Consequences and rules:

- Opening the inventory sets `SceneTree.paused = true`; closing it sets it back
  to false. Do not set `paused` from two different UI nodes without a shared
  state check.
- `GameUI` owns every in-game pause: `_apply()` sets `paused` from the open panel
  or pause menu, and `back()` is the only Esc/B/Start handler (see
  [UI](ui.md#ui-states-and-esc-the-back-stack)). Panels and `PauseMenu` never set
  `paused` themselves, except the menu's quit-to-main-menu buttons. The old pause/inventory
  overlap is fixed; the archived `NP-005` anchor is kept for old links.
- `SceneTree.create_timer(seconds)` uses `process_always = true` by default, so
  it continues while the tree is paused unless you pass `false`. Enemy/prop
  death despawn timers, fireball impact cleanup, audio cleanup and the debug-log
  cleanup use the default and expire during pause. Attack lifetime and weapon
  cooldown use `_process`/`_physics_process` on pausable nodes, so they stop with
  the tree. See
  [NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).
- A node `Timer` follows its node's process mode. The dialogue timer is under
  `GameUI`, so it runs while paused. The chest-open effect timer explicitly
  passes `false` so it waits during the modal pause.
- Hit stop sets `Engine.time_scale = 0`. The hit-stop timer explicitly ignores
  time scale; most gameplay timers do not. Do not confuse pause with hit stop.
- UI animations and tweens use scaled time. A hit stop also freezes them unless
  their node ignores time scale.

When adding a new timed action, decide explicitly whether it should pause, run
in real time, or use physics delta.

---

## Save and versioning

The save is a `SaveGame` resource with:

- `version` (currently **8**);
- `player_stats` (base stats, cash, equipped item IDs and rolls, rings, and
  unlocked weapon IDs);
- `game_data` (play time, counters, and hub-chest flag).

Rules:

- Bump `SaveGame.CURRENT_VERSION` whenever the on-disk shape changes.
- `SaveMigration` upgrades v6 saves to v7 and v7 to v8 on load. The loader
  rejects a save newer than `CURRENT_VERSION`. If you need to keep older saves,
  add a migration before bumping, or document that saves are discarded.
- A new stat is one int or float export on `CharacterStats`. Tooltips,
  `StatBonusStrategy`'s fields and the save all read `CharacterStats.stat_names()`.
  Also:
  - give it a default that suits a rough default enemy, and write the player's
    value into `average_skeleton.tres`;
  - add it to `CharacterStats.PERCENT_KEYS` if it is shown as a percentage;
  - add it to `PlayerStatsPanel.SHOWN_STATS` once gameplay reads it for the player, so the
    inventory stat sheet shows it (the sheet lists only stats that do something);
  - bump `SaveGame.CURRENT_VERSION`, since the save shape changes.
- Add a new saved field to `SaveGame`/`GameData` and both populate/load paths.
- Cash is a save-only field on `PlayerStats`, not a `CharacterStats` stat.
  `PlayerStats.cash` is its only storage. Read it through `Player.get_cash()`;
  mutate it through `add_cash()` / `spend_cash()`; never add a `Player.cash`,
  HUD, shop, manager, or `GameData` copy. `cash_changed` is a notification.
- Item IDs are permanent keys. Never reuse an ID.
- Only the bottom hat in the head stack is saved; extra hats and backpack
  storage are not. Quantities, affixes, and cooldowns are not saved; adding them
  requires changing the saved item-record format and the version.
- There is one hardcoded slot (`1`). A slot picker is a feature, not a rename.
- Save on an explicit hub Quit, at `RunManager.end_run()`, and after a
  successful wares, ring, or weapon-rack purchase. There is no autosave. See
  [Save and stats](save-and-stats.md).

### Save-related checks

1. Save with equipped items (including rolled items), rings, and an unlocked
   weapon.
2. Relaunch and verify the equipped IDs, item rolls, ring levels/slots, and
   weapon unlocks survive.
3. Save a stack of 2+ and check the quantity survives (it currently does not).
4. Change a version number and verify the mismatch/migration is reported.
5. Try an unknown ID and confirm the warning.
6. With `backpack_enabled` turned on, try more than 16 stored items and confirm
   the UI limit. Storage itself is not saved.

---

## Room content contract

A run-room scene must satisfy all of these:

- Root is a `Node3D` with `Scripts/Utility/Generation/base_room.gd`.
- A direct child `SpawnPoint` (`Marker3D`) exists. Missing it places the player
  at `Vector3.ZERO`.
- A direct child `Doors` (`Node3D`) contains at least two `DoorPortal` instances
  (`Scenes/Utility/Generation/door_portal.tscn`) for two choices.
- Optional direct child `ItemSpawnMarkers` (`Node3D`) contains `Marker3D`
  children; `loot_count` is capped by this count.
- Enemies are descendants with the `Enemy` class and a `killed` signal.
- If enemies chase, a `NavigationRegion3D` has a baked navigation mesh covering
  the playable floor.
- The scene is referenced by a `RoomData` resource under `Resources/Rooms/`.
- `RoomData.room_type` matches the intended roll. The default is `COMBAT` (0).
- `RoomData.room_scene` points at the scene.
- The scene is not the hub unless it is deliberately handled as the hub.

Room clear behaviour:

- On ready, `BaseRoom` counts descendants of class `Enemy` whose
  `counts_toward_room_clear` flag is enabled, then connects their `killed`
  signals. The normal room spawns happen before this count.
- A non-counted enemy can opt into `despawn_when_room_cleared`; otherwise it
  remains active after the counted enemies are gone.
- Zero counted enemies clears immediately.
- On clear, it spawns loot and requests the next choices from `RunManager` (one
  or two doors, depending on depth: combat/elite, boss, or post-boss treasure).
- It activates one placed door per choice, in child order of `Doors`, and passes
  the floor-exit flag.
- An enemy added after `_ready` is not counted.
- A room with zero doors traps the player.

See [Run generation](run-generation.md) and
[NP-038](known-problems.md#np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub).

---

## Item content contract

- Resource extends `ItemData` or `EquipmentData` (or `WeaponItemData` for a
  main-hand weapon).
- `id` is unique, non-empty, and permanent.
- `item_name`, `description`, `icon`, and `model` are set.
- `equipment_slot_type` is correct for equippable items; `NONE` means the item
  cannot be equipped. Held non-weapons use `OFF_HAND` (`8`); main-hand weapons
  use `WeaponItemData` in `HAND`.
- Leave `is_stackable` and `max_stack_size` at their defaults. Stacking is a
  placeholder, loses quantity on save, and rolled items never stack.
- Fixed bonuses are one `StatBonusStrategy` in `strategies`, every stat listed, 0
  if unaffected. Max health, move speed, attack, strength, damage percent,
  attack speed, attack velocity, attack size, crit chance, cash gain, and stance
  affect gameplay.
- Random stats use `stat_rolls`; the roll replaces the authored amount for that
  stat. Keep the authored value as the legacy fallback. Do not put rolls on a
  stackable item.
- Attack strategies are supported; see `AttackTrailStrategy` and the Can.
- `loot_tags` and `loot_weight` work through `ItemRegistery.get_pool()` and
  `pick_weighted()`; a room can use `loot_table` or `loot_tags`. The treasure
  room uses the `treasure` tag.
- The resource lives under `Resources/Items/` and is `.tres` (the registry also
  accepts `.res`, but `.tres` is preferred).
- It is made obtainable through a room `loot_table`/`loot_tags`, the hub ring
  shop, the weapon rack, the post-boss hub chest, or the debug wares shop.
  Creating the resource alone does not place it.
- Equipment `model` and `visual_profile` scenes are attached to the player by
  `EquipmentVisuals`; pickup and reward cards use the model for display.
  Cosmetic copies strip collision nodes.
- Tooltips read the instance, so a missing icon/name is visible immediately and
  rolled values come from `InventoryItem.get_effective_stats()`.

See [Inventory](inventory.md) and [Adding an item](guides/adding-items.md).

---

## Signals and groups

Groups used by current code:

| Group | Members | Used by |
| --- | --- | --- |
| `player` | Player | Interaction, HUD, save, hit stop, enemies, doors |
| `game_manager` | GameManager | Save/load |
| `game_ui` | GameUI | Shopkeeper dialogue |
| `item_pickup` | Every `ItemPickup` | `GameManager` clears them on room change |
| `enemy` | Enemy scenes | Declared, not queried by gameplay |

Signals are the normal way to cross scene boundaries. Prefer connecting to a
signal over hardcoding a node path into another scene. The current room clear
path is a good example: `Enemy.killed` → `BaseRoom.on_enemy_killed`.

When connecting:

- guard against duplicate connections (`is_connected`) when a node may be
  re-entered;
- remember that a freed emitter disconnects automatically;
- do not rely on dictionary iteration order for gameplay decisions. Equipment
  order happens to be insertion order and is used for auto-equip.

---

## Debugging

- `DebugUI.print()` adds a five-second line to the hidden console. It is not a
  substitute for a visible error message.
- The console toggle is the **0** key (physical keycode 48), not the
  backtick/grave or Section key. See [UI](ui.md#debug-console).
- With the console visible, `E` (interact) makes every loaded enemy kill itself,
  `N` skips the room, `P` deletes the save and reloads, `C` grants cash, `L`
  opens the room picker, `R` kills the player (or rerolls an open chest), and
  `+`/`-`/`,`/`.` adjust camera and pixelation. Do not leave the console open
  while testing normal balance.
- Headless boot is the fastest smoke test:

  ```bash
  godot --headless --path . --quit-after 5
  ```

  It should print `Loaded 18 rooms into the pool.`,
  `ItemRegistery: 55 items, 8 tags`, and the main-menu save-path line, then
  exit 0.
- Play the **full game**, not only a room scene, when testing rooms, loot,
  doors, saving, or run depth. A room scene has no `RunManager` room request and
  no `room_data` unless loaded through the game manager, so loot will not spawn.
- The debug console is the only in-game log. If a message is missing, the
  console is probably hidden.

---

## Testing checklist before committing

1. `godot --headless --path . --quit-after 5` exits 0 with the expected counts.
2. Main menu → Play → hub loads; player is at `SpawnPoint`, not the origin.
3. Pick up equipment with `E`; it auto-equips or swaps out the current item. With
   backpack storage off, non-equippable loot is rejected.
4. Open and close inventory with `Tab`; pause and resume with `Esc`; do not
   leave the tree in the wrong pause state.
5. Start a run; confirm the first room and doors.
6. Clear a room; confirm doors appear and the room does not re-clear twice.
7. Enter a door; depth increases (or an elite skips ahead) and the old room is
   freed.
8. Die, or press `R` while the debug console is open; the game scene reloads and
   the hub returns.
9. Quit from the hub; relaunch; cash, equipped items and rolls, rings, weapon
   unlocks, and base stats persist. Cash must still be the value on
   `PlayerStats.cash`, not a separate HUD/player copy.
10. Check the debug console for new errors, especially `look_at` failures.
11. `git status` shows only the files you intended to change.
12. Update [Known problems](known-problems.md) if you fixed or introduced an
   issue.

---

## Documentation rules

- The source is the authority. If a document and the source disagree, fix the
  document or add an issue; do not quietly change behaviour to match prose.
- Mark features clearly as **implemented**, **partial/dormant**, or **planned**.
  The [stats roadmap](stats-plan.md) is planned, not current.
- Record defects with a stable `NP-###` ID and a heading anchor. Do not renumber
  an existing issue; add a new one.
- Keep editor guides editor-only: no code or scene file changes.
- Do not edit vendored addon documentation.
- Re-run the smoke checks after moving resources or changing autoloads.

---

## Repository hygiene

- Do not commit `.godot/`, imported caches, crash logs, or exported builds.
- Remove editor temporary files. `Scenes/Characters/Enemies/Slime.tscn1858409884.tmp`
  and `Scenes/Characters/Enemies/bat_enemy.tscn30637931781.tmp` are committed
  examples of what not to keep. See
  [NP-047](known-problems.md#np-047-tracked-editor-temp-files-remain).
- Do not leave the project on a broken scene dependency cycle.
- Do not rename autoloads, item IDs, or save fields without checking every
  reference and the save implications.
- Do not modify `addons/` for game features; put project code under `Scripts/`.
- Keep documentation changes separate from gameplay changes when possible.

---

## Gotchas with concrete precedent

| Gotcha | Precedent |
| --- | --- |
| Static resource cycle | `PauseMenu` used to export the main menu; see the cycle section |
| Scene cast to `BaseRoom` | A room root without the script nulls in `GameManager` |
| Missing `SpawnPoint` | Player placed at `Vector3.ZERO` |
| One door | Combat room 05 shows only one of two choices |
| No navigation bake | Enemies cannot path in a new room |
| Enemy not class `Enemy` | Room ignores it and clears immediately |
| Enemy added after ready | Not counted; room may clear early |
| Room scene not under `Resources/Rooms/` | Never enters the pool |
| Item not under `Resources/Items/` | Not registered; save ID cannot restore |
| Duplicate item ID | First scanned file wins, silently |
| `.res` item | Accepted by the registry, though `.tres` is preferred |
| Renamed item ID | Existing save loses the item |
| Paused timer default | Enemy/prop despawn timers continue while paused |
| Editing the exported room pool | Overwritten by the folder scan |
| Hiding `Sort` | No sort UI; `sort_in_place()` is not called |

When in doubt, read the relevant script and run the full game once. The
documentation and the issue register are only useful if they match what the
project actually does.

*China #1*
