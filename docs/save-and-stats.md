# Stats & Save System

Reference for the player-stat blocklist and the save/load layer added on branch
`SaveLoad-and-PlayerStats`.

**Read this before changing any of it.** Roughly half of this system is
non-functional right now — the data model is complete and correct, but the
wiring has three separate breaks that silently no-op. Everything that does not
work is listed explicitly in [Known problems](#5-known-problems); nothing here is
a suggestion, it is all verified against the current source.

---

## 1. What the system is made of

| File | Class | Extends | Role |
| --- | --- | --- | --- |
| `Scripts/Resources/SaveGame.gd` | `SaveGame` | `Resource` | The root object written to disk. Wraps the two blocks below. |
| `Scripts/Resources/PlayerData.gd` | `PlayerData` | `Resource` | Per-run / per-character stats. |
| `Scripts/Resources/GameData.gd` | `GameData` | `Resource` | Lifetime, cross-run statistics. |
| `Scripts/Managers/save_manager.gd` | *(none — autoload `SaveManager`)* | `Node` | Reads/writes `SaveGame` to `user://`. |
| `Scripts/Managers/settings_manager.gd` | *(none — autoload `SettingsManager`)* | `Node` | `ConfigFile` at `user://settings.cfg`. **Inert.** |

`Scripts/Resources/room_data.gd` (`RoomData`) also lives in this folder now — it
was moved here from `Scripts/Utility/Generation/` so that every serialisable
`Resource` sits together. All six `Resources/Rooms/*.tres` and
`Scenes/Managers/run_manager.tscn` were repointed at the new path, and the
script's `.uid` was preserved, so no resource lost its identity.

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
SaveGame                       ← what actually hits the disk
├── version: float = 0.1
├── player_data: PlayerData    ← populated by the Player node
│   ├── health / max_health
│   ├── stamina / max_stamina
│   ├── move_speed
│   ├── damage / defence
│   ├── crit_chance / crit_multi
│   └── inventory: Array[String]
└── game_data: GameData        ← populated by the GameManager node
    ├── play_time: float
    ├── runs_beaten: int
    └── killed_enemies: Dictionary
```

`SaveGame` pre-instantiates both sub-resources (`= PlayerData.new()` /
`= GameData.new()`), so `save_game()` can write into them without any null
checks. This is a plain object graph, not a singleton-per-type pattern — there
is exactly one `SaveGame` instance alive at a time, held by `SaveManager`.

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
4. Otherwise it returns `false` **without printing anything** (see
   [P8](#p8--a-corrupt-save-fails-completely-silently)).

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

Nothing in the project calls `save_game()` or `load_game()`. Both menu screens
still carry the placeholder stubs:

```gdscript
# Scripts/UI/main_menu.gd
func _on_play_button_pressed() -> void:
    #TODO: Add Saveloading
    get_tree().change_scene_to_packed(game)

# Scripts/UI/pause_menu.gd
func _on_quit_button_pressed() -> void:
    #TODO: Add saving
```

To exercise the system you have to either wire up buttons yourself or call it
from a throwaway `--script` harness. If you add UI, note the cycle rule in the
[README](../README.md#never-create-a-scene-dependency-cycle): a menu that both
*contains* the player and *points back* at the save file holder is exactly how
this project got into a `Parse Error: Busy` state before.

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

   func load_form_save_data(data: PlayerData) -> void:   # note the existing typo, see P2
       ...
       luck = data.luck
   ```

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

Ordered roughly by how likely you are to hit them.

### P1 — Dash is broken: `player.speed` no longer exists

`player_script.gd` renamed its movement property from `speed` to `move_speed`
when the stat block was introduced, but `Scripts/Characters/Player/player_dash.gd`
was not updated. It still assigns to `player.speed` in three places:

| Line | Code |
| --- | --- |
| 14 | `normal_speed = player.speed` |
| 15 | `player.speed = dash_speed` |
| 25 | `player.speed = normal_speed` |

`player` is declared `@onready var player: CharacterBody3D = $"../.."`, and
`Player` has no `speed` member. GDScript treats a write to an unknown property
as a **runtime script error**, not a warning, so pressing `Shift` throws
immediately on entering the dash state:

```
SCRIPT ERROR: Invalid assignment of property or key 'speed' with value of type
'float' on a base object of type 'CharacterBody3D (Player)'.
```

The dash never applies `dash_speed`, `normal_speed` is left null, and the error
repeats every physics frame until the state exits. Nothing in the headless boot
check catches this because it only triggers on input. Fix is a rename to
`move_speed` on all three lines.

### P2 — Player stats are never restored: `load_form_save_data` typo

`save_manager.gd` guards its call with `player.has_method("load_from_save_data")`,
but the player defines:

```gdscript
func load_form_save_data(data: PlayerData) -> void:   # "form", not "from"
```

`has_method` therefore returns `false` and the whole `if` is skipped. **Saving
works; loading silently does nothing to the player.** There is no error and no
warning — `load_game()` still returns `true` and prints
`"Game loaded succefully from …"`, so the failure is invisible from the outside.

The same typo means the method name is also inconsistent with its sibling
`populate_save_data`. Renaming the method to `load_from_save_data` fixes both the
call and the naming asymmetry.

### P3 — `GameData` is never populated or restored

`SaveManager` looks for `populate_save_data` / `load_from_save_data` on the node
in the `"game_manager"` group. The group **was** added to the scene root in this
change, so the lookup succeeds — but `Scripts/Managers/game_manager.gd` defines
neither method. Both `has_method` checks fail and `GameData` stays at its
defaults forever.

Consequently `play_time`, `runs_beaten`, and `killed_enemies` are pure
declarations. Nothing increments them, and a load overwrites nothing.

### P4 — Run progress is not part of the save at all

Related to P3 but worth calling out separately, because it is a **design** gap
rather than a wiring bug. `RunManager` holds the two variables that define where
you are in a run:

```gdscript
var current_depth: int = 1
var current_room: RoomData
```

Neither is in `GameData`, and `RunManager` has no save bridge. So a loaded save
restores your stats but **not your position in the dungeon**: `current_depth`
falls back to its initialiser of `1`, `current_room` is `null`, and
`LevelContainer` keeps whatever room the scene was instantiated with (the hub).
`RoomData` is not serialised either, so no room reference survives a restart.

Persisting this needs a room *identifier* (path or key), not a `RoomData`
resource reference, or you will bake absolute `res://` paths into every save.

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
  share accumulated state.

The usual fix is to allocate a fresh `SaveGame` at the start of `save_game()`
(or expose a `new_game()` helper) rather than reusing the member.

### P7 — `version` is never validated

`@export var version: float = 0.1` is written to every save and never read back.
`load_game()` does not compare it, so there is no migration hook and no
compatibility gate. (A `float` is also an odd choice for a version number; `int`
would sort correctly if you ever compare them.)

### P8 — A corrupt save fails completely silently

`load_game()` ends with a bare `return false`. If the file exists but does not
deserialize to a `SaveGame` — hand-edited, truncated, or from an incompatible
version — there is no `push_error`, no message, and nothing distinguishes that
from any other `false` return. A user staring at a menu that refuses to load
gets no diagnostic.

### P9 — The stats have no gameplay effect

Every field in `PlayerData` is declared on the player and faithfully copied in
and out, but **nothing in the project reads them**:

| Stat | Default | Current effect |
| --- | --- | --- |
| `health` / `max_health` | 10.0 | none — no health system exists |
| `stamina` / `max_stamina` | 100.0 | none — no drain, and the dash does not cost stamina |
| `move_speed` | 10.0 | the only one wired up, via `get_input()` |
| `damage` | 1.0 | none — attacks do not damage |
| `defence` | 1.0 | none |
| `crit_chance` | 10.0 | none — no crit rolls exist |
| `crit_multi` | 1.5 | none |
| `inventory` | `[]` | none |

Note also that `move_speed` dropped from the old `speed` default of **15** to
**10**, which is a real, unannounced behaviour change to how fast the player
walks.

### P10 — Stats are declared in two places and synced by hand

Every stat exists twice — once as an `@export` on the `Player` node, once as an
`@export` on `PlayerData` — with two hand-written methods keeping them aligned.
A stat added to one class and not the other is **silently dropped** on save or
load; nothing checks that the two lists match. `inventory` is inconsistent even
within this pattern: a plain `var` on the player, but `@export` on the data.

### P11 — `RoomType` is still duplicated

`Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`
each declare their own `enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS }`.
They are separate enums, not one shared declaration, so nothing keeps them in
sync. `RunManager` should reference `RoomData.RoomType`.

### P12 — `SaveGame.gd` breaks the file-naming convention

Every other script in the project is snake_case (`save_manager.gd`,
`room_data.gd`, `player_data.gd`). This one is `SaveGame.gd`. Godot resolves the
`class_name` correctly and nothing breaks, but it is the only PascalCase script
in `Scripts/` and it breaks the class-name/filename pairing used everywhere else
— which matters for the "class `Foo` lives in `foo.gd`" convention that makes
`Scripts/Resources/` navigable at a glance.
