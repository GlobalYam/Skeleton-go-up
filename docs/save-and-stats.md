# Save system & player stats

> **This page is the reference. To actually fix it, follow
> [Fixing the save system](fixing-saving.md)** — an ordered, step-by-step guide
> with code, verification steps, and a risk column per step.

**Read this before changing any of it.** Three things up front:

1. **The save system does not save player stats.** The bridge is commented out on
   both sides — `Player.populate_save_data()` does not exist and
   `SaveManager.save_game()` no longer looks for it. On a fresh install the game
   writes a save file with an **entirely empty** `PlayerStats` sub-resource and
   reports success. Confirmed by a headless run against an empty `user://`:
   `base_max_health = 55.0` and `base_attack = 12.0` were set on the player,
   `save_game(98)` returned `true` and printed `"Game Saved to …"`, and the file
   contained **neither field**. See
   [P3](known-problems.md#p3--the-save-system-never-writes-player-stats).
2. **The file format has changed incompatibly with no version gate.** The stat
   block was renamed `PlayerData` → `PlayerStats` and every field gained a `base_`
   prefix. Any save written by an older build loads without error and silently
   resets every stat to its default. `SaveGame.version` is **still `1`**, is never
   read, and — because it equals the default — **is not even present in the
   files**. See [P7](known-problems.md#p7--version-is-never-validated-and-never-even-written).
3. **Loading aliases rather than copies.** `Player.load_from_save_data()` points
   the player at the object inside `SaveManager.current_save`. After any
   successful load, `player.player_stats` and `current_save.player_stats` are the
   same instance, so `save_game(2)` writes slot 1's values into slot 2. See
   [P8](known-problems.md#p8--player-and-savemanager-share-one-playerstats-object-after-a-load).

Everything that does not work is listed in [Known problems](known-problems.md).
Nothing here is a suggestion; it is all verified against branch `Inventory` /
`a38d196`, with the runtime items confirmed by headless Godot 4.7.2 runs.

---

## 1. What the system is made of

| File | Class | Extends | Role |
| --- | --- | --- | --- |
| `Scripts/Resources/save_game.gd` | `SaveGame` | `Resource` | The root object written to disk |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | `Resource` | Base values, equipment bonuses, computed totals |
| `Scripts/Resources/game_data.gd` | `GameData` | `Resource` | Lifetime, cross-run statistics |
| `Scripts/Managers/save_manager.gd` | *(autoload `SaveManager`)* | `Node` | Reads/writes `SaveGame` to `user://` |
| `Scripts/Managers/settings_manager.gd` | *(autoload `SettingsManager`)* | `Node` | `ConfigFile` at `user://settings.cfg` — **inert** |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | `Node` | Equipment slots and backpack — see [Inventory](inventory.md) |
| `Scripts/Resources/room_data.gd` | `RoomData` | `Resource` | Moved here from `Scripts/Utility/Generation/`; not part of the save |
| `Scripts/Resources/item_data.gd` | `ItemData` | `Resource` | Item base — see [Inventory](inventory.md) |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` | Item + slot type + stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | *(implicitly `RefCounted`)* | An enum only — **not** a `Resource` |

`room_data.gd` was relocated so every serialisable `Resource` sits together. All
six `Resources/Rooms/*.tres` files and `run_manager.tscn` were repointed and the
script's `.uid` was preserved, so no resource lost its identity.

### The object graph

```
SaveGame                       <- what actually hits the disk
├── version: int = 1           <- never read, and never written to the file either
├── player_stats: PlayerStats  <- pre-instantiated, but nothing ever populates it
│   ├── base_*                 9 exported values, saved
│   ├── bonus_*                9 runtime values, recomputed from equipment
│   ├── total_*                9 computed getters (base + bonus), read-only
│   ├── current_health: float  runtime only, not exported, not saved
│   ├── inventory: Array[EquipmentData]   exported, so it IS saved — but never written
│   └── signal stats_changed   declared, never emitted
└── game_data: GameData        <- populated by GameManager, which has no bridge methods
    ├── play_time: float
    ├── runs_beaten: int
    └── killed_enemies: Dictionary
```

`SaveGame` pre-instantiates both sub-resources (`= PlayerStats.new()` /
`= GameData.new()`), so the manager can write into them without null checks. This
is a plain object graph, not a singleton-per-type pattern — exactly one `SaveGame`
instance is alive at a time, held by `SaveManager`.

## 2. How PlayerStats works

There are **three numbers for every stat**, and only one of them is reachable from
gameplay today.

| Layer | Kind | Set by | Exported? | Saved? |
| --- | --- | --- | --- | --- |
| `base_*` | the character's own value | designer, or a loaded save | yes | yes |
| `bonus_*` | what equipment adds | `update_equipment_bonuses()` | no | no |
| `total_*` | `base_* + bonus_*` | a computed getter | no | no |

The nine stats are `max_health`, `move_speed`, `attack`, `attack_speed`,
`attack_size`, `defence`, `crit_chance`, `crit_multi`, `iframes`.

```gdscript
@export var base_max_health: float = 10.0
@export var base_move_speed: float = 10.0
@export var base_attack: float = 1.0
@export var base_attack_speed: float = 10.0
@export var base_attack_size: float = 1.0
@export var base_defence: float = 1.0
@export var base_crit_chance: float = 10.0
@export var base_crit_multi: float = 1.5
@export var base_iframes: int = 10

var bonus_max_health: float = 0.0
# ... one per stat, all 0.0

var total_max_health: float:
    get: return base_max_health + bonus_max_health
# ... one per stat
```

**Why `total_*` is a getter:** it can never fall out of sync. Changing `base_*` or
calling `update_equipment_bonuses()` is reflected everywhere immediately, with no
"recalculate" step to forget. The cost is that **`total_*` is read-only, and
assigning to it is silently ignored** — no error, no warning. That is exactly why
the dash does nothing; see
[Player → PlayerDash](player.md#playerdash).

### How bonuses are computed

`update_equipment_bonuses(equipped_items: Array[EquipmentData])` is the only
thing that writes `bonus_*`. It **zeroes all nine first**, then accumulates each
item's contribution:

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

The reset-then-accumulate pattern makes this **idempotent**, which matters because
equipping is an action that happens repeatedly. Confirmed: calling it three times
with the same single item still yields `total_attack = 11.0`, not `31.0`.

**This function works.** Earlier documentation claimed it threw because
`EquipmentData` only declared seven differently-named bonuses; `a38d196` fixed
the declarations and all nine names now match exactly. Verified against the real
sword:

```
sword slot_type=1 atk=10.0 atk_spd=1.0
bonus_attack=10.0 bonus_attack_speed=1.0
total_attack=11.0  total_attack_speed=11.0
```

Nothing calls it yet — see [Equipment bonuses](equipment-bonuses.md).

### Three type traps

These are the non-obvious ways this class bites. All confirmed by running it.

**1. `Dictionary.values()` cannot be passed to the typed parameter.**

```gdscript
# FAILS at runtime with a hard error:
stats.update_equipment_bonuses(inventory_manager.equipment.values())

# SCRIPT ERROR: Invalid type in function 'update_equipment_bonuses' in base
# 'Resource (PlayerStats)'. The array of argument 1 (Array) does not have the
# same element type as the expected typed array argument.
```

`Dictionary.values()` returns an untyped `Array`. GDScript does **not** coerce it
to `Array[EquipmentData]`. You must build the typed array yourself. The full
recipe is in [Equipment bonuses](equipment-bonuses.md).

**2. `duplicate()` silently wipes the bonus layer.**

```gdscript
stats.update_equipment_bonuses([sword])
stats.total_attack                     # 11.0
var copy := stats.duplicate(true)
copy.total_attack                      # 1.0  <-- bonuses gone
```

`bonus_*` are plain script variables, not exported properties, so they are not
part of the stored state and do not survive `duplicate()` or a load. Exported
fields **do** survive (`inventory` came through with size 1). The rule this
implies: **after any `duplicate()` or `load_game()`, call
`update_equipment_bonuses()` again before reading anything.**

**3. `total_iframes` is `float` while `base_iframes` and `bonus_iframes` are
`int`.** Verified: `typeof` reports `int`, `int`, `float` respectively. Harmless
today, a latent type bug the moment i-frames are implemented as frame counts.

### Where the stats live at runtime

On the player, as an `@export`ed resource:

```gdscript
# Scripts/Characters/Player/player_script.gd
@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
```

Assigned in `skellington.tscn` to `Resources/Characters/Player/average_skeleton.tres`,
a `PlayerStats` with every field at its default. `Player.get_input()` reads
`player_stats.total_move_speed` directly.

### `PlayerStats` is a shared resource

Because it is `@export`ed and assigned in the scene, two `Player` instances in
one process would share one `PlayerStats`. That has not bitten yet only because
`GameManager` owns exactly one player — but `devroom.tscn` contains its own copy
of the player scene, and room scenes previously did too. After a load, the shared
resource is also swapped for whatever object was in the save file, so the scene's
value and the runtime value diverge with nothing recording it.

### The one stat that is actually used

`total_move_speed` — and nothing else. `Player.get_input()` uses it to scale
horizontal velocity, in both the input and the decelerate branches.

Everything else — `base_max_health` / `current_health`, `base_attack`,
`base_attack_speed`, `base_attack_size`, `base_defence`, `base_crit_chance`,
`base_crit_multi`, `base_iframes` — is declared, saved, loaded, and read by
nothing. There is no health system, no stamina (the stat was removed entirely,
so the dash is free by necessity), no damage application, and no crit rolls
anywhere in the project.

Two writes do happen, and both are bugs:

- `base_max_health` is *incremented* by the player's interact handler — [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- `PlayerDash` *tries* to write movement speed and fails silently — [P5](known-problems.md#p5--the-dash-writes-to-a-read-only-getter).

## 3. The save bridge is duck-typed, and half disabled

`SaveManager` does not know the concrete types of the nodes it talks to. It finds
them **by group** and then probes for methods **by exact string name**:

```gdscript
var player = get_tree().get_first_node_in_group("player")
if player and player.has_method("populate_save_data"):
    player.populate_save_data(current_save.player_stats)
```

This guard is what makes the system fail *silently* rather than loudly: a typo in
the method name, or forgetting to add the methods at all, produces no error — the
block is simply skipped.

**Right now the player half of the bridge does not exist.** Verified headlessly:
`player.has_method("populate_save_data")` returns **`false`**. Both sides are
commented out:

```gdscript
# save_manager.gd
# I think this is not needed as the stats change straight in the PlayerStats
##Populate Player Data
#var player = get_tree().get_first_node_in_group("player")
#if player and player.has_method("populate_save_data"):
    ##player.populate_save_data(current_save.player_stats)
    #print("Saved player stats")

# player_script.gd
#func populate_save_data(stats: PlayerStats) -> void:
    #stats = player_stats
```

The comment's reasoning is wrong: `SaveManager` does not hand the player its own
resource back, it passes `current_save.player_stats`, which on a fresh install is
a completely different object from `average_skeleton.tres`.

The loading half is still there and still aliased:

```gdscript
func load_from_save_data(stats: PlayerStats) -> void:
    player_stats = stats     # aliases, does not copy
```

### The required contract

| Node group | Method | Currently defined? |
| --- | --- | --- |
| `player` | `populate_save_data(stats: PlayerStats)` | ❌ **commented out** |
| `player` | `load_from_save_data(stats: PlayerStats)` | ✅ — but it aliases rather than copies |
| `game_manager` | `populate_save_data(data: GameData)` | ❌ not implemented |
| `game_manager` | `load_from_save_data(data: GameData)` | ❌ not implemented |

Group membership: the groups `player`, `game_manager`, `game_ui` and `pause_menu`
all exist on the relevant scene roots, so the *lookups* succeed. Only the methods
are missing. See
[P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).

### What a working bridge should look like

Copy on the way out, copy on the way in. `duplicate(true)` handles the copy
correctly for every exported field; the bonus layer is derived and should be
recomputed, not copied.

```gdscript
# player_script.gd — write: hand over a snapshot
func populate_save_data(target: PlayerStats) -> void:
    if not player_stats or not target:
        return
    var snapshot := player_stats.duplicate(true) as PlayerStats
    target.base_max_health = snapshot.base_max_health
    target.base_move_speed = snapshot.base_move_speed
    target.base_attack = snapshot.base_attack
    target.base_attack_speed = snapshot.base_attack_speed
    target.base_attack_size = snapshot.base_attack_size
    target.base_defence = snapshot.base_defence
    target.base_crit_chance = snapshot.base_crit_chance
    target.base_crit_multi = snapshot.base_crit_multi
    target.base_iframes = snapshot.base_iframes
    target.inventory = snapshot.inventory.duplicate(true)

# player_script.gd — read: take a copy, never the cached instance
func load_from_save_data(source: PlayerStats) -> void:
    player_stats = source.duplicate(true) as PlayerStats
    player_stats.update_equipment_bonuses(equipped_items_from_inventory())
```

Note the field-by-field copy on the write path rather than
`target = player_stats.duplicate(true)`: `target` is a parameter, so rebinding it
is discarded on return. Copy *into* it. (That mistake is exactly what the old
one-liner made.)

## 4. Using it

### Saving

```gdscript
var ok := SaveManager.save_game(0)   # → user://save_slot_0.tres
```

`save_game(slot)` currently does two things:

1. Looks for `populate_save_data` on the node in the `game_manager` group and
   calls it with `current_save.game_data` if present. `GameManager` has no such
   method, so **nothing happens**.
2. `ResourceSaver.save(current_save, "user://save_slot_%d.tres" % slot)` and
   returns `true` on `OK`, otherwise `push_error`s and returns `false`.

The player step was removed entirely. So the file is written from whatever
`SaveGame.new()` allocated.

Slots are just an `int` you choose; the filename is
`user://save_slot_<slot>.tres` and is **not validated** — pass `99` and you get
`save_slot_99.tres`, pass `-1` and you get `save_slot_-1.tres`.

### Loading

```gdscript
var ok := SaveManager.load_game(0)
```

1. `ResourceLoader.exists(path)` — if missing, `push_warning` and return `false`.
2. `ResourceLoader.load(path, "", CACHE_MODE_REPLACE)`. `CACHE_MODE_REPLACE` is
   deliberate: without it Godot returns the *already-cached* resource and a second
   load of the same slot would silently return stale data.
3. If the result `is SaveGame`, it becomes `current_save`, and
   `load_from_save_data` is called on the player node.
4. Otherwise `push_warning("Something failed")` — a message that names neither the
   path nor the reason.

Both functions are null-guarded and method-guarded, so they are safe to call when
the player or manager is absent.

### Where the files go

`user://` is per-project, per-machine, and not synced anywhere.

| Platform | Path |
| --- | --- |
| Linux | `~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_0.tres` |
| Windows | `%APPDATA%\Godot\app_userdata\NumbersGoUp\save_slot_0.tres` |
| macOS | `~/Library/Application Support/Godot/app_userdata/NumbersGoUp/save_slot_0.tres` |

Saves are stored as **text** resources, so they are human-readable and diffable —
handy for debugging, at the cost of size and no obfuscation.

### The on-disk format

A real save file looks like this. **Note what is absent:** no `version`, no
timestamp, no build identifier.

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
base_max_health = 166.0

[resource]
script = ExtResource("3_tomde")
player_stats = SubResource("Resource_hrive")
game_data = SubResource("Resource_17uli")
```

That `base_max_health = 166.0` is a genuine file from a development machine, and
it is the debug interact handler's doing — 10.0 default plus 5 per `E` press.

`equipment_data.gd` appears as an `ext_resource` in **every** save file even
though no `EquipmentData` is referenced. Godot writes script dependencies for the
whole class, not per-instance. Likewise `average_skeleton.tres` carries a stray
`ext_resource` to `equipment_data.gd` that it does not use.

### There is no UI for any of this

Exactly one real call site, and it is not an affordance a user can reason about:

```gdscript
# Scripts/UI/pause_menu.gd
func _on_quit_button_pressed() -> void:
    if RunManager.is_run_active:
        show_warning()
    SaveManager.save_game(1)
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

The **load** side is worse than having no UI — it happens without any user action
at all, from `Player._ready()`:

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    SaveManager.load_game(1)
```

That hardcoded slot `1` matches the pause menu's hardcoded write, so save/load
*appears* to round-trip. It does not. A third, undocumented call site also exists:
`R` reloads the scene, which re-runs `Player._ready()` and triggers another
`load_game(1)`.

Any save UI you add has to deal with all three. And read
[Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle)
first: a menu that both *contains* the player and *points back at* the save file
holder is exactly how this project got into a `Parse Error: Busy` state once.

## 5. How to add a stat

Essentially a one-place change.

1. **Add the three layers to `PlayerStats`** (`Scripts/Resources/player_stats.gd`):

   ```gdscript
   @export var base_luck: float = 1.0     # exported, saved, designer-tunable
   var bonus_luck: float = 0.0            # runtime, recomputed from equipment
   var total_luck: float:                 # read-only getter
       get: return base_luck + bonus_luck
   ```

   `base_*` reaches the save file for free, because `PlayerStats` is an
   `@export`ed property of `SaveGame` and Godot serialises every exported field
   that differs from its default. `bonus_*` and `total_*` never need saving.

2. **Read it through `player_stats`.** Gameplay goes via
   `player.player_stats.total_luck`, never via a copy on the player.

3. **If equipment should affect it,** add a **matching** field name to
   `EquipmentData` **and** an accumulation line to `update_equipment_bonuses()`.
   The names must match exactly. They all do today; keep them that way.

4. **Do not try to write a `total_*`.** Assignment is silently ignored. A
   *temporary* modifier (a dash boost, a debuff) needs its own multiplier field,
   not a stat write — writing `base_*` would be saved and would turn a dash into a
   permanent upgrade. See [Player → PlayerDash](player.md#playerdash).

5. **If it is a transient value rather than a character property** — current
   health, a cooldown, a buff timer — it does not belong in `PlayerStats` at all,
   or it will be saved. `current_health` is the cautionary example: it lives there,
   is not exported, is never saved, and is initialised to a hardcoded `10.0`
   rather than from `base_max_health`. See
   [P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

The saving is only really automatic once
[the bridge is fixed](known-problems.md#p3--the-save-system-never-writes-player-stats).
Until then, verify your stat actually reaches the file rather than assuming it.

### Adding a lifetime stat

`GameData` works the same way, except the bridge methods belong on
`GameManager`, which does not have them:

```gdscript
# Scripts/Managers/game_manager.gd
func populate_save_data(data: GameData) -> void:
    data.play_time = accumulated_play_time
    data.killed_enemies = killed_enemies.duplicate()

func load_from_save_data(data: GameData) -> void:
    ...
```

`SaveManager` already looks for exactly those two names on the `game_manager`
group node, so nothing in the save layer needs to change. See
[GameData is never populated](#6-gamedata-is-never-populated).

Note that `runs_beaten` has no possible producer yet, because there is no code
path that completes a run — the boss room repeats forever. Fix the win condition
before wiring the counter, or there will be nothing to count.

### Bumping the version

`SaveGame.version` is an `int` that is **neither written to the file nor read
back**. Until validation exists, changing `PlayerStats`'s field set will mis-load
old saves: renamed fields reset to defaults, removed fields are dropped, and new
fields take defaults — all without any error.

The minimum viable fix is to set `version` to a value that **differs from the
default** (so Godot actually serialises it) and compare it in `load_game()`
before applying the data.

## 6. GameData is never populated

`SaveManager` looks for `populate_save_data` / `load_from_save_data` on the node
in the `game_manager` group. The group **is** on the `GameManager` scene root, so
the lookup succeeds — but `Scripts/Managers/game_manager.gd` defines neither
method. Both `has_method` checks fail and `GameData` stays at its defaults
forever.

Consequently `play_time`, `runs_beaten` and `killed_enemies` are pure
declarations, and the `game_data` sub-resource in every save file is empty. This
is the largest remaining gap in the save layer and it is what would make the pause
menu's Quit button meaningful across sessions.

Run progress is **not** part of the save at all — see
[P4](known-problems.md#p18--run-progress-is-not-part-of-the-save).

## 7. Settings

`SettingsManager` is a separate, smaller system backed by `ConfigFile` rather than
`Resource`:

```gdscript
const SETTINGS_PATH := "user://settings.cfg"

func _ready() -> void:
    load_settings()
```

Sections written are `audio/master_volume` and `graphics/fullscreen`. The file is
created on first run only, when `config.load()` fails and `load_settings()` falls
back to `save_settings()`.

**It does nothing.** `save_settings()` takes no parameters and unconditionally
writes hardcoded `0.8` and `true`. `load_settings()` reads both values into
locals and then stops at the comment `# Apply loaded values to AudioServer /
DisplayServer here`. Nothing is ever applied, no menu button calls it (both menus
print `"No Settings Yet"`), and the defaults it *writes* (`0.8` / `true`)
contradict the fallbacks it *reads* (`1.0` / `false`).

Treat it as scaffolding: the file format and lifecycle are settled, the behaviour
is not. Any future "apply on boot" code must not trust the file's contents, and
the two default sets should be collapsed into one constant. See
[P6](known-problems.md#p6--settingsmanager-is-entirely-inert).

## 8. Suggested order of work

**This section is superseded by [Fixing the save system](fixing-saving.md)**, which
covers the same ground with full code and a verification procedure. In brief:

1. **Restore the bridge** — make `populate_save_data` copy field by field into
   `current_save.player_stats`, re-enable the call in `save_manager.gd`, and make
   `load_from_save_data` `duplicate()` instead of alias. Closes
   [P3](known-problems.md#p3--the-save-system-never-writes-player-stats) and
   [P10](known-problems.md#p8--player-and-savemanager-share-one-playerstats-object-after-a-load)
   together; fixing one alone leaves the round trip broken.
2. **Delete the two debug lines in the interact handler.** Two lines, and it stops
   corrupting real save data.
3. **Recompute `bonus_*` after every load** — `duplicate()` wipes them.
4. **Serialise and validate `version`** before any more field renames. This is the
   one step that invalidates existing saves, so do it once, deliberately.
5. **Snapshot into a fresh `SaveGame`** per save, so slots stop aliasing each
   other.
6. **Move the load out of `Player._ready()`** and behind an explicit menu choice.
7. **Decide whether `current_health` is a cache or the source of truth** before a
   health system is built on top of it.
8. **Add the two `GameManager` bridge methods** — after the win condition exists.

The load checks in
[Getting started](getting-started.md#verifying-the-project-still-loads) will not
catch any of items 1–7.
