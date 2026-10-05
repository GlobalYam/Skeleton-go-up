# Conventions & gotchas

Patterns this project relies on, and the mistakes it has actually made. Each
"gotcha" section describes something that broke or nearly broke here.

---

## Never create a scene dependency cycle

This is the most dangerous mistake available in this project, and it has broken the
whole project once. Godot's text resource loader cannot resolve a cycle; the second
file to be parsed fails with:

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
`@export var main_menu: PackedScene` pointing back at the main menu, which loads the
game manager, which contains the player. The fix was to reference it by path at
runtime instead:

```gdscript
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

func _on_quit_button_pressed() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

`load()` / `change_scene_to_file()` at runtime cannot form a cycle — nothing is
being parsed at that point.

### The legal directions

Keep `@export var x: PackedScene` only when the target genuinely sits *below* the
referencing node:

| Reference | Legal? | Why |
| --- | --- | --- |
| `MainMenu` → `GameManager` | ✅ | one direction only |
| `GameManager` → `hub.tscn`, `skellington.tscn` | ✅ | children of the world root |
| `GameUI` → `PauseMenu` | ✅ | pause menu sits under the HUD |
| `BaseRoom` → `Door3D` | ✅ | `Door3D` references nothing back up |
| `weapon_component.gd` → `Attack.tscn` | ✅ | a `preload` of a leaf scene |
| `PauseMenu` → `main_menu.tscn` | ❌ | **this is the one that broke** — use the path constant |

### Checking for a cycle

No tooling required. If you can draw a path from the new target back to the
referencing scene through `ext_resource` entries and instanced nodes, you will get
`Parse Error: Busy`.

One easy trap to spot for: **an `@export`ed `PackedScene` on a node that lives
*inside* the scene you would point it at.** `HealthComponent` on the player is
fine. A `PlayerStats` asset on the player that referenced the player scene would not
be.

---

## Pausing

- Anything that must keep working while `get_tree().paused == true` needs
  `process_mode = PROCESS_MODE_ALWAYS` (3) or `WHEN_PAUSED` (2). A paused
  SceneTree stops input and processing on nodes that inherit pause, so an
  un-annotated pause menu is unusable — every button is dead the moment it opens.
  `PauseMenu` correctly sets `PROCESS_MODE_ALWAYS`.
- A full-screen overlay should start `visible = false` **and** hide itself in
  `_ready`. Doing both is belt and braces; doing only the second leaves a frame
  where the overlay is visible on boot. `pause_menu.tscn` relies on its instancer
  (`game_ui.tscn` sets `visible = false` on the instance), which works but is
  fragile — see
  [P44](known-problems.md#p44--pause_menutscn-relies-on-its-instancer-to-start-hidden).
- **A debug overlay that is meant to be off should start off.** `DebugUI` starts
  visible, so `if DebugUI.visible:` is `true` on the first frame of a release build —
  and it guards two debug behaviours that ship. A toggle bound to a key does not
  substitute for `visible = false` in the scene file. See
  [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).
- The inverse-condition form (`if visible: pause() else: unpause()`) gets this wrong
  as soon as the node is visible by default. `PauseMenu` uses explicit `pause()` /
  `resume()`, which is the safer shape.
- **Unpause before `change_scene_to_*`**, or the incoming scene's `_ready` tweens and
  animations start frozen. `PauseMenu` does this on both quit paths.
- **`GameManager._process` is not paused**, so `accumulated_play_time` counts time
  spent sitting in the pause menu. If that is wrong, set
  `process_mode = PROCESS_MODE_PAUSABLE` on the node.

---

## Cross-references between classes

- **`class_name` gives a global type. An autoload node name gives a global value.**
  Neither resolves inside a `--script` harness, because `--script` replaces the main
  loop. A throwaway test script touching `SaveManager` will report
  `Identifier not found`, and any script that `load()`s one that does will fail to
  compile entirely. Drive a real scene to test runtime behaviour.
- `DebugUI` and `RunManager` are **autoload node names, not `class_name` classes**.
  `SaveManager` and `SettingsManager` are also bare names with no `class_name` —
  referring to `save_manager.gd`'s class by name will not work.
- **Script files are snake_case and the filename matches the `class_name`**
  (`save_game.gd` → `SaveGame`, `enemy_base.gd` → `Enemy`). This holds for every
  script in `Scripts/`. The exceptions are deliberate: autoload scripts, whose node
  name is their identity (`save_manager.gd` → `SaveManager`), and
  `settings_manager.gd` → `SettingsManager`.
- **`RoomType` lives on `RoomData`, not on `RunManager`.** It used to be declared as
  two separate enums in `room_data.gd` and `run_manager.gd`; the duplicate was
  removed and `run_manager.gd` now references `RoomData.RoomType` throughout.
  `room_data.gd` is the single source of truth. Adding an enum value there means
  checking every `_get_rooms_by_type()` caller — and remembering that the generator
  has no code path that requests `HUB`.
- **`@export` does not mean "saved".** It only affects serialisation if the object
  itself reaches a `ResourceSaver`. `InventoryManager.storage` and `.equipment` are
  `@export`ed, but the manager is a `Node` and never reaches one, so neither is in
  any save file. The only carrier on the save path is `PlayerStats.inventory`. See
  [P17](known-problems.md#p17--equipment-is-not-saved).

---

## Duck-typed contracts fail silently

Three places in this project look up behaviour by name rather than by type, and all
three have the same weakness.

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
   failed, loading silently did nothing, and `load_game()` still returned `true` and
   printed a success message.
2. The method was then "fixed" to a one-liner `stats = player_stats`, which rebinds
   a **parameter** and does nothing at all. The guard passed. The player was never
   written to.
3. Both sides were then commented out, so `has_method` returned `false` and nothing
   happened — while `save_game()` reported success and wrote a file.

Both methods exist and work today, fixed in `01bbb2b`. The contract is still
unenforced, so assert it in debug builds once it settles. See
[P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).

**A second rule came out of the same bug: copy, do not alias.** `SaveManager` passes
`current_save.player_stats` — a completely different object from the `PlayerStats`
the player holds. `populate_save_data()` therefore copies field by field *into* the
parameter (`target = player_stats.duplicate(true)` would rebind a parameter and be
discarded on return), and `load_from_save_data()` `duplicate()`s rather than
pointing at the save's object. See
[Save & stats → The save bridge](save-and-stats.md#3-the-save-bridge-is-duck-typed).

### `HealthComponent.find_on()` — duck typing in the hot path

```gdscript
static func find_on(character: Node) -> HealthComponent:
    for child in character.get_children():
        if child is HealthComponent:
            return child
    return null
```

This is a **silent** contract: an enemy whose `HealthComponent` is nested one level
deeper is simply invisible to every attack, with no warning. It works today because
both users put the component at the root. If you nest it, add a `push_warning` on
the miss. See [Combat → `find_on()`](combat.md#find_on-only-looks-at-direct-children).

### `InteractComponent`

```gdscript
func interact():
    var parent : Node3D = get_parent()
    parent.on_interact()
```

This contract has **no guard at all**. An interactable whose parent lacks
`on_interact()` throws at the moment of interaction, deep inside input handling,
with no indication of which interactable was at fault. That is arguably better than
the silent variants — it fails loudly — but the failure point is late.

**When adding a participant to a duck-typed contract**, keep the names exact and
consider declaring the method on a base class as a no-op so a missing implementation
shows up in the type.

### `set_references` on enemy states — removed

The old `enemy_state_machine.gd` injected dependencies by duck type:

```gdscript
if child.has_method("set_references"):
    child.set_references(enemy, anim_player, ability_container)
```

The base class did not declare `set_references`, so a state that forgot to implement
it was skipped with no warning, then threw a null dereference the first time it
touched `enemy`. The enemy rewrite removed the whole pattern along with the ability
system; states now reach up instead — **inconsistently**:

| State | Reach-up |
| --- | --- |
| `EnemyIdle.enter()` | `get_parent().enemy` |
| `EnemyAttack.enter()` | `get_parent().enemy` |
| `EnemyCombat.enter()` | `get_parent().get_parent()` |

**The lesson still applies to the pattern that replaced it:** neither approach is
enforced by the type system, and the three states do not even agree with each
other. If you add a fourth kind of state, declare the contract on the base class as a
no-op. See
[P28](known-problems.md#p28--the-set_references-convention-is-gone).

### Ownership goes one way

Related to the above, and worth stating on its own because the project has slipped
in both directions.

- **`InventoryManager` must not reach for the player.** It carries two dead
  `@onready` back-references — `player` and `player_stats` — that nothing reads, and
  that make it crash when instantiated outside a player context. `player_stats` is
  captured once and never refreshed, so after a save load it points at the
  **discarded** object. The right shape already exists:
  `apply_equipment_bonuses(stats: PlayerStats)` takes the stats as an argument, and
  `Player` subscribes to `stats_changed`. The player owns its stats; the manager owns
  items. See
  [P45](known-problems.md#p45--inventorymanager-carries-two-dead-stale-onready-back-references).
- **`GameManager`'s plain vars are the source of truth for run state**, not its
  `game_data` export. The bridge writes into the parameter it is handed. See
  [P46](known-problems.md#p46--gamemanagergame_data-is-an-unused-export).
- **`Attack.source` is `get_owner()`.** That works only because `WeaponComponent` is
  a child of the wielder inside an instanced scene. Move the component to a
  different owner and `source` becomes `null`.

---

## Renaming or removing a property on a shared node

`Player` is a singleton in practice: `GameManager` owns one instance and reuses it
across every room. Its properties are a de-facto public API consumed by the state
scripts, the save bridge, and the inspector.

**This has gone wrong four times on the same field.**

| Commit | Change | Consequence |
| --- | --- | --- |
| `8263076` | `player.speed` → `player.move_speed` | `player_dash.gd` left assigning to the dead `player.speed`; runtime error on every dash |
| `e123347` | `move_speed` deleted from `Player`, moved into `PlayerStats` as `base_move_speed` / `total_move_speed` | `player_dash.gd` not updated; the error landed **before** the state emitted its transition, so the player **softlocked** |
| `3aad97a` | `player_dash.gd` re-pointed at `player.player_stats` | now assigns to `total_move_speed`, a getter-only property — **silently ignored**, so the dash does nothing |
| `bd0575e` | dash writes `bonus_move_speed` instead | **fixed** |

The recurring cause is writing to shared state from a state. See
[Conventions → Read-only properties](#read-only-properties-fail-silently) and
[Player → PlayerDash](player.md#playerdash).

Note also that a field on a shared node is **not private just because it is declared
on one script**: `player_dash.gd` reaches for movement speed, the pause menu
triggers a save that reads the stats, and the interact handler increments
`base_max_health`.

**The rules that follow:**

1. `grep` for the old name across `Scripts/` **and** `Resources/` **and** the scene
   files before you commit a rename.
2. Re-run the affected state machine **by hand**. The headless boot checks will not
   catch it — see
   [Verifying the project](getting-started.md#verifying-the-project-still-loads).
3. Do not write to another node's or a resource's data from a state. `PlayerStats`
   exposes `total_*` as read-only and `bonus_*` as the non-saved layer precisely so
   there is a safe place for a temporary modifier. `base_*` is the saved layer — a
   dash that wrote there would permanently upgrade the character on every dash.
4. **A capacity constant is not a capacity unless every write path enforces it.**
   That is how `max_storage_slots` was unenforced for several commits: one function
   respected it and two others bypassed it. Every function that writes to `storage`
   must check capacity *before* it mutates anything. See
   [P51](known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item).
5. **Mutate last, validate first.** The current `equip_item()` erases the incoming
   item from storage and *then* tries to store the displaced one. Every failure path
   after a mutation has to be a rollback.

---

## Read-only properties fail silently

Distinct enough from the above to call out on its own.

`PlayerStats.total_*` are declared with a `get` and no `set`. Assigning to them is
**silently discarded** — no error, no warning, no log. Both spellings were verified:

```gdscript
stats.total_attack = 999.0          # silently ignored
stats.set("total_attack", 999.0)    # silently ignored
print(stats.total_attack)           # unchanged
```

This is much worse than a crash. A crash at least tells you where to look. The
dash's `stats.total_move_speed = dash_speed` ran for several commits in a released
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
is the right type. `InventoryManager.get_equipped_items()` exists to build the typed
array properly — do not bypass it. See
[Finishing the inventory → the wiring](inventory.md#the-wiring-to-stats).

**Know which of your traps is loud and which is silent.** Read-only properties and
absent duck-typed methods are silent. Type mismatches and missing node paths are
loud. Debug a silent one by adding a print, not by reading the traceback.

---

## Input is a place where the engine will not tell you

Three separate input defects live in this project, and **none of them produces an
error**:

1. **The `attack` action is bound to `"device":16`** while every other action uses
   `"device":-1`. Real keyboard events arrive on device `0`, so the action can never
   fire. Nothing is logged; the whole combat layer is simply unreachable. See
   [P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device).
2. **`Input.is_action_just_pressed()` inside `_unhandled_input`** is a query about
   the *current* input state, not about the event you were handed, so it re-fires on
   any unhandled event — mouse motion included. Use `event.is_action_pressed(...)`.
   See
   [P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).
3. **`body_entered` fires once per entry.** A door with a 0.5 s activation delay
   ignores entries during that window and never retries, because the body never
   re-enters the area. See
   [P50](known-problems.md#p50--the-door-activation-delay-permanently-strands-a-door-you-are-already-inside).

**Always check a new input action's `device` field, and never rely on a one-shot
signal firing for something that may already be overlapping.**

---

## Case-sensitive paths

Godot resource paths are case-sensitive on Linux and case-insensitive on
Windows/macOS.

The `Assets/Slime/` folder that used to hold the duplicated `textures/` and
`Textures/` directories **no longer exists** — the enemy art was deleted along with
the scene that used it, so that collision is resolved by deletion.

What remains worth knowing:

- `Assets/PSX cans/` has a **space** in the directory name and is nested one level
  deep (`Assets/PSX cans/Assets/…`). Any path you build by string concatenation has
  to be exact. It is currently unreferenced.
- `Assets/KayKit Weapons/` and `Assets/Easter eggs/` also contain spaces, and both
  *are* referenced from scenes and resources. So spaces in paths are normal here —
  just do not retype them by hand.
- `scenes/`, `assets/`, `Scripts/Characters/enemies/` — all wrong. Godot will not
  tell you on Windows; it will fail on the next Linux or CI machine.

---

## Resource identity and `.uid`

Every `.gd` file in `Scripts/` has a matching `.gd.uid`. Those files are what let
Godot keep track of a script across renames — which is why the `SaveGame.gd` →
`save_game.gd` rename and the `player_data.gd` → `player_stats.gd` rename both
survived without breaking any resource reference. **Do not delete `.uid` files.**

If the editor starts erroring about missing resources after a move or rename, delete
`.godot/` and re-import — stale UIDs are the usual cause.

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

A stale pre-rename copy of `Slime.tscn` that references two paths which do not exist
(`Scenes/Characters/Enemies/enemy_idle.gd` and an `enemy_fight.gd` that never
existed). Nothing loads it, so it is harmless at runtime — but it duplicates a real
scene and will mislead the next person grepping for the enemy setup. See
[P42](known-problems.md#p42--a-committed-editor-temp-file).

---

## Empty directories

`Scripts/Levels/`, `state/` and `Scenes/Utility/StateMachines/` are all empty. Git
does not track empty directories, so they will not exist on a fresh clone. They are
safe to delete.

`SkeletonGoUp.txt` in the repo root holds the author's own note about the
room-generation depth bug. It is gitignored, which means that finding is not recorded
anywhere except [Run generation](run-generation.md) and
[P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry).

---

## Code that came from elsewhere

Not all of this code was written for this project, which explains a few
inconsistencies:

- The player controller and both state machines were adapted from a previous project
  referred to as "TOTE". The state machines' lack of error handling and the
  inconsistent reach-up in the enemy states both come from there.
- `Scripts/Utility/debug_ui.gd` carries a header comment noting it came from an AI
  assistant and is unrelated to the game.
- `addons/phantom_camera/` contains **example scenes** referencing a
  `player_character_body_2d_4.3.gd` that is not in the repo. Third-party sample
  content; not loaded by this game.
- The shopkeeper's dialogue is six placeholder lines.
- The combat layer (`4107b10`) is noticeably better-commented than the rest of the
  codebase — it uses `##` docstrings and explains *why*. Match it if you extend it.

These are the places where style diverges from the rest of the codebase. Treat them
as foreign code when refactoring.

---

## Things that are not conventions but will still bite you

- **`@onready` runs on `_enter_tree`, not `_ready`.** That is why
  `InventoryManager`'s two back-references crash the moment the node enters a tree
  without a player, even though the script's own `_ready()` never uses them.
- **`Node._ready()` fires children-first.** `InventoryManager` and `GameUI` are
  children of `Player`, so their `_ready()` runs *before* `Player._ready()`. That is
  why `Player._ready()` can safely `connect()` to `inventory.stats_changed`.
- **`queue_free()` is deferred; `add_child()` is immediate.** Every frame after a
  room change, both the outgoing and the incoming room exist under
  `LevelContainer`. If two changes land in one frame, the first room is created and
  destroyed without ever being drawn. See
  [P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry).
- **`duplicate(true)` on a `Resource` copies exported properties only.** Plain script
  variables like `bonus_*` and `HealthComponent.current_health` do not survive. See
  [Save & stats](save-and-stats.md#three-type-traps).
- **A `Resource` shared between two node instances is one object.** Loading
  `devroom.tscn` next to `game_manager.tscn` gives you two players sharing one
  `PlayerStats`, and after a save load the scene's exported reference and the live
  one are different objects with nothing recording the split.
- **`get_tree().current_scene` is the scene that was loaded last.** `Weapon.attack()`
  adds `Attack` nodes there, not to the wielder — deliberate, so the attack does not
  inherit the player's motion, but it means an in-flight attack is freed by a scene
  change rather than by the player dying.