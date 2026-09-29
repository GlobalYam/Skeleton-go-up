# Player Stats & Save System

Reference for the player-stat block and the save/load layer introduced on branch
`SaveLoad-and-PlayerStats` (merged as PR #5, `8553aa0`) and **reworked in
progress on branch `Inventory`**.

**Read this before changing any of it.** The headline: the stat model has just
been rewritten from a flat list into a **base + bonus → total** design, and the
rewrite is **half-finished**. The save file format has changed with it
(`PlayerData` → `PlayerStats`, and its fields are now `base_*`), so **any save
written by the previous version will not load correctly** and there is no
version gate to catch it.

The wiring also has several breaks that silently no-op, and the call sites are
almost entirely absent: there is no save/load UI, and the player force-loads a
hardcoded slot on every spawn. Everything that does not work is listed in
[Known problems](#5-known-problems); nothing here is a suggestion, it is all
verified against the current source.

---

## 1. What the system is made of

| File | Class | Extends | Role |
| --- | --- | --- | --- |
| `Scripts/Resources/save_game.gd` | `SaveGame` | `Resource` | The root object written to disk. Wraps the two blocks below. |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | `Resource` | The player's stats: base values, equipment bonuses, and computed totals. |
| `Scripts/Resources/game_data.gd` | `GameData` | `Resource` | Lifetime, cross-run statistics. |
| `Scripts/Managers/save_manager.gd` | *(none — autoload `SaveManager`)* | `Node` | Reads/writes `SaveGame` to `user://`. |
| `Scripts/Managers/settings_manager.gd` | *(none — autoload `SettingsManager`)* | `Node` | `ConfigFile` at `user://settings.cfg`. **Inert.** |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | `Node` | Equipment slots and backpack. **Not an autoload and never instantiated.** |

> `SaveGame.gd` was renamed to `save_game.gd` to match the project's snake_case
> convention, and `player_data.gd` became `player_stats.gd` when its fields were
> prefixed with `base_`. Both are **uncommitted on `Inventory`**. If your
> working tree still shows `PlayerData`, you are on `main`.

### The save file format changed — existing saves are now incompatible

This is the single most important thing to know before touching this system.

| | Old (on `main`) | New (on `Inventory`) |
| --- | --- | --- |
| Class | `PlayerData` | `PlayerStats` |
| Field names | `max_health`, `move_speed`, `damage`, … | `base_max_health`, `base_move_speed`, `base_attack`, … |
| Attack stat | `damage` | `base_attack` |
| Health/stamina | `health`, `max_health`, `stamina`, `max_stamina` | `base_max_health` only (no stamina at all) |
| Inventory type | `Array[String]` | `Array[EquipmentData]` |
| Extra | — | `base_attack_speed`, `base_attack_size`, `base_iframes`, `current_health` |

`SaveGame.version` is **still `1`** and is **still never validated** (see
[P7](#p7--version-is-never-validated)), so Godot will happily load an old-format
file into the new class: the resource parses, `SaveGame` type-checks, every field
silently falls back to its default, and `load_game()` reports success. A player
who quits on `main` and launches `Inventory` loses their stats with no warning.

`Scripts/Resources/room_data.gd` (`RoomData`) also lives in this folder — it
was moved here from `Scripts/Utility/Generation/` so that every serialisable
`Resource` sits together. All six `Resources/Rooms/*.tres` and
`Scenes/Managers/run_manager.tscn` were repointed at the new path, and the
script's `.uid` was preserved, so no resource lost its identity.

The folder now also holds an **unrelated, unwired** inventory/equipment layer —
`item_data.gd`, `equipment_data.gd` and `equipment_slot.gd`. These are not part
of the save system as it stands and are documented as
[P13](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code).

### Autoload registration

```ini
# project.godot
[autoload]
SaveManager="*uid://dw5r1fqq7cjwu"      # res://Scripts/Managers/save_manager.gd
SettingsManager="*uid://sxfbn1t12yn1"   # res://Scripts/Managers/settings_manager.gd
```

Note these are **script** autoloads — they point straight at a `.gd` and have no
backing `.tscn`, unlike `RunManager` which is a scene autoload. That is valid:
the script must simply `extends Node`. The node is named after the autoload
key, so inside any script you refer to the singleton by the bare name
`SaveManager` / `SettingsManager`.

### The object graph

```
SaveGame                       <- what actually hits the disk
├── version: int = 1           <- written, never read
├── player_stats: PlayerStats  <- populated by the Player node
│   ├── base_*                 (9 exported values - see below)
│   ├── bonus_*                (9 runtime values, recomputed from equipment)
│   ├── total_*                (9 computed getters, base + bonus)
│   ├── current_health: float  (runtime only, not exported)
│   └── inventory: Array[EquipmentData]
└── game_data: GameData        <- populated by the GameManager node - never, in practice
    ├── play_time: float
    ├── runs_beaten: int
    └── killed_enemies: Dictionary
```

`SaveGame` pre-instantiates both sub-resources (`= PlayerStats.new()` /
`= GameData.new()`), so the manager can write into them without any null checks.
This is a plain object graph, not a singleton-per-type pattern - there is
exactly one `SaveGame` instance alive at a time, held by `SaveManager`.

---

## 1a. How player stats actually work

This section explains the current design end to end. The important thing to
internalise is that **there are three separate numbers for every stat**, and only
one of them is reachable from gameplay right now.

### The three-layer model: base -> bonus -> total

`PlayerStats` (`Scripts/Resources/player_stats.gd`) is built around the idea that
a stat is the sum of what the character *is* and what they are *wearing*.

For each of nine stats there are three fields:

| Layer | Kind | Set by | Exported to the inspector? | Saved? |
| --- | --- | --- | --- | --- |
| `base_*` | the character's own value | designer, or loaded from a save | yes | yes |
| `bonus_*` | what equipment adds | `update_equipment_bonuses()` | no | no |
| `total_*` | `base_* + bonus_*` | a computed getter | no | no |

The nine stats are: `max_health`, `move_speed`, `attack`, `attack_speed`,
`attack_size`, `defence`, `crit_chance`, `crit_multi`, `iframes`.

```gdscript
# base_*  - exported, persisted, and the "true" character value
@export var base_max_health: float = 10.0
@export var base_move_speed: float = 10.0
@export var base_attack: float = 1.0
@export var base_attack_speed: float = 10.0
@export var base_attack_size: float = 1.0
@export var base_defence: float = 1.0
@export var base_crit_chance: float = 10.0
@export var base_crit_multi: float = 1.5
@export var base_iframes: int = 10

# bonus_* - plain vars, never exported, never saved
var bonus_max_health: float = 0.0
# ... one per stat, all 0.0

# total_* - read-only computed properties
var total_max_health: float:
    get: return base_max_health + bonus_max_health
# ... one per stat
```

**Why `total_*` is a getter rather than a stored value:** it can never fall out
of sync. Because it is recomputed on every access, changing `base_*` or calling
`update_equipment_bonuses()` is immediately reflected everywhere - there is no
"recalculate" step to forget. Note that `total_iframes` is typed `float` while
`base_iframes` and `bonus_iframes` are `int`; it works, but the sum of two ints
becoming a float is a loose edge.

### How bonuses are computed

`update_equipment_bonuses(equipped_items: Array[EquipmentData])` is the only
thing that writes the `bonus_*` fields. It **zeroes all nine first**, then loops
the equipped items and adds each one's contribution:

```gdscript
func update_equipment_bonuses(equipped_items: Array[EquipmentData]) -> void:
    bonus_max_health = 0.0
    # ... all nine reset to 0.0

    for item in equipped_items:
        if item:
            bonus_max_health += item.bonus_max_health
            bonus_move_speed += item.bonus_move_speed
            # ... etc
```

The full-reset-then-accumulate pattern means this is safe to call repeatedly with
a different list - it is **idempotent**, not additive-on-top-of-previous-state.
That matters because equipping is an action that happens repeatedly; if the
function only added, bonuses would grow every time the player touched a piece of
equipment.

**This function currently cannot run.** It reads nine `bonus_*` fields off
`EquipmentData`, but `EquipmentData` only declares seven, and **four of the nine
names do not exist**:

| Read by `PlayerStats` | Declared on `EquipmentData`? |
| --- | --- |
| `bonus_attack`, `bonus_crit_chance`, `bonus_crit_multi`, `bonus_defence`, `bonus_move_speed` | match |
| `bonus_max_health` | no - it is called `bonus_health` |
| `bonus_attack_speed` | no - absent |
| `bonus_attack_size` | no - absent |
| `bonus_iframes` | no - absent |

Calling `update_equipment_bonuses()` with any item in the list throws on the first
item, because reading a non-existent property on a `Resource` is a hard runtime
error. It survives the headless boot check only because nothing calls it. See
[P13](../README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code).

### Where the stats live at runtime: not on the player

A subtlety worth being explicit about: **the `Player` node does not read from
`PlayerStats` at all.** It keeps its own plain copies:

```gdscript
# Scripts/Characters/Player/player_script.gd
@export var max_health: float = 10.0
@export var move_speed: float = 10.0
@export var attack: float = 1.0
# ...
```

`PlayerStats` is used purely as a **serialisation format** - a bag of fields that
knows how to be written to and read from disk. The two are kept in sync only by
the two hand-written bridge methods (section 1b). So the data flow is:

```
Player's own fields  --populate_save_data()-->  PlayerStats  -->  user://save_slot_N.tres
        ^                                                              |
        +-------------- load_from_save_data() <----------------------+
```

The `total_*` layer, the `bonus_*` layer and the equipment system all sit on the
`PlayerStats` side of that bridge. **The `Player` never sees them**, so equipping
a sword today would change `PlayerStats.total_attack` and nothing else - the
player would not actually hit harder. This is the gap to be aware of when
planning the equipment feature.

### The one stat that is actually used

Grepping the whole project for reads of the player's stat fields:

- `move_speed` - **the only one.** `player_dash.gd` reads and writes it (dash
  boost), and `get_input()` uses it to scale velocity.

Everything else - `health`, `max_health`, `stamina`, `max_stamina`, `attack`,
`attack_speed`, `defence`, `crit_chance`, `crit_multi` - is declared, saved,
loaded, and then read by nothing. There is no health system, no stamina drain
(the dash is free), no damage application, and no crit rolls anywhere in the
project.

The one exception is a bug: `max_health` is *written* by the interact handler
(see [P14](../README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler)).

### Stat naming changed mid-refactor

The refactor renamed the attack stat from `damage` to `attack`, and cut the old
`health`/`max_health`/`stamina`/`max_stamina` group down to just `base_max_health`.
**`PlayerStats` now has no stamina fields at all**, so stamina is a
`Player`-only concept that cannot be saved. If stamina is meant to survive a
reload, it needs `base_stamina` / `total_stamina` added to `PlayerStats` and both
bridge methods updated.

`base_attack_speed`, `base_attack_size` and `base_iframes` are new concepts with
no counterpart on the `Player` node or in `EquipmentData` - they were added to
the data model ahead of the gameplay that will use them.

---

## 1b. The save bridge, method by method

The bridge is **duck-typed**: `SaveManager` finds nodes by group and probes for
methods by exact string name. Both methods must exist on the node, or the block
is skipped silently.

### `Player.populate_save_data(data: PlayerStats)`

Copies the player's live fields **into** the resource, into the `base_*` slots:

| Player field | to | `PlayerStats` field |
| --- | --- | --- |
| `max_health` | -> | `base_max_health` |
| `move_speed` | -> | `base_move_speed` |
| `attack_speed` | -> | `base_attack_speed` |
| `attack` | -> | `base_attack` |
| `defence` | -> | `base_defence` |
| `crit_chance` | -> | `base_crit_chance` |
| `crit_multi` | -> | `base_crit_multi` |
| `inventory` | -> | `inventory` (via `.duplicate()`) |

It **does not save** `health`, `stamina`, or `max_stamina` - those three fields
exist on `Player` and are simply dropped. The player's current health is
therefore always lost, even mid-run.

### `Player.load_from_save_data(data: PlayerStats)`

The exact inverse, copying each `base_*` back onto the matching `Player` field.
Both method names are correct and symmetric now (this was
[P2](#p2--was-player-stats-never-restored-load_form_save_data-typo), fixed in
PR #5).

Note that neither method touches `bonus_*` or `total_*`. Bonuses are recomputed
at runtime by `update_equipment_bonuses()`, which is correct for a
"recompute from equipment" design - but it also means **equipped items are not
saved**. `inventory` holds the backpack `Array[EquipmentData]`; whatever
`InventoryManager.equipment` holds (the seven equipped slots) has no bridge at
all, so a load leaves the player unequipped.

---

## 2. Using it

### Saving

```gdscript
var ok := SaveManager.save_game(0)   # → user://save_slot_0.tres
```

`save_game(slot)` performs three steps:

1. Finds the player via `get_tree().get_first_node_in_group("player")` and, if
   that node has a `populate_save_data` method, calls it with
   `current_save.player_data`.
2. Finds the manager via `get_tree().get_first_node_in_group("game_manager")`
   and does the same for `current_save.game_data`.
3. `ResourceSaver.save(current_save, "user://save_slot_%d.tres" % slot)` and
   returns `true` on `OK`, otherwise `push_error`s and returns `false`.

Slots are just an `int` you choose; the file name is
`user://save_slot_<slot>.tres` and **is not validated** — pass `99` and you get
`save_slot_99.tres`, pass `-1` and you get `save_slot_-1.tres`.

### Loading

```gdscript
var ok := SaveManager.load_game(0)
```

1. `ResourceLoader.exists(path)` — if missing, `push_warning` and return `false`.
2. `ResourceLoader.load(path, "", CACHE_MODE_REPLACE)`. `CACHE_MODE_REPLACE` is
   deliberate: without it Godot hands back the *already-cached* resource and a
   second load of the same slot would silently return stale data.
3. If the result `is SaveGame`, it becomes `current_save`, and the same two
   `load_from_save_data` calls are made in reverse.
4. Otherwise it returns `false`. The working tree adds a
   `push_warning("Something failed")` here, but nothing names the path or the
   reason (see [P8](#p8--a-corrupt-save-fails-almost-silently)).

Both functions are safe to call when the player or manager is absent — they are
null-guarded and method-guarded — so calling `save_game` from the main menu
(before `GameManager` exists) writes a file with default `GameData` rather than
crashing. Note that step 1 of `save_game` will find no `"player"` node from the
main menu either, so the resulting `player_data` is the untouched default set.

### Where the files go

`user://` is per-project, per-machine, and **not** synced anywhere:

| Platform | Path |
| --- | --- |
| Linux | `~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_0.tres` |
| Windows | `%APPDATA%\Godot\app_userdata\NumbersGoUp\save_slot_0.tres` |
| macOS | `~/Library/Application Support/Godot/app_userdata/NumbersGoUp/save_slot_0.tres` |

Saves are stored as **text** resources (`.tres`), so they are human-readable and
diffable — handy for debugging, at the cost of larger files and no obfuscation.

### There is no UI for any of this

There is exactly **one** real call site, and it is not a UI affordance:

```gdscript
# Scripts/UI/pause_menu.gd
func _on_quit_button_pressed() -> void:
	SaveManager.save_game(1)
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

The **load** side is worse than having no UI — it happens without any user
action at all, from the player's `_ready()`:

```gdscript
# Scripts/Characters/Player/player_script.gd
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    SaveManager.load_game(1)
```

That hardcoded slot `1` is the same slot the pause menu writes to, so
save/load round-trips by coincidence rather than by design. There is no
"continue / new game" choice, no slot selector, and no way to start a fresh
save — see [P15](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).

Note the cycle rule in the
[README](../README.md#never-create-a-scene-dependency-cycle) before adding UI: a
menu that both *contains* the player and *points back* at the save file holder is
exactly how this project got into a `Parse Error: Busy` state before.

---

## 3. How to add a stat

A stat exists in **three** places and all three must agree. `PlayerData` is the
durable record, the `Player` node is the live one, and the two `*_save_data`
methods are the bridge.

1. **Add the field to `PlayerData`** (`Scripts/Resources/player_data.gd`):

   ```gdscript
   @export var luck: float = 1.0
   ```

2. **Mirror it on the player** (`Scripts/Characters/Player/player_script.gd`) with
   the same name and type. Use `@export` if designers should tune it per-scene;
   note the player is a *singleton in practice* — `GameManager` owns one instance
   and every room reuses it, so a per-room override is a trap.

   ```gdscript
   @export var luck: float = 1.0
   ```

3. **Copy it in both directions.** This is the step that is easy to forget, and
   forgetting it is silent — the value is simply never persisted:

   ```gdscript
   func populate_save_data(data: PlayerData) -> void:
       ...
       data.luck = luck

   func load_from_save_data(data: PlayerData) -> void:
       ...
       luck = data.luck
   ```

   Both method names are load-bearing: `SaveManager` looks them up by exact
   string with `has_method`, so a typo here fails silently. See
   [P2](#p2--was-player-stats-never-restored-load_form_save_data-typo) for what
   that looked like when it went wrong.

For `Array`/`Dictionary` fields, copy rather than alias — the existing code uses
`inventory.duplicate()` so the live object and the snapshot cannot diverge.

### Adding a lifetime stat

`GameData` works identically, except the bridge methods belong on
`GameManager`. They do not exist yet; to enable them, add to
`Scripts/Managers/game_manager.gd`:

```gdscript
func populate_save_data(data: GameData) -> void:
    data.runs_beaten += 1          # whatever the live source of truth is

func load_from_save_data(data: GameData) -> void:
    ...                            # mirror it back onto GameManager state
```

`SaveManager` already looks for exactly those two method names on the
`"game_manager"` group node, so nothing in the save layer needs to change — see
[P3](#p3--gamedata-is-never-populated-or-restored) for why this is currently a
no-op.

### Bumping the version

`SaveGame.version` is a `float` and is **written but never read** (see
[P7](#p7--version-is-never-validated)). Until validation exists, changing
`PlayerData`'s field set will mis-load old saves: renamed fields reset to their
defaults, removed fields are dropped, and new fields take defaults. There is no
migration step to hook into yet.

---

## 4. Settings (`SettingsManager`)

A separate, smaller system backed by `ConfigFile` rather than `Resource`:

```gdscript
const SETTINGS_PATH := "user://settings.cfg"

func _ready() -> void:
	load_settings()
```

Sections written are `audio/master_volume` and `graphics/fullscreen`. The file is
created on first run only, when `config.load()` fails and `load_settings()`
falls back to `save_settings()`.

**It does nothing.** `save_settings()` takes no parameters and unconditionally
writes hardcoded `0.8` and `true`; `load_settings()` reads both values into
locals and then stops at the comment `# Apply loaded values to AudioServer /
DisplayServer here`. Nothing is ever applied to the `AudioServer` or
`DisplayServer`, no menu button calls it, and the defaults it writes contradict
the defaults it reads (see [P5](#p5--settingsmanager-is-entirely-inert)).

Treat it as scaffolding: the file format and lifecycle are settled, the
behaviour is not.

---

## 5. Known problems

Ordered roughly by how likely you are to hit them. Items prefixed **FIXED** are
resolved in the working tree on branch `Inventory` but not yet committed.

### P1 — Was: dash broken by `player.speed` no longer existing

**Status: FIXED in the working tree, uncommitted.**

`player_script.gd` renamed its movement property from `speed` to `move_speed`
when the stat block was introduced, but `Scripts/Characters/Player/player_dash.gd`
was not updated. It still assigned to `player.speed` in three places:

| Line | Was | Now |
| --- | --- | --- |
| 14 | `normal_speed = player.speed` | `normal_speed = player.move_speed` |
| 15 | `player.speed = dash_speed` | `player.move_speed = dash_speed` |
| 25 | `player.speed = normal_speed` | `player.move_speed = normal_speed` |

`player` is declared `@onready var player: CharacterBody3D = $"../.."`, and
`Player` has no `speed` member. GDScript treats a write to an unknown property
as a **runtime script error**, not a warning, so pressing `Shift` threw
immediately on entering the dash state:

```
SCRIPT ERROR: Invalid assignment of property or key 'speed' with value of type
'float' on a base object of type 'CharacterBody3D (Player)'.
```

The dash never applied `dash_speed`, `normal_speed` was left null, and the error
repeated every physics frame until the state exited. Nothing in the headless
boot check catches this because it only triggers on input. All three references
are renamed in the working tree; anyone who checks out `main` still gets a
broken dash.

### P2 — Was: player stats never restored (`load_form_save_data` typo)

**Status: FIXED and committed** (`d4d2aec`, PR #5).

`save_manager.gd` guards its call with `player.has_method("load_from_save_data")`,
but the player defines:

```gdscript
func load_form_save_data(data: PlayerData) -> void:   # "form", not "from"
```

`has_method` therefore returned `false` and the whole `if` was skipped.
**Loading silently did nothing to the player** even though `load_game()` returned
`true` and printed `"Game loaded succefully from …"`. Saving was unaffected.

Renamed in `d4d2aec` (PR #5), so `PlayerData` now genuinely round-trips in both
directions. The naming asymmetry with `populate_save_data` is resolved with it.

The *mechanism* that hid this bug is still in place: every bridge call is
wrapped in a `has_method` guard, so any future typo reproduces the same silent
failure. See [P8](#p8--a-corrupt-save-fails-almost-silently).

### P3 — `GameData` is never populated or restored

**Still open.** `SaveManager` looks for `populate_save_data` /
`load_from_save_data` on the node in the `"game_manager"` group. The group **is**
on the `GameManager` scene root, so the lookup succeeds — but
`Scripts/Managers/game_manager.gd` defines neither method. Both `has_method`
checks fail and `GameData` stays at its defaults forever.

Consequently `play_time`, `runs_beaten`, and `killed_enemies` are pure
declarations. Nothing increments them, and a load overwrites nothing. This is
the largest remaining gap in the save layer, and it is what would make the
pause menu's Quit button meaningful across sessions.

### P4 — Run progress is not part of the save at all

**Still open** — a **design** gap rather than a wiring bug, so adding the two
methods from P3 will not fix it. `RunManager` holds the two variables that
define where you are in a run:

```gdscript
var current_depth: int = 1
var current_room: RoomData
```

Neither is in `GameData`, and `RunManager` has no save bridge. So a loaded save
restores your stats but **not your position in the dungeon**: `current_depth`
falls back to its initialiser of `1`, `current_room` is `null`, and
`LevelContainer` keeps whatever room the scene was instantiated with (the hub).
`RoomData` is not serialised either, so no room reference survives a restart.

This now has a visible symptom: the pause menu *does* save on Quit, so a player
who quits at depth 7 gets a valid save file that silently puts them back in the
hub at depth 1 with no explanation. Persisting this needs a room *identifier*
(path or key), not a `RoomData` resource reference, or you will bake absolute
`res://` paths into every save.

### P5 — `SettingsManager` is entirely inert

Described in [section 4](#4-settings-settingsmanager). In short: no call sites,
values read but discarded, and `save_settings()` overwrites with constants whose
values (0.8 / true) disagree with the fallbacks `load_settings()` assumes
(1.0 / false). Any future "apply on boot" code must therefore not trust the
file's contents, and the two default sets should be collapsed into one constant.

### P6 — `current_save` is one shared mutable instance

`var current_save: SaveGame = SaveGame.new()` is allocated once when the autoload
is constructed and is never replaced except by a successful load. Two
consequences:

- After `load_game(2)`, `current_save` **is** the resource loaded from disk. A
  later `save_game(1)` mutates that same object and writes it to slot 1. Fields
  the load left untouched therefore carry over between slots instead of
  resetting to defaults.
- There is no "new game" path. Nothing ever calls `SaveGame.new()` again, so
  `start_new_run()` does not reset the save object, and two runs in one session
  share accumulated state. This is now compounded by
  [P15](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready):
  the player re-reads the file on every spawn, so "loaded state" and "session
  state" are indistinguishable.

The usual fix is to allocate a fresh `SaveGame` at the start of `save_game()`
(or expose a `new_game()` helper) rather than reusing the member.

### P7 — `version` is never validated

`@export var version: int = 1` is written to every save and never read back.
`load_game()` does not compare it, so there is no migration hook and no
compatibility gate. The type has been corrected from `float = 0.1` to `int = 1`
(the float would never have sorted correctly), but nothing consumes the value
yet — so the version bump is currently decorative.

This matters more now that saves are actually being written: an existing
`save_slot_1.tres` from before the type change still deserialises into the
current class, and nothing checks whether it should.

### P8 — A corrupt save fails almost silently

`load_game()` used to end with a bare `return false`. If the file exists but does
not deserialize to a `SaveGame` — hand-edited, truncated, or from an incompatible
version — there is no `push_error`, no message, and nothing distinguishes that
from any other `false` return. A user staring at a menu that refuses to load
gets no diagnostic.

The working tree now adds `push_warning("Something failed")` before the return,
which is an improvement, but the message is generic and does not name the path or
say *why* the deserialise failed.

### P9 — The stats have no gameplay effect

Every field in `PlayerData` is declared on the player and faithfully copied in
and out, but **nothing in the project reads them**:

| Stat | Default | Current effect |
| --- | --- | --- |
| `health` / `max_health` | 10.0 | none — no health system exists. `max_health` is instead *incremented* by the interact handler (see P14) |
| `stamina` / `max_stamina` | 100.0 | none — no drain, and the dash does not cost stamina |
| `move_speed` | 10.0 | the only one wired up, via `get_input()` |
| `damage` | 1.0 | none — attacks do not damage |
| `defence` | 1.0 | none |
| `crit_chance` | 10.0 | none — no crit rolls exist |
| `crit_multi` | 1.5 | none |
| `inventory` | `[]` | none — and superseded by the unwired `InventoryManager.inventory` (see P13) |

Note also that `move_speed` dropped from the old `speed` default of **15** to
**10**, which is a real, unannounced behaviour change to how fast the player
walks.

### P10 — Stats are declared in two places and synced by hand

Every stat exists twice — once as an `@export` on the `Player` node, once as an
`@export` on `PlayerData` — with two hand-written methods keeping them aligned.
A stat added to one class and not the other is **silently dropped** on save or
load; nothing checks that the two lists match. `inventory` is inconsistent even
within this pattern: a plain `var` on the player, but `@export` on the data.

The new `EquipmentData.bonus_*` fields make this worse rather than better: they
are a **third** declaration of the same concepts (`bonus_attack` vs the player's
`damage`, `bonus_health` vs `health`, and so on), with no agreed mapping onto
either existing block.

### P11 — Was: `RoomType` duplicated

**Status: FIXED in the working tree, uncommitted.**

`Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`
each used to declare their own
`enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS }`. They were separate
enums, not one shared declaration, so nothing kept them in sync.

`run_manager.gd` now references `RoomData.RoomType` throughout — including the
return type of `_roll_weighted_type()` and the parameter of
`_get_rooms_by_type()` — and its own copy of the enum has been deleted.
`room_data.gd` is now the single source of truth. **Uncommitted.**

### P12 — Was: `SaveGame.gd` broke the file-naming convention

**Status: FIXED in the working tree, uncommitted.**

Every other script in the project is snake_case (`save_manager.gd`,
`room_data.gd`, `player_data.gd`). This one was `SaveGame.gd`. Godot resolved
the `class_name` correctly and nothing broke, but it was the only PascalCase
script in `Scripts/` and it broke the class-name/filename pairing used
everywhere else.

Renamed to `save_game.gd` in the working tree. **Uncommitted, and the rename is
split across the index**: `SaveGame.gd` currently shows as *deleted* while
`save_game.gd` shows as *untracked*. Both halves must land in the same commit or
the history reads as a deletion of the save root object.

---

## 6. Related problems outside this file

Three of the issues that affect this system most are not really about the save
layer, so they are documented in full in the
[README](../README.md#known-problems) rather than repeated here:

| ID | Problem | Why it matters here |
| --- | --- | --- |
| [P13](../README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code) | The `ItemData` / `EquipmentData` / `InventoryManager` layer is orphaned stub code | It introduces a **third** inventory representation and a third declaration of every stat, which the save format will eventually have to choose between |
| [P14](../README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler) | `E` does `max_health += 3` and prints it, committed | Debug state is written into `PlayerData` and therefore **persisted to disk** by the pause menu's Quit |
| [P15](../README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready) | The player hardcodes slot `1` and force-loads it in `_ready()` | There is no new-game path, and `current_save` (see P6) is re-read on every player spawn |

### Suggested order of work

If picking this up cold, the cheapest path to a save system that actually does
something visible is:

1. **P14** — delete two debug lines.
2. **P15** — move the load out of `Player._ready()` and behind an explicit menu choice, adding a "new game" that allocates a fresh `SaveGame` (this also closes most of P6).
3. **P3** — add the two `GameManager` bridge methods and start incrementing `runs_beaten`.
4. **P4** — decide on a room identifier scheme before the format gets baked into shipped saves.
5. **P7** — validate `version` before any field is renamed, not after.

Items P1, P11 and P12 are already fixed in the working tree and just need
committing.
