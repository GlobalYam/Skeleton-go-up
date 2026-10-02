# Conventions & gotchas

Patterns this project relies on, and the mistakes it has actually made. Each
"gotcha" section describes something that broke or nearly broke here.

## Never create a scene dependency cycle

This is the most dangerous mistake available in this project, and it has broken
the whole project once. Godot's text resource loader cannot resolve a cycle; the
second file to be parsed fails with:

```
ERROR: scene/resources/resource_format_text.cpp:293 - Parse Error: Busy. [Resource file res://…]
ERROR: Failed loading resource: res://…
```

Because autoloads load at boot, one cycle can take down the entire game — every
unrelated scene in the cycle reports the error, which makes it look catastrophic.
**`Parse Error: Busy` always means a cycle, never a syntax error.**

The rule: **if scene A would be reachable from scene B, A must not statically
reference B.** Static references come from `@export var x: PackedScene` /
`: Resource` fields, `preload()`, and instanced child nodes.

### The cycle that shipped

```
pause_menu → main_menu → game_manager → skellington(player) → game_ui → pause_menu
```

`PauseMenu` was instanced inside the player *and* held an
`@export var main_menu: PackedScene` pointing back at the main menu, which loads
the game manager, which contains the player. The fix was to reference it by path
at runtime instead:

```gdscript
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

func _on_quit_button_pressed() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

`load()` / `change_scene_to_file()` at runtime cannot form a cycle — nothing is
being parsed at that point. Keep `@export var x: PackedScene` only when the
target genuinely sits *below* the referencing node:

- `MainMenu` → `GameManager` — legal, one direction only
- `BaseRoom` → `Door3D` — legal, `Door3D` references nothing back up
- `GameUI` → `PauseMenu` — legal

### Checking for a cycle

No tooling required. If you can draw a path from the new target back to the
referencing scene through `ext_resource` entries and instanced nodes, you will get
`Parse Error: Busy`.

## Pausing

- Anything that must keep working while `get_tree().paused == true` needs
  `process_mode = PROCESS_MODE_ALWAYS` (3) or `WHEN_PAUSED` (2). A paused
  SceneTree stops input and processing on nodes that inherit pause, so an
  un-annotated pause menu is unusable — every button is dead the moment it opens.
  `PauseMenu` correctly sets `PROCESS_MODE_ALWAYS`.
- A full-screen overlay should start `visible = false` **and** hide itself in
  `_ready`. Doing only the second works, but leaves a frame where the overlay is
  visible on boot — which is exactly what happened when `visible = false` was
  removed from `pause_menu.tscn`. See
  [P44](known-problems.md#p44--pause_menutscn-still-has-no-visible--false).
- **A debug overlay that is meant to be off should start off.** `DebugUI` starts
  visible, so `if DebugUI.visible:` is `true` on the first frame of a release
  build — and it guards two debug behaviours that ship. A toggle bound to a key
  does not substitute for `visible = false` in the scene file. See
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- The inverse-condition form (`if visible: pause() else: unpause()`) gets this
  wrong as soon as the node is visible by default. `PauseMenu` uses explicit
  `pause()` / `resume()`, which is the safer shape.
- **Unpause before `change_scene_to_*`**, or the incoming scene's `_ready` tweens
  and animations start frozen.

## Cross-references between classes

- **`class_name` gives a global type. An autoload node name gives a global
  value.** Neither resolves inside a `--script` harness, because `--script`
  replaces the main loop. A throwaway test script touching `SaveManager` will
  report `Identifier not found`, and any script that `load()`s one that does will
  fail to compile entirely. Drive a real scene to test runtime behaviour.
- `DebugUI` and `RunManager` are **autoload node names, not `class_name`
  classes**. `SaveManager` and `SettingsManager` are also bare names with no
  `class_name` — referring to `save_manager.gd`'s class by name will not work.
- **Script files are snake_case and the filename matches the `class_name`**
  (`save_game.gd` → `SaveGame`, `enemy_base.gd` → `Enemy`). This holds for every
  script in `Scripts/`. The exceptions are deliberate: autoload scripts, whose
  node name is their identity (`save_manager.gd` → `SaveManager`), and
  `settings_manager.gd` → `SettingsManager`.
- **`RoomType` lives on `RoomData`, not on `RunManager`.** It used to be declared
  as two separate enums in `room_data.gd` and `run_manager.gd`; the duplicate was
  removed and `run_manager.gd` now references `RoomData.RoomType` throughout.
  `room_data.gd` is the single source of truth. It gained `HUB` in `5659325`, and
  adding an enum value there means checking every `_get_rooms_by_type()` caller —
  the generator has no code path that requests it.
- **`@export` does not mean "saved".** It only affects serialisation if the object
  itself reaches a `ResourceSaver`. `InventoryManager.storage` and `.equipment`
  are `@export`ed, but the manager is a `Node` and never reaches one, so neither
  is in any save file. The only carrier on the save path is
  `PlayerStats.inventory`. See
  [P17](known-problems.md#p17--equipment-is-not-saved).

## Duck-typed contracts fail silently

Two places in this project look up behaviour by name rather than by type, and both
have the same weakness.

### The save bridge

```gdscript
var player = get_tree().get_first_node_in_group("player")
if player and player.has_method("populate_save_data"):
    player.populate_save_data(snapshot.player_stats)
```

A `has_method` guard can tell you whether a method **exists**. It cannot tell you
whether it **does anything**. A misspelled name and an empty body are
indistinguishable at the call site.

This has bitten three times:

1. The method was misspelled `load_form_save_data` (not `from`), so the guard
   failed, loading silently did nothing, and `load_game()` still returned `true`
   and printed a success message.
2. The method was then "fixed" to a one-liner `stats = player_stats`, which
   rebinds a **parameter** and does nothing at all. The guard passed. The player
   was never written to.
3. Both sides were then commented out, so `has_method` returned `false` and
   nothing happened — while `save_game()` reported success and wrote a file.

Both methods exist and work today, fixed in `01bbb2b`. The contract is still
unenforced, so assert it in debug builds once it settles. See
[P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).

**A second rule came out of the same bug: copy, do not alias.** `SaveManager`
passes `current_save.player_stats` — a completely different object from the
`PlayerStats` the player holds. `populate_save_data()` therefore copies field by
field *into* the parameter (`target = player_stats.duplicate(true)` would rebind
a parameter and be discarded on return), and `load_from_save_data()`
`duplicate()`s rather than pointing at the save's object. See
[Save & stats → The save bridge](save-and-stats.md#3-the-save-bridge-is-duck-typed).

### `set_references` on enemy states — removed

The old `enemy_state_machine.gd` injected dependencies by duck type:

```gdscript
if child.has_method("set_references"):
    child.set_references(enemy, anim_player, ability_container)
```

The base class did not declare `set_references`, so a state that forgot to
implement it was skipped with no warning, then threw a null dereference the first
time it touched `enemy`. The enemy rewrite removed the whole pattern along with
the ability system; states now reach up instead:

```gdscript
func enter():
    enemy = get_parent().get_parent()
    player = get_tree().get_first_node_in_group("player")
```

**The lesson still applies to the pattern that replaced it:** neither approach is
enforced by the type system. `get_parent().get_parent()` hard-codes the state
machine's position in the tree, and fails at runtime rather than load time. If you
add a third kind of state, declare the contract on the base class as a no-op so a
missing implementation is visible in the type. See
[P28](known-problems.md#p28--the-set_references-convention-is-gone).

### Ownership goes one way

Related to the above, and worth stating on its own because the project has
slipped in both directions.

- **`InventoryManager` must not reach for the player.** It carries two dead
  `@onready` back-references — `player` and `player_stats` — that nothing reads.
  `player_stats` is captured once and never refreshed, so after a save load it
  points at the **discarded** object. The right shape already exists:
  `apply_equipment_bonuses(stats: PlayerStats)` takes the stats as an argument,
  and `Player` subscribes to `stats_changed`. The player owns its stats; the
  manager owns items. See
  [P45](known-problems.md#p45--inventorymanager-carries-two-dead-stale-onready-back-references).
- **`GameManager`'s two plain vars are the source of truth for run state**, not
  its `game_data` export. The bridge writes into the parameter it is handed. See
  [P46](known-problems.md#p46--gamemanagergame_data-is-an-unused-export).

### `InteractComponent`

```gdscript
func interact():
    var parent : Node3D = get_parent()
    parent.on_interact()
```

This contract has **no guard at all**. An interactable whose parent lacks
`on_interact()` throws at the moment of interaction, deep inside input handling,
with no indication of which interactable was at fault. That is arguably better
than the silent variants — it fails loudly — but be aware the failure point is
late.

**When adding a participant to a duck-typed contract**, keep the names exact and
consider asserting the contract in debug builds once it has settled.

## Renaming or removing a property on a shared node

`Player` is a singleton in practice: `GameManager` owns one instance and reuses
it across every room. Its properties are a de-facto public API consumed by the
state scripts, the save bridge, and the inspector.

**This has gone wrong three times on the same field.**

| Commit | Change | Consequence |
| --- | --- | --- |
| `8263076` | `player.speed` → `player.move_speed` | `player_dash.gd` left assigning to the dead `player.speed`; runtime error on every dash |
| `e123347` | `move_speed` deleted from `Player`, moved into `PlayerStats` as `base_move_speed` / `total_move_speed` | `player_dash.gd` not updated; the error landed **before** the state emitted its transition, so the player **softlocked** |
| `3aad97a` | `player_dash.gd` re-pointed at `player.player_stats` | now assigns to `total_move_speed`, a getter-only property — **silently ignored**, so the dash does nothing |

The dash is currently a silent no-op. See
[Player → PlayerDash](player.md#playerdash).

Note also that a field on a shared node is **not private just because it is
declared on one script**: `player_dash.gd` reaches for movement speed, the pause
menu triggers a save that reads the stats, and the interact handler increments
`base_max_health`.

**The rules that follow:**

1. `grep` for the old name across `Scripts/` **and** `Resources/` **and** the
   scene files before you commit a rename.
2. Re-run the affected state machine **by hand**. The headless boot checks will
   not catch it — see
   [Verifying the project](getting-started.md#verifying-the-project-still-loads).
3. Do not write to another node's or a resource's data from a state. `PlayerStats`
   exposes `total_*` as read-only for a reason: it gives temporary modifiers
   (a dash, a buff) somewhere to live that is *not* a saved field. The dash needs
   a multiplier field, not a stat write.

4. **A capacity constant is not a capacity unless every write path enforces it.**
   `InventoryManager.max_storage_slots` is respected by `_unequip_to_storage()` but
   bypassed by `add_item()` and by `equip_item()`'s displacement path, both of
   which `append()`. A GUI that iterates `storage` will render twenty empty slots
   before the first real item. See
   [P30a](known-problems.md#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing).

## Read-only properties fail silently

Distinct enough from the above to call out on its own.

`PlayerStats.total_*` are declared with a `get` and no `set`. Assigning to them is
**silently discarded** — no error, no warning, no log. Both spellings were
verified:

```gdscript
stats.total_move_speed = 999.0          # silently ignored
stats.set("total_move_speed", 999.0)    # silently ignored
print(stats.total_move_speed)           # 10.0
```

This is much worse than a crash. A crash at least tells you where to look. The
dash's `stats.total_move_speed = dash_speed` has been running in a released
build, silently doing nothing.

**When something appears to have no effect, check whether you are writing to a
getter-only property first.**

The mirror image of this trap: `Array` type annotations. Passing
`Dictionary.values()` (an untyped `Array`) to a parameter declared
`Array[EquipmentData]` is a **hard error**, not a coercion:

```
SCRIPT ERROR: Invalid type in function 'update_equipment_bonuses' in base
'Resource (PlayerStats)'. The array of argument 1 (Array) does not have the same
element type as the expected typed array argument.
```

GDScript does not narrow untyped arrays at call boundaries even when every element
is the right type. `InventoryManager.get_equipped_items()` exists to build the
typed array properly — do not bypass it. See
[Finishing the inventory → the wiring](inventory.md#the-wiring-to-stats).

## Case-sensitive paths

Godot resource paths are case-sensitive on Linux and case-insensitive on
Windows/macOS.

`Assets/Slime/textures/` and `Assets/Slime/Textures/` are two different folders on
disk, collide on other platforms, and ship with **duplicate import UIDs**:

```
WARNING: editor_file_system/editor_file_system.cpp - UID duplicate detected between
  res://Assets/Slime/textures/Slime_Green.png and res://Assets/Slime/Textures/Slime_Green.png
```

The lowercase folder holds a three-file subset of the capitalised one, and all
three files are byte-identical copies carrying the **same `uid://`** as their
twins — which is what produces the warning. The capitalised folder is the real one
(seven textures plus `Slime.psd`). Nothing references the lowercase folder: no
scene, resource or import file in `Scenes/`, `Resources/` or `Scripts/` mentions
it. It is safe to delete:

```bash
git rm -r Assets/Slime/textures
```

## Resource identity and `.uid`

Every `.gd` file in `Scripts/` has a matching `.gd.uid`. Those files are what let
Godot keep track of a script across renames — which is why the `SaveGame.gd` →
`save_game.gd` rename and the `player_data.gd` → `player_stats.gd` rename both
survived without breaking any resource reference. **Do not delete `.uid` files.**

If the editor starts erroring about missing resources after a move or rename,
delete `.godot/` and re-import — stale UIDs are the usual cause.

Two unrelated leftover references are currently carried by files that do not need
them, and both are harmless but confusing when reading a save file:

- `Resources/Characters/Player/average_skeleton.tres` has an `ext_resource` to
  `equipment_data.gd` that it never uses.
- Every save file lists `equipment_data.gd` as an `ext_resource` even when no
  `EquipmentData` is present, because Godot writes the script dependency for the
  class rather than per instance.

### Stray scene files

Editor scratch files sometimes get committed alongside the real scene. There is
currently one:

```
Scenes/Characters/Enemies/Slime.tscn1858409884.tmp
```

A stale pre-rename copy of `Slime.tscn` that references two paths which do not
exist (`Scenes/Characters/Enemies/enemy_idle.gd` and a `enemy_fight.gd` that
never existed). Nothing loads it, so it is harmless at runtime — but it
duplicates a real scene and will mislead the next person grepping for the enemy
setup. See
[P42](known-problems.md#p42--a-committed-editor-temp-file).

## Empty directories

`Scripts/Levels/`, `state/` and `Scenes/Utility/StateMachines/` are all empty.
Git does not track empty directories, so they will not exist on a fresh clone.
They are safe to delete.

## Code that came from elsewhere

Not all of this code was written for this project, which explains a few
inconsistencies:

- The player controller and both state machines were adapted from a previous
  project referred to as "TOTE".
- `Scripts/Utility/debug_ui.gd` carries a header comment noting it came from an AI
  assistant and is unrelated to the game.
- `addons/phantom_camera/` contains **example scenes** referencing a
  `player_character_body_2d_4.3.gd` that is not in the repo. Third-party sample
  content; not loaded by this game.
- The shopkeeper's dialogue is six placeholder lines.

These are the places where style diverges from the rest of the codebase. Treat them
as foreign code when refactoring.
