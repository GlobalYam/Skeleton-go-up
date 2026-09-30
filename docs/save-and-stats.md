# Player Stats & Save System

Reference for the player-stat block and the save/load layer, introduced on branch
`SaveLoad-and-PlayerStats` (PR #5, `8553aa0`) and **rewritten in `9839d5a` /
`e123347`**, which landed on `main` via PR #6 (`7b83b75`).

**Read this before changing any of it.** Two things you need to know up front:

1. **The save file format has already changed once, incompatibly, with no
   version gate.** The stat block was renamed `PlayerData` → `PlayerStats` and
   every field gained a `base_` prefix, so **any save written by an older build
   will load without error and silently reset every stat to its default**. See
   [P7](#p7--version-is-never-validated-and-never-even-written).
2. **Loading works; saving does not.** `Player.populate_save_data()` is a
   one-line no-op, so on a fresh install the game writes a save file full of
   default stats and throws away everything the player earned. It *looks* like it
   works on any machine that already has a save, because
   `load_from_save_data()` hands the player the very object `SaveManager` is
   holding. See [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written)
   and [P18](#p18--the-player-and-savemanager-share-one-playerstats-object).

Everything that does not work is listed in
[Known problems](#5-known-problems); nothing here is a suggestion, it is all
verified against `Inventory` / `e123347`, with the runtime items confirmed by
headless runs.

---

## 1. What the system is made of

| File | Class | Extends | Role |
| --- | --- | --- | --- |
| `Scripts/Resources/save_game.gd` | `SaveGame` | `Resource` | The root object written to disk. Wraps the two blocks below. |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | `Resource` | The player's stats: base values, equipment bonuses, and computed totals. |
| `Scripts/Resources/game_data.gd` | `GameData` | `Resource` | Lifetime, cross-run statistics. |
| `Scripts/Managers/save_manager.gd` | *(none — autoload `SaveManager`)* | `Node` | Reads/writes `SaveGame` to `user://`. |
| `Scripts/Managers/settings_manager.gd` | *(none — autoload `SettingsManager`)* | `Node` | `ConfigFile` at `user://settings.cfg`. **Inert.** |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | `Node` | Equipment slots and backpack. **Not an autoload, never instantiated, and unfinished.** |

> `SaveGame.gd` was renamed to `save_game.gd` and `player_data.gd` became
> `player_stats.gd` when its fields were prefixed with `base_`. Both renames are
> **committed** (`8263076` and `9839d5a` respectively, the latter preserving the
> script `.uid`). If your working tree still shows `PlayerData`, you are on a
> commit before `9839d5a`.

### The save file format changed — existing saves are now incompatible

This is the single most important thing to know before touching this system.

| | `main` @ `8553aa0` (PR #5) | Now (`9839d5a` / `e123347`) |
| --- | --- | --- |
| Class | `PlayerData` | `PlayerStats` |
| Field names | `max_health`, `move_speed`, `damage`, … | `base_max_health`, `base_move_speed`, `base_attack`, … |
| Attack stat | `damage` | `base_attack` |
| Health/stamina | `health`, `max_health`, `stamina`, `max_stamina` | `base_max_health` only (no stamina at all) |
| Inventory type | `Array[String]` | `Array[EquipmentData]` |
| Extra | — | `base_attack_speed`, `base_attack_size`, `base_iframes`, `current_health`, nine `total_*` getters |

The `Player` node changed to match: it no longer has any stat properties at all.
It holds a single `@export var player_stats: PlayerStats`, assigned in
`skellington.tscn` to `Resources/Characters/Player/average_skeleton.tres`.

`SaveGame.version` is **still `1`** and is **never validated**
([P7](#p7--version-is-never-validated-and-never-even-written)) — and, as noted
there, it is not even present in the files. So Godot will happily load an
old-format file into the new class: the resource parses, the `SaveGame`
type-checks, every field silently falls back to its default, and `load_game()`
reports success and prints `"Game loaded succefully from …"`. A player who quits
on `main` and launches the current build loses their stats with no warning.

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
├── version: int = 1           <- never read, and never written to the file either
├── player_stats: PlayerStats  <- should be populated by the Player node; currently is not
│   ├── base_*                 (9 exported values - see below)
│   ├── bonus_*                (9 runtime values, recomputed from equipment)
│   ├── total_*                (9 computed getters, base + bonus)
│   ├── current_health: float  (runtime only, not exported, not saved)
│   ├── inventory: Array[EquipmentData]
│   └── signal stats_changed   (declared, never emitted)
└── game_data: GameData        <- populated by the GameManager node - never, in practice
    ├── play_time: float
    ├── runs_beaten: int
    └── killed_enemies: Dictionary
```

`SaveGame` pre-instantiates both sub-resources (`= PlayerStats.new()` /
`= GameData.new()`), so the manager can write into them without any null checks.
This is a plain object graph, not a singleton-per-type pattern - there is
exactly one `SaveGame` instance alive at a time, held by `SaveManager`.

A real save file looks like this (the only non-default field is the player's
max health, inflated by the debug interact handler - see
[P14](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler)):

```ini
[gd_resource type="Resource" script_class="SaveGame" format=3]

[ext_resource type="Script" path="res://Scripts/Resources/game_data.gd" id="1_tomde"]
[ext_resource type="Script" path="res://Scripts/Resources/equipment_data.gd" id="2_0phfy"]
[ext_resource type="Script" path="res://Scripts/Resources/save_game.gd" id="3_tomde"]
[ext_resource type="Script" path="res://Scripts/Resources/player_stats.gd" id="3_ycx54"]

[sub_resource type="Resource" id="Resource_17uli"]
script = ExtResource("1_tomde")

[sub_resource type="Resource" id="Resource_hrive"]
script = ExtResource("3_ycx54")
base_max_health = 121.0

[resource]
script = ExtResource("3_tomde")
player_stats = SubResource("Resource_hrive")
game_data = SubResource("Resource_17uli")
```

Note what is absent: **no `version`**, no timestamp, no build identifier, and no
`game_data` fields. Nothing in the file distinguishes a fresh save from a
20-hour one, and nothing will reject a file written by an incompatible build.
This is why [P7](#p7--version-is-never-validated-and-never-even-written) and
[P3](#p3--gamedata-is-never-populated-or-restored) are worth fixing before any
more format churn.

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
| *(read by nothing)* | `bonus_stamina` - orphaned the other way |

Calling `update_equipment_bonuses()` with any item in the list throws on the first
item, because reading a non-existent property on a `Resource` is a hard runtime
error. Confirmed headlessly:

```
SCRIPT ERROR: Invalid access to property or key 'bonus_max_health' on a base
object of type 'Resource (EquipmentData)'.
          at: PlayerStats.update_equipment_bonuses (res://Scripts/Resources/player_stats.gd:70)
```

It survives every check in this document only because nothing calls it. See
[P13](../README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code) and
[P21](../README.md#p21--inventorymanager-is-incomplete-aside-from-being-unwired).

### Where the stats live at runtime: on the player, as a resource

This used to be the section describing a dual-copy problem. It no longer is. As
of `e123347` the `Player` node has **no stat properties of its own**:

```gdscript
# Scripts/Characters/Player/player_script.gd
var inventory: Array[EquipmentData] = []
var pause_menu: PauseMenu
var target_pos
@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
```

The scene assigns `player_stats` to
`Resources/Characters/Player/average_skeleton.tres`, a `PlayerStats` with every
field at its default. `Player.get_input()` reads `player_stats.total_move_speed`
directly. So the `total_*` layer **is** the live gameplay value, and the old
"equipping a sword would change `PlayerStats.total_attack` and nothing else"
problem is gone in principle.

The `#NOTE` on the field is the right instinct: `player_stats` being an
`@export`ed resource is exactly the hook a class/archetype system would hang
off. The catch is that it is a **shared** resource — assigned in the scene, and
after a load, replaced by the object inside the save file. Two `Player` instances
in one process would share it. That has not bitten yet only because
`GameManager` owns exactly one player; `devroom.tscn` and the room scenes
contain their own copies of the same scene, so running two at once would
cross-contaminate.

### The one stat that is actually used

Grepping the whole project for reads of the stat block:

- `total_move_speed` - **the only one.** `Player.get_input()` uses it to scale
  horizontal velocity, in both the "input" and the "no input, decelerate"
  branches.

Everything else - `base_max_health` / `current_health`, `base_attack`,
`base_attack_speed`, `base_attack_size`, `base_defence`, `base_crit_chance`,
`base_crit_multi`, `base_iframes` - is declared, saved, loaded, and then read by
nothing. There is no health system, no stamina (the stat was removed entirely, so
the dash is free by necessity), no damage application, and no crit rolls anywhere
in the project.

Two writes do happen, and both are bugs rather than features:

- `base_max_health` is *incremented* by the interact handler - see
  [P14](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- `PlayerDash` *would* write the movement speed, if it could find it - see
  [P16](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player).

`total_*` being read-only getters is what makes the second one awkward: a state
that wants to temporarily boost speed has nothing to write to. Overwriting
`base_move_speed` would be worse still, because it is a saved field - a dash
that boosted the base stat would permanently upgrade the character every time it
was used. The dash needs its own multiplier rather than a stat write.

### Stat naming changed mid-refactor

The refactor renamed the attack stat from `damage` to `attack`, and cut the old
`health`/`max_health`/`stamina`/`max_stamina` group down to just `base_max_health`.
**`PlayerStats` has no stamina fields at all** - and, since the `Player` node no
longer has any stat fields either, stamina does not exist anywhere in the project
now. If stamina is wanted back (for a dash cost, for example) it needs
`base_stamina` / `total_stamina` added to `PlayerStats` and read through
`player_stats`.

`base_attack_speed`, `base_attack_size` and `base_iframes` are new concepts with
no counterpart in `EquipmentData` - they were added to the data model ahead of the
gameplay that will use them, and because `update_equipment_bonuses()` already
throws on the fields that *are* declared, no equipment can currently influence
any of the nine stats.

---

## 1b. The save bridge, method by method

The bridge is **duck-typed**: `SaveManager` finds nodes by group and probes for
methods by exact string name. Both methods must exist on the node, or the block
is skipped silently.

Because the `Player` node no longer owns copies of the stats, both bridge
methods are now a single line each. **This is the whole bridge:**

```gdscript
# Scripts/Characters/Player/player_script.gd

func populate_save_data(stats: PlayerStats) -> void:
    stats = player_stats          # no-op: rebinds a local, changes nothing

func load_from_save_data(stats: PlayerStats) -> void:
    player_stats = stats         # aliases the save manager's object
```

Both method names are correct and symmetric (the old `load_form_save_data` typo
was [P2](#p2--was-player-stats-never-restored-load_form_save_data-typo), fixed
in PR #5). But the *behaviour* has changed completely, and both lines are wrong
in opposite directions:

- **`populate_save_data` does nothing.** `stats` is a parameter, so the
  assignment is discarded on return. `SaveManager.current_save.player_stats` is
  never written to, so `save_game()` persists whatever default `SaveGame.new()`
  allocated. This is total on a fresh install and invisible on an existing one -
  see [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written).
- **`load_from_save_data` aliases rather than copies.** The player's `player_stats`
  is repointed at the object inside `SaveManager.current_save`, which is also the
  object sitting in the resource cache from `CACHE_MODE_REPLACE`. Mutating the
  player's stats then mutates the save manager's save - which is the only reason
  P17 is not always visible. See [P18](#p18--the-player-and-savemanager-share-one-playerstats-object).

The practical consequence is that the round-trip only works by accident, and only
for a player who already had a save file:

| | Fresh install | Existing save |
| --- | --- | --- |
| `load_game(1)` in `Player._ready()` | fails (`Savefile doesnt exist…`), player keeps `average_skeleton.tres` | succeeds, `player_stats` is repointed at the loaded object |
| Are `player.player_stats` and `current_save.player_stats` the same object? | **no** | **yes** |
| What does `save_game(1)` write? | an all-defaults `PlayerStats` | the live object, i.e. the player's actual stats |

Note also that neither method touches `bonus_*` or `total_*`. Bonuses are
recomputed at runtime by `update_equipment_bonuses()`, which is correct for a
"recompute from equipment" design - but it also means **equipped items are not
saved**. `inventory` holds the backpack `Array[EquipmentData]`; whatever
`InventoryManager.equipment` holds (the seven equipped slots) has no bridge at
all, so a load leaves the player unequipped. The player's own
`inventory: Array[EquipmentData]` is likewise never read or written by either
method, so it is a third, permanently empty array.

---

## 2. Using it

### Saving

```gdscript
var ok := SaveManager.save_game(0)   # → user://save_slot_0.tres
```

`save_game(slot)` performs three steps:

1. Finds the player via `get_tree().get_first_node_in_group("player")` and, if
   that node has a `populate_save_data` method, calls it with
   `current_save.player_stats`, then prints `"Saved player stats"`.
2. Finds the manager via `get_tree().get_first_node_in_group("game_manager")`
   and does the same for `current_save.game_data`.
3. `ResourceSaver.save(current_save, "user://save_slot_%d.tres" % slot)` and
   returns `true` on `OK`, otherwise `push_error`s and returns `false`.

**Step 1 currently has no effect on the output** - see
[P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written) - but
it still prints `"Saved player stats"`, and `save_game` still returns `true`. The
whole failure chain is silent. Verified against an empty `user://`: set
`base_max_health = 55.0` and `base_attack = 12.0` on the player, call
`save_game(1)`, and the resulting file's `PlayerStats` sub-resource has **no
fields set at all**.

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
4. Otherwise it returns `false`, with a `push_warning("Something failed")` that
   names neither the path nor the reason (see
   [P8](#p8--a-corrupt-save-fails-almost-silently)).

Both functions are safe to call when the player or manager is absent — they are
null-guarded and method-guarded — so calling `save_game` from the main menu
(before `GameManager` exists) writes a file with default `GameData` rather than
crashing. Note that step 1 of `save_game` will find no `"player"` node from the
main menu either, so the resulting `player_stats` is the untouched default set —
which, given [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written),
is also what you get when a player *is* present.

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
save/load *appears* to round-trip. It does not, for two independent reasons: the
write is a no-op on a fresh install
([P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written)),
and even when it does write, it writes the object the player is holding rather
than a snapshot ([P18](#p18--the-player-and-savemanager-share-one-playerstats-object)).
There is no "continue / new game" choice, no slot selector, and no way to start a
fresh save — see
[P15](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).

A third, undocumented call site also exists: the `reset` (`R`) action reloads the
current scene, which re-runs `Player._ready()` and therefore triggers another
`load_game(1)`. Any save UI you add needs to deal with all three — see
[P23](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p23--r-reloads-the-scene-in-a-shipped-build).

Note the cycle rule in the
[README](../README.md#never-create-a-scene-dependency-cycle) before adding UI: a
menu that both *contains* the player and *points back* at the save file holder is
exactly how this project got into a `Parse Error: Busy` state before.

---

## 3. How to add a stat

This got **simpler** in the `PlayerStats` refactor and is now essentially a
one-place change — but only once P17/P18 are fixed, because right now the bridge
does not carry anything.

1. **Add the three layers to `PlayerStats`** (`Scripts/Resources/player_stats.gd`):

   ```gdscript
   @export var base_luck: float = 1.0     # exported, saved, designer-tunable
   var bonus_luck: float = 0.0            # runtime, recomputed from equipment
   var total_luck: float:                 # read-only getter
       get: return base_luck + bonus_luck
   ```

   That is the whole pattern. `base_*` reaches the save file for free, because
   `PlayerStats` is an `@export`ed property of `SaveGame` and Godot serialises
   every exported field that differs from its default. `bonus_*` and `total_*`
   never need to be saved.

2. **Read it through `player_stats`.** Gameplay goes via `player.player_stats`
   (or whatever holds the reference), never via a copy on the player. If you find
   yourself wanting `player.luck`, add a getter on `Player` instead of a second
   field — that duplication is exactly what P10 is about.

3. **If it should be affected by equipment,** also add the field to
   `EquipmentData` — with **the matching name** — and add the accumulation line
   to `update_equipment_bonuses()`. The naming has to be exact or the function
   throws: four of the nine existing lines are already broken that way
   ([P13](../README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code)).
   And note `total_*` is read-only, so a *temporary* modifier (a dash speed
   boost, a debuff) cannot be done by writing a `total_*`; add a separate
   multiplier field, or write `bonus_*` and recompute.

4. **If it is a temporary value rather than a character property** — current
   health, dash cooldown, a buff timer — it does **not** belong in `PlayerStats`
   at all, or it will be saved. `current_health` is the cautionary example: it
   lives on `PlayerStats`, is not exported and never saved, and is initialised to
   a hardcoded `10.0` rather than from `base_max_health`. See
   [P22](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

The old three-place recipe (a field on the player, a matching field on the data
class, and a line in each of the two bridge methods) is **no longer required** —
that duplication is what P10 complains about. But the saving is only really
automatic once `populate_save_data` stops being a no-op; until then, verify your
stat actually reaches the file rather than assuming it.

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
no-op. Note that `runs_beaten` has no possible producer yet, because there is no
code path that completes a run — see
[P20](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).

### Bumping the version

`SaveGame.version` is an `int` and is **neither written to the file nor read
back** (see [P7](#p7--version-is-never-validated-and-never-even-written)). Until
validation exists, changing `PlayerStats`'s field set will mis-load old saves:
renamed fields reset to their defaults, removed fields are dropped, and new
fields take defaults — all without any error. There is no migration step to hook
into yet, and no value in the file to hook it onto.

The minimum viable fix is to set `version` to something that differs from the
default (so it is actually serialised) and to compare it in `load_game()` before
handing the resource to the player.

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

Ordered roughly by how likely you are to hit them. Everything here is verified
against `Inventory` / `e123347`; the runtime items (P17, P18) were confirmed by
headless runs against a copy of the project rather than by reading alone.

The two that will bite you first are **P17** and **P18**, and they are two halves
of the same mistake.

### P1 — Was: dash broken by `player.speed` no longer existing

**Status: FIXED in `8263076`, then REGRESSED by `e123347`.**

`player_script.gd` renamed its movement property from `speed` to `move_speed`
when the stat block was introduced, but `Scripts/Characters/Player/player_dash.gd`
was not updated. It still assigned to `player.speed` in three places:

| Line | Was | Then |
| --- | --- | --- |
| 14 | `normal_speed = player.speed` | `normal_speed = player.move_speed` |
| 15 | `player.speed = dash_speed` | `player.move_speed = dash_speed` |
| 25 | `player.speed = normal_speed` | `player.move_speed = normal_speed` |

`player` is declared `@onready var player: CharacterBody3D = $"../.."`, and
`Player` had no `speed` member. GDScript treats a read or write of an unknown
property as a **runtime script error**, not a warning, so pressing `Shift` threw
immediately on entering the dash state:

```
SCRIPT ERROR: Invalid assignment of property or key 'speed' with value of type
'float' on a base object of type 'CharacterBody3D (Player)'.
```

The dash never applied `dash_speed`, `normal_speed` was left null, and the error
repeated every physics frame until the state exited. Nothing in the headless boot
check catches this because it only triggers on input.

`8263076` fixed all three references. **`e123347` then removed `move_speed` from
`Player` altogether** (moving it into the `PlayerStats` resource as
`base_move_speed` / `total_move_speed`) without touching `player_dash.gd`, and
the same three lines broke again — this time with a much worse failure mode,
because the error lands before the state emits its transition and the player
**softlocks**. That is now tracked as
[P16](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player).

The lesson is in [Conventions & gotchas](../README.md#renaming-or-removing-a-property-on-a-shared-node):
a field on `Player` has three consumers outside the player script, and two of
them (`player_dash.gd` and the save bridge) were both stale after the refactor.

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

Renamed in `d4d2aec` (PR #5), so the name is now correct and symmetric with
`populate_save_data`. The *mechanism* that hid this bug is still in place, and
has since produced a second, near-identical failure: every bridge call is wrapped
in a `has_method` guard, and a guard can only tell you whether a method
**exists**, not whether it **does anything**. [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written)
is exactly that — the method exists, the guard passes, and nothing happens.
See also [P8](#p8--a-corrupt-save-fails-almost-silently).

### P17 — `populate_save_data` is a no-op, so player stats are never written

**New. The most consequential bug in this document.**

`player_script.gd`:

```gdscript
func populate_save_data(stats: PlayerStats) -> void:
    stats = player_stats
```

`stats` is a **parameter**, not a member. The assignment rebinds the local name
and is discarded when the function returns. `SaveManager.current_save.player_stats`
is never touched.

`SaveManager.save_game()` has no way to notice. It finds the player,
`has_method("populate_save_data")` returns `true`, the call runs and does
nothing, and the manager then prints `"Saved player stats"`, writes the file, and
returns `true`. From the outside the save "succeeded".

Verified headlessly against an empty `user://`:

```
[test] scene stats object    = (res://Resources/Characters/Player/average_skeleton.tres):<Resource#…>
[test] SaveManager object    = ():<Resource#…>
[test] are they the same?    = false
… set base_max_health = 55.0, base_attack = 12.0, save_game(1) …
[test] ---- save_slot_1.tres written from a fresh install ----
[sub_resource type="Resource" id="Resource_57m7n"]
script = ExtResource("3_17uli")          # <- no fields set at all
…
```

Every stat is at its default. The player's stats are gone, with a `true` return
value and a reassuring log line.

The field-by-field copy this replaced was correct. It was removed in `9839d5a`,
apparently on the reasoning that the player *is* a node holding a `PlayerStats`
so there is nothing to copy — but `SaveManager` does not hand the player its own
resource back; it passes `current_save.player_stats`, which on a fresh install is
a completely different object.

The fix is small: read `player.player_stats` and copy its fields (or assign a
duplicate) into `current_save.player_stats`. Note that doing so while
[P18](#p18--the-player-and-savemanager-share-one-playerstats-object) is also
true is a no-op, so both need fixing together.

### P18 — The player and `SaveManager` share one `PlayerStats` object

**New. The other half of P17.**

`player_script.gd`:

```gdscript
func load_from_save_data(stats: PlayerStats) -> void:
    player_stats = stats
```

This one *does* work, but by **aliasing** rather than copying. After a successful
load, `player.player_stats` and `SaveManager.current_save.player_stats` are the
same instance. That single fact is why P17 is invisible on any machine that
already has a save: `save_game()` writes `current_save.player_stats`, which
happens to *be* the live object, so the correct values land in the file by
accident. On a fresh install the alias never happens, the two objects diverge, and
P17 becomes total.

The aliasing is itself a problem:

- The aliased object is the one `ResourceLoader` returned under
  `CACHE_MODE_REPLACE`, so it is also **in the resource cache**. Mutating the
  player's stats mutates the cached resource — which is how the debug interact
  handler's `base_max_health += 5` ends up in the save file. See [P14](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- `save_game(2)` after `load_game(1)` writes **slot 1's values into slot 2**,
  because the two slots' data are the same object. This is
  [P6](#p6--current_save-is-one-shared-mutable-instance) escalated from "fields
  carry over" to "objects are shared".
- `player_stats` is `@export`ed and points at an on-disk `.tres` in the scene.
  After a load it points somewhere else entirely, so the scene's value and the
  runtime value diverge with nothing recording it.

The structural fix for both P17 and P18 is to stop passing the resource across the
boundary: have `SaveManager` read `player.player_stats` and write *into* its own
`current_save`, and have `load_game()` hand the player a `duplicate()` rather
than the cached instance.

### P3 — `GameData` is never populated or restored

**Still open.** `SaveManager` looks for `populate_save_data` /
`load_from_save_data` on the node in the `"game_manager"` group. The group **is**
on the `GameManager` scene root, so the lookup succeeds — but
`Scripts/Managers/game_manager.gd` defines neither method. Both `has_method`
checks fail and `GameData` stays at its defaults forever.

Consequently `play_time`, `runs_beaten`, and `killed_enemies` are pure
declarations, and the `game_data` sub-resource in every save file is empty. This
is the largest remaining gap in the save layer, and it is what would make the
pause menu's Quit button meaningful across sessions.

`runs_beaten` is doubly unreachable: there is no code path anywhere in the
project that completes a run, because the boss room loops forever
([P20](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever)).
Fix the win condition before wiring the counter, or there will be nothing to count.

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

This now has a visible symptom: the pause menu *does* attempt a save on Quit, so
a player who quits at depth 7 gets a valid-looking save file that silently puts
them back in the hub at depth 1 with no explanation. Persisting this needs a room
*identifier* (path or key), not a `RoomData` resource reference, or you will bake
absolute `res://` paths into every save.

The `R` reload key makes the same class of confusion worse mid-run: it
re-instantiates the player (re-running `load_game(1)`) and shows the hub, but
does not touch `RunManager`, so the run state silently disagrees with what is on
screen. See
[P23](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p23--r-reloads-the-scene-in-a-shipped-build).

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
  resetting to defaults. [P18](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p18--the-player-and-savemanager-share-one-playerstats-object)
  escalates this: after a load the *player* is holding that same object too, so
  the sharing is no longer just between slots.
- There is no "new game" path. Nothing ever calls `SaveGame.new()` again, so
  `start_new_run()` does not reset the save object, and two runs in one session
  share accumulated state. This is compounded by
  [P15](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready):
  the player re-reads the file on every spawn, so "loaded state" and "session
  state" are indistinguishable.

The usual fix is to allocate a fresh `SaveGame` at the start of `save_game()`
(or expose a `new_game()` helper) rather than reusing the member.

### P7 — `version` is never validated, and never even written

`@export var version: int = 1` is declared on `SaveGame` and never read back, so
there is no migration hook and no compatibility gate. The type was corrected from
`float = 0.1` in `8263076` (the float would never have sorted correctly), but
that fix is decorative: nothing consumes the value.

**It is also absent from the files entirely.** The value equals the default, and
Godot omits default-valued properties from `.tres` output, so a real save file
contains no version marker, no timestamp and no build identifier. The only
non-default field in a typical file is a `PlayerStats` stat. See the sample file
in [section 1](#1-what-the-system-is-made-of).

This matters more now that saves are actually being written. Two format changes
have already shipped (see [the table in section 1](#the-save-file-format-changed--existing-saves-are-now-incompatible)),
and an existing `save_slot_1.tres` from either of them deserialises into the
current class without complaint, resets every renamed field to its default, and
makes `load_game()` report success. A player who quits on `main` and launches the
current build loses their progress with no warning.

The fix is two lines: set `version` to a value that differs from the default so
it is serialised, and compare it in `load_game()` before applying the data.

### P8 — A corrupt save fails almost silently

`load_game()` ends with `push_warning("Something failed")` if the file exists but
does not deserialise into a `SaveGame` (hand-edited, truncated, or from an
incompatible version). A `push_warning` was added in `8263076`, which is better
than the bare `return false` that preceded it, but the message names neither the
path nor the reason, and a *missing* file produces a different warning
(`"Savefile doesnt exist at: …"`). A user staring at a menu that refuses to load
still gets no usable diagnostic.

### P9 — The stats have no gameplay effect

Every stat in `PlayerStats` is declared, saved and loaded, and **nothing reads
it** except `total_move_speed`:

| Stat | Default | Current effect |
| --- | --- | --- |
| `base_max_health` | 10.0 | none — no health system exists. It is instead *incremented* by the interact handler (see P14) |
| `current_health` | 10.0 | none — and not even initialised from `base_max_health`; see [P22](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned) |
| `base_move_speed` | 10.0 | the only one wired up, via `get_input()` — and the dash *tries* to write it, and throws, see P16 |
| `base_attack` | 1.0 | none — attacks do not damage |
| `base_attack_speed` | 10.0 | none |
| `base_attack_size` | 1.0 | none |
| `base_defence` | 1.0 | none |
| `base_crit_chance` | 10.0 | none — no crit rolls exist |
| `base_crit_multi` | 1.5 | none |
| `base_iframes` | 10 | none — and typed `int` while `total_iframes` is `float` |
| `inventory` | `[]` | none — and one of four unbridged containers, see P10 / P13 |

There is no health system, no stamina at all (the stat was removed in the
refactor, so the dash is free by necessity), no damage application, and no crit
rolls anywhere in the project.

### P10 — Stats are declared in four places and reconciled by nobody

This got **worse** in the refactor, not better. The same nine concepts are now
named in four places:

| Declaration | Naming |
| --- | --- |
| `PlayerStats.base_*` | `base_max_health`, `base_attack`, … (the canonical list) |
| `PlayerStats.bonus_*` | same nine names — but four of them are read from items that do not have them |
| `PlayerStats.total_*` | same nine names, computed |
| `EquipmentData.bonus_*` | **seven, differently named**: `bonus_health` (not `bonus_max_health`), `bonus_attack`, `bonus_defence`, `bonus_move_speed`, `bonus_crit_chance`, `bonus_crit_multi`, and `bonus_stamina` (which has no `PlayerStats` counterpart at all) |
| `InventoryManager.get_total_stat_bonuses()` | **string keys**, including both `"health"` and `"bonus_health"` as separate entries, in a function with an empty body |

Nothing checks that any two of these agree, and the mismatch is already a hard
runtime error rather than a latent one — see
[P13](https://github.com/AverageKasper/skeleton-go-up/blob/main/README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code).

The *inventory* side has the same shape: four unbridged containers —
`Player.inventory: Array[EquipmentData]`,
`PlayerStats.inventory: Array[EquipmentData]` (the one actually serialised),
`InventoryManager.inventory: Array[ItemData]`, and
`InventoryManager.equipment: Dictionary` (the seven equipped slots, which have no
serialisation at all). None of them is ever read by the bridge.

The good news is that the *old* third duplication — a matching set of fields on
the `Player` node, kept in sync by hand — is gone as of `e123347`, so fixing
P17/P18 genuinely does reduce the problem to a single source of truth plus one
unfinished equipment layer.

### P11 — Was: `RoomType` duplicated

**Status: FIXED and committed in `8263076`.**

`Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`
each used to declare their own
`enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS }`. They were separate
enums, not one shared declaration, so nothing kept them in sync.

`run_manager.gd` now references `RoomData.RoomType` throughout — including the
return type of `_roll_weighted_type()` and the parameter of
`_get_rooms_by_type()` — and its own copy of the enum has been deleted.
`room_data.gd` is the single source of truth.

### P12 — Was: `SaveGame.gd` broke the file-naming convention

**Status: FIXED and committed in `8263076`.**

Every other script in the project is snake_case (`save_manager.gd`,
`room_data.gd`, `player_stats.gd`). This one was `SaveGame.gd`. Godot resolved
the `class_name` correctly and nothing broke, but it was the only PascalCase
script in `Scripts/` and it broke the class-name/filename pairing used everywhere
else.

Renamed to `save_game.gd` as a proper git rename (`R081`, `.uid` preserved), so
the history still reads as a rename rather than a delete-and-add. `player_data.gd`
→ `player_stats.gd` was renamed the same way in `9839d5a`.

### P22 — `PlayerStats.current_health` and `stats_changed` are orphaned

**New.** Two members of the stat block have no implementation behind them:

- **`current_health: float = 10.0`** is a plain `var` — not `@export`ed, never
  saved, and **initialised to a hardcoded `10.0` rather than from
  `base_max_health`**. So if `base_max_health` is 121 (P14) or a `+40` armour
  item is equipped, `current_health` is still 10.0, and there is no health system
  to reconcile them. It also survives a save/load cycle as a constant, since it
  is not serialised — meaning a player who quits at 3 health comes back at 10.0
  the moment a health system is hooked up. Any real health work has to decide
  whether this field is the source of truth or a cache of one, and right now it
  looks like a cache of nothing.
- **`signal stats_changed` is declared on `PlayerStats` and never emitted.**
  There is no setter, `update_equipment_bonuses()` does not emit it, and no UI
  listens for it. `InventoryManager` declares its own identically named signal
  which *is* emitted (by `equip_item` / `unequip_slot`) but has no listeners, and
  which nothing connects to the `PlayerStats` one. If a HUD stat readout is
  planned, one of these should be the one that exists and the other should be
  deleted.

Related, in the same file: `total_iframes` is typed `float` while `base_iframes`
and `bonus_iframes` are `int`, so the sum of two ints becomes a float. Harmless
today, a latent type bug the moment i-frames are implemented as frame counts.

---
## 6. Related problems outside this file

Several of the issues that affect this system most are not really about the save
layer, so they are documented in full in the
[README](../README.md#known-problems) rather than repeated here:

| ID | Problem | Why it matters here |
| --- | --- | --- |
| [P13](../README.md#p13--the-inventory--equipment-layer-is-orphaned-stub-code) | The `ItemData` / `EquipmentData` / `InventoryManager` layer is orphaned stub code | It introduces a **fourth** inventory container and a differently-named declaration of every stat, and `update_equipment_bonuses()` — the only thing that would give the `bonus_*` layer any data — throws |
| [P14](../README.md#p14--debug-stat-mutation-shipped-in-the-interact-handler) | `E` does `player_stats.base_max_health += 5` and prints it, committed | Debug state is written into `PlayerStats` and therefore **persisted to disk**. This machine's real `save_slot_1.tres` reads `base_max_health = 121.0` |
| [P15](../README.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready) | The player hardcodes slot `1` and force-loads it in `_ready()` | There is no new-game path, and `current_save` (see P6) is re-read on every player spawn — including after the `R` reload key |
| [P16](../README.md#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player) | `PlayerDash` reads/writes a `Player.move_speed` that no longer exists | Not a save bug, but it is the *other* half of the `Player`-property rename that also produced P17/P18 — three of the four consumers of the old stat properties were left behind in the same two commits |
| [P19](../README.md#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly) | Nothing is in the `enemy` group, so `BaseRoom.on_enemy_killed()` is unreachable | `killed_enemies` in `GameData` has no producer until enemies can be placed *and* counted |
| [P20](../README.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever) | The boss room repeats forever at `max_depth` | `GameData.runs_beaten` can never be incremented, and there is no save-worthy event to record |
| [P21](../README.md#p21--inventorymanager-is-incomplete-aside-from-being-unwired) | `InventoryManager.get_total_stat_bonuses()` has an empty body and returns `null` | It is the only thing that looks like it would turn equipment into stat bonuses |

### Suggested order of work

If picking this up cold, the cheapest path to a save system that actually does
something visible is:

1. **P14** — delete two debug lines. Two lines, and it stops corrupting real save data.
2. **P17 + P18 together** — make `populate_save_data` actually copy, and stop `load_from_save_data` aliasing the cached resource. Until both are done, the save system is a write-only illusion on a fresh install.
3. **P7** — serialise and validate `version` **before** any more field renames. Two incompatible format changes have already shipped with nothing to detect them.
4. **P15** — move the load out of `Player._ready()` and behind an explicit menu choice, adding a "new game" that allocates a fresh `SaveGame` (this also closes most of P6).
5. **P22** — decide whether `current_health` is a cache or the source of truth, *before* a health system is built on top of it.
6. **P3** — add the two `GameManager` bridge methods. Do this **after** P20 has a win condition, or there will be nothing to count.
7. **P4** — decide on a room identifier scheme before the format gets baked into shipped saves.

Items P1, P2, P11 and P12 are fixed and committed. P1's fix was undone by a
later refactor, so treat "fixed" on this layer as provisional until the
verification steps in
[Verifying the project still loads](../README.md#verifying-the-project-still-loads)
cover more than the main scene.
