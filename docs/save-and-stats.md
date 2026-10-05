# Save system & player stats

The save system **works**. Stats round-trip, `GameData` is populated, slots do
not alias each other, and a version mismatch is refused loudly instead of silently
resetting every field.

Three things up front, because they are the ones that shape everything else:

1. **There is exactly one save slot**, hardcoded as `1` in two places. There is
   no "new game" choice and no picker. See [One slot, by design](#one-slot-by-design).
2. **A version mismatch erases the save.** `SaveGame.CURRENT_VERSION` is `4`;
   a file with any other version is refused on load and then overwritten by the
   next save. There is no migration path. See
   [Version gate](#version-gate-and-what-it-does-to-your-players).
3. **`PlayerStats` has three numbers per stat and only one is reachable from
   gameplay.** `total_move_speed` is read by movement; the other nine are
   declared, saved, loaded, and read by nothing — including `total_attack`, which
   the combat layer would need but does not use. See [Combat](combat.md).

Everything that does not work is listed in
[Known problems](known-problems.md).

---

## 1. What the system is made of

| File | Class | Extends | Role |
| --- | --- | --- | --- |
| `Scripts/Resources/save_game.gd` | `SaveGame` | `Resource` | The root object written to disk |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | `Resource` | Base values, equipment bonuses, computed totals |
| `Scripts/Resources/game_data.gd` | `GameData` | `Resource` | Lifetime, cross-run statistics |
| `Scripts/Managers/save_manager.gd` | *(autoload `SaveManager`)* | `Node` | Reads/writes `SaveGame` to `user://` |
| `Scripts/Managers/settings_manager.gd` | *(autoload `SettingsManager`)* | `Node` | `ConfigFile` at `user://settings.cfg` — **inert** |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | `Node` | Equipment slots and backpack — see [Finishing the inventory](inventory.md) |
| `Scripts/Resources/item_data.gd` | `ItemData` | `Resource` | Item base |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` | Item + slot type + stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | *(implicitly `RefCounted`)* | An enum only — **not** a `Resource` |

### The object graph

```
SaveGame                       <- what actually hits the disk
├── version: int = 4           <- written to the file, checked on load
├── player_stats: PlayerStats  <- populated by Player.populate_save_data()
│   ├── base_*                 10 exported values, saved
│   ├── bonus_*                10 runtime values, recomputed from equipment
│   ├── total_*                10 computed getters (base + bonus), read-only
│   ├── current_health: float  runtime only, not exported, not saved
│   ├── inventory: Array[EquipmentData]   exported, so it IS saved — but never written
│   └── (no signal — see P22)
└── game_data: GameData        <- populated by GameManager
    ├── play_time: float
    ├── runs_beaten: int       <- no producer exists
    ├── enemies_killed_amount: int
    └── enemies_killed_dict: Dictionary   <- never written by anything
```

`SaveGame` pre-instantiates both sub-resources (`= PlayerStats.new()` /
`= GameData.new()`), so the manager can write into them without null checks.
This is a plain object graph, not a singleton-per-type pattern — exactly one
`SaveGame` instance is alive at a time, held by `SaveManager`.

`PlayerStats.current_health` is **not** the player's health. The player's real
hit points live in `HealthComponent.current_health`, a separate runtime value with
no connection to the stat block. See [Combat](combat.md).

---

## 2. How PlayerStats works

There are **three numbers for every stat**, and only one of them is reachable
from gameplay today.

| Layer | Kind | Set by | Exported? | Saved? |
| --- | --- | --- | --- | --- |
| `base_*` | the character's own value | designer, or a loaded save | yes | yes |
| `bonus_*` | what equipment adds (or a transient modifier) | `update_equipment_bonuses()`, `PlayerDash` | no | no |
| `total_*` | `base_* + bonus_*` | a computed getter | no | no |

The ten stats are `max_health`, `move_speed`, `attack`, `attack_speed`,
`attack_size`, `defence`, `crit_chance`, `crit_multi`, `iframes`, `life_steal`.
`life_steal` was added in `5659325`.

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
@export var base_life_steal: float = 0.0

var bonus_max_health: float = 0.0
# ... one per stat, all 0.0

var total_max_health: float:
    get: return base_max_health + bonus_max_health
# ... one per stat

@export var inventory: Array[EquipmentData] = []
```

**Why `total_*` is a getter:** it can never fall out of sync. Changing `base_*` or
calling `update_equipment_bonuses()` is reflected everywhere immediately, with no
"recalculate" step to forget. The cost is that **`total_*` is read-only, and
assigning to it is silently ignored** — no error, no warning. That is exactly why
the dash used to do nothing. **Verified:** `total_attack = 999.0` on a stat reading
`42.0` leaves it at `42.0`; `bonus_attack = 10.0` then makes it read `11.0`.

`bonus_*` is also the layer the **dash** writes to, which is the correct place for
a transient modifier: it is neither saved nor wiped by `duplicate(true)`. See
[Player → PlayerDash](player.md#playerdash).

### How bonuses are computed

`update_equipment_bonuses(equipped_items: Array[EquipmentData])` is the only
thing that writes `bonus_*` from equipment. It **zeroes all ten first**, then
accumulates each item's contribution:

```gdscript
func update_equipment_bonuses(equipped_items: Array[EquipmentData]) -> void:
    bonus_max_health = 0.0
    # ... all ten reset to 0.0

    for item in equipped_items:
        if item:
            bonus_max_health += item.bonus_max_health
            # ... etc
```

The reset-then-accumulate pattern makes this **idempotent**, which matters
because equipping is an action that happens repeatedly.

It is called from exactly two places, both in `player_script.gd`:
`_on_inventory_changed()`, which is connected to `InventoryManager.stats_changed`
and also invoked by hand after a load. See
[Finishing the inventory → the wiring](inventory.md#the-wiring-to-stats).

**Note the zeroing hazard:** because this resets `bonus_move_speed`, equipping any
item *during* a dash silently cancels the dash boost. If you add a second consumer
of `bonus_*`, decide which one wins.

### Three type traps

These are the non-obvious ways this class bites.

**1. `Dictionary.values()` cannot be passed to the typed parameter.**

```gdscript
# FAILS at runtime with a hard error:
stats.update_equipment_bonuses(inventory_manager.equipment.values())

# SCRIPT ERROR: Invalid type in function 'update_equipment_bonuses' in base
# 'Resource (PlayerStats)'. The array of argument 1 (Array) does not have the
# same element type as the expected typed array argument.
```

`Dictionary.values()` returns an untyped `Array`. GDScript does **not** coerce it
to `Array[EquipmentData]`. `InventoryManager.get_equipped_items()` exists to build
the typed array properly — do not bypass it.

**2. `duplicate()` silently wipes the bonus layer.**

```gdscript
stats.update_equipment_bonuses([sword])
stats.total_attack                     # 11.0
var copy := stats.duplicate(true)
copy.total_attack                      # 1.0  <-- bonuses gone
```

`bonus_*` are plain script variables, not exported properties, so they are not
part of the stored state and do not survive `duplicate()` or a load. Exported
fields **do** survive. The rule this implies: **after any `duplicate()` or
`load_game()`, call `update_equipment_bonuses()` again before reading anything.**
`Player._ready()` and `load_from_save_data()` both do this.

**3. `total_*` is read-only.** Covered above. This is the same class of silent
failure as trap 1 being a loud one — know which is which before you spend an hour
on it.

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

Because it is `@export`ed and assigned in the scene, two `Player` instances in one
process share one `PlayerStats`. `devroom.tscn` contains its own copy of the player
scene, so loading it alongside `game_manager.tscn` gives you two players sharing
one stat block. After a load, the shared resource is also swapped for whatever
object was in the save file, so the scene's value and the runtime value diverge
with nothing recording it.

### The stats that are actually used

| Stat | Read by |
| --- | --- |
| `total_move_speed` | `Player.get_input()` — and `PlayerDash` raises it via `bonus_move_speed` |
| `total_attack` | **nothing** — `Attack.damage` is a hardcoded `1` |

Everything else — `max_health`, `attack_speed`, `attack_size`, `defence`,
`crit_chance`, `crit_multi`, `iframes`, `life_steal` — is declared, saved, loaded,
and read by nothing. There is no crit roll anywhere in the project.

One write to a stat happens outside the save layer, and it is a bug:
`base_max_health` is *incremented* by the player's interact handler on every `E`
press, and saved. See
[P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).

---

## 3. The save bridge is duck-typed

`SaveManager` does not know the concrete types of the nodes it talks to. It finds
them **by group** and then probes for methods **by exact string name**:

```gdscript
var player = get_tree().get_first_node_in_group("player")
if player and player.has_method("populate_save_data"):
    player.populate_save_data(snapshot.player_stats)
```

**Both halves of the bridge exist and both work.** `Player` and `GameManager`
both define `populate_save_data` / `load_from_save_data`.

| Node group | Method | Defined? |
| --- | --- | --- |
| `player` | `populate_save_data(target: PlayerStats)` | ✅ copies field by field |
| `player` | `load_from_save_data(source: PlayerStats)` | ✅ `duplicate()`s, then recomputes bonuses |
| `game_manager` | `populate_save_data(data: GameData)` | ✅ |
| `game_manager` | `load_from_save_data(data: GameData)` | ✅ |

**Verified** by instantiating `game_manager.tscn` and calling the bridge: two
consecutive `populate_save_data()` calls into two fresh `SaveGame` objects produce
two distinct snapshots, both at `version = 4`.

### The write path

```gdscript
# Scripts/Characters/Player/player_script.gd
func populate_save_data(target: PlayerStats) -> void:
    if player_stats == null or target == null or target == player_stats:
        print("No save written, something is missing")
        return
    #NOTE: If adding new stats to the player_stats.gd, they need to be added here aswell
    target.base_max_health   = player_stats.base_max_health
    target.base_move_speed   = player_stats.base_move_speed
    target.base_attack       = player_stats.base_attack
    target.base_attack_speed = player_stats.base_attack_speed
    target.base_attack_size  = player_stats.base_attack_size
    target.base_defence      = player_stats.base_defence
    target.base_crit_chance  = player_stats.base_crit_chance
    target.base_crit_multi   = player_stats.base_crit_multi
    target.base_iframes      = player_stats.base_iframes
    target.base_life_steal   = player_stats.base_life_steal
    target.inventory         = player_stats.inventory.duplicate(true)
```

Two things to notice. First, **field by field, not
`target = player_stats.duplicate(true)`** — `target` is a parameter, so rebinding
it is discarded on return; the copy has to go *into* the argument. Being explicit
also means a stat you forget to copy is visible in review. Second, **`bonus_*` is
deliberately not copied**: it is derived state, recomputed from equipment on load.

The comment at the top is load-bearing. **Adding a stat means adding a line
here** — see [How to add a stat](#5-how-to-add-a-stat).

`target.inventory` is copied faithfully but **nothing ever writes to
`player_stats.inventory`**, so it is always empty in both directions. See
[P17](known-problems.md#p17--equipment-is-not-saved).

### The read path

```gdscript
func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        print("Save not loaded. No source in load_from_save_data.")
        return
    player_stats = source.duplicate(true) as PlayerStats
    _on_inventory_changed()      # duplicate() wiped bonus_*; put them back
```

`duplicate()` is what breaks the alias. Without it, `player.player_stats` *is*
`current_save.player_stats`, and saving to slot 2 would write slot 1's values.

Note the **rebinding of `player_stats`**. That means `player.player_stats` stops
being `average_skeleton.tres` after any successful load — the scene's exported
resource and the live object are now different. Anything that captured a reference
to the scene's resource earlier (such as
`InventoryManager.player_stats`, see
[P45](known-problems.md#p45--inventorymanager-carries-two-dead-stale-onready-back-references))
now points at a discarded object.

### GameData

```gdscript
# Scripts/Managers/game_manager.gd
func _process(delta: float) -> void:
    accumulated_play_time += delta

func populate_save_data(data: GameData) -> void:
    data.play_time = accumulated_play_time
    data.enemies_killed_amount = enemies_killed_amount
    data.enemies_killed_dict = enemies_killed_dict.duplicate()

func load_from_save_data(data: GameData) -> void:
    accumulated_play_time = data.play_time
    enemies_killed_amount = data.enemies_killed_amount
    enemies_killed_dict = data.enemies_killed_dict.duplicate()
```

**Verified** against a real save written from the live world on this machine:

```ini
[sub_resource type="Resource" id="Resource_0phfy"]
script = ExtResource("1_0phfy")
play_time = 4.144059000000002

[resource]
script = ExtResource("4_hrive")
version = 4
```

Two caveats:

- **`runs_beaten` has no producer.** It stays `0` in every save, because there is
  no code path that completes a run — the boss room repeats forever. See
  [P20](known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).
- **`enemies_killed_amount` and `enemies_killed_dict` have no producers either.**
  `GameManager.enemies_killed()` increments the counter and nothing calls it; the
  dictionary is only ever written by hand. Both are absent from the save above.
- **`game_manager.game_data`** is an `@export`ed `GameData` pointing at
  `Resources/game_data.tres`, and **nothing reads or writes it**. The real source
  of truth is the three plain vars on the node. The export is a leftover and
  should be deleted. See
  [P46](known-problems.md#p46--gamemanagergame_data-is-an-unused-export).

---

## 4. Using it

### Saving

```gdscript
var ok := SaveManager.save_game(1)   # -> user://save_slot_1.tres
```

```gdscript
func save_game(slot: int) -> bool:
    # Snapshot into a fresh object rather than mutating whatever was loaded.
    var snapshot := SaveGame.new()
    snapshot.version = SaveGame.CURRENT_VERSION

    var player = get_tree().get_first_node_in_group("player")
    if player and player.has_method("populate_save_data"):
        player.populate_save_data(snapshot.player_stats)
        print("Saved player stats")

    var game_manager = get_tree().get_first_node_in_group("game_manager")
    if game_manager and game_manager.has_method("populate_save_data"):
        game_manager.populate_save_data(snapshot.game_data)

    current_save = snapshot
    return ResourceSaver.save(snapshot, SAVE_PATH_FORMAT % slot) == OK
```

Snapshotting into a fresh `SaveGame` each time is what stops slots aliasing each
other: nothing that was loaded is ever mutated. **Verified** — after
`load_game(94)`, mutating the player, then `save_game(95)`, slot 94 on disk still
reads the pre-mutation values.

The `print("Saved player stats")` on the write path and the matching
`print("loaded player stats")` on the read path are the only diagnostics, and
both go to the engine log rather than `DebugUI`.

### Loading

```gdscript
var ok := SaveManager.load_game(1)
```

1. `ResourceLoader.exists(path)` — if missing, `push_warning("No save at: …")` and
   return `false`.
2. `ResourceLoader.load(path, "", CACHE_MODE_REPLACE)`. `CACHE_MODE_REPLACE` is
   deliberate: without it Godot returns the *already-cached* resource and a second
   load of the same slot would silently return stale data.
3. If the result is not a `SaveGame`, `push_warning("Not a SaveGame: …")` and return
   `false`.
4. **Version gate** — if `res.version != SaveGame.CURRENT_VERSION`, warn and return
   `false` without applying anything.
5. Apply: `current_save = res`, then `load_from_save_data` on the player and on the
   game manager.

Both functions are null-guarded and method-guarded, so they are safe to call when
the player or manager is absent.

### One slot, by design

There is **one** save slot. `SAVE_PATH_FORMAT` is `"user://save_slot_%d.tres"` and
both call sites pass `1`:

| Call site | Context |
| --- | --- |
| `Player._ready()` | `SaveManager.load_game(1)` |
| `PauseMenu._on_quit_button_pressed()` | `SaveManager.save_game(1)` — skipped on the warning path |

Multiple saves are not implemented and are not planned right now. That is a
deliberate choice, not an oversight, and converting later is cheap:

- The filename template is already parameterised, so the path is not the work.
- `save_game()` already builds a fresh snapshot, so slots will not alias.
- What is missing is only a caller: a slot picker in the main menu that calls
  `load_game(n)` before entering the world.

What you would need to move the load out of `Player._ready()` — which currently
means there is no "new game" path, and the load re-fires on every player spawn
including the `R` reload key — is covered under
[Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).
A save menu that both *contains* the player and *points back at* the save holder is
exactly how this project got into a `Parse Error: Busy` state once.

### Version gate, and what it does to your players

```gdscript
# Scripts/Resources/save_game.gd
const CURRENT_VERSION := 4
@export var version: int = 1     # deliberately != CURRENT_VERSION, so it is written

func _init() -> void:
    version = CURRENT_VERSION
```

The default is deliberately different from the constant, because Godot omits
default-valued properties from `.tres` output. **Verified:** a real save contains
`version = 4`, which the previous format never did.

The gate in `load_game()` is:

```gdscript
if res.version != SaveGame.CURRENT_VERSION:
    push_warning("Save at %s is version %d, expected %d — discarding"
        % [file_path, res.version, SaveGame.CURRENT_VERSION])
    return false
```

**What this means in practice: bump the version and every existing save is
destroyed.** There is no migration path, and the sequence is:

1. `load_game()` refuses the file and warns. **Verified.**
2. The file is left on disk — it is not deleted at this point. **Verified.**
3. The player carries on with the scene's default stats, because
   `Player._ready()` treats a failed load as "nothing to apply".
4. The next time you quit from the pause menu, `save_game(1)` writes a fresh
   snapshot **over the top of it**. That is the erasure.

So shipping a `CURRENT_VERSION` bump means every existing player loses progress on
their next session. Do it once, deliberately, and treat it as a
content-incompatibility event rather than a routine field change. If you ever need
old saves to survive, the work is a migration function keyed on the loaded
`version`, called before `load_from_save_data` — not a bigger `CURRENT_VERSION`.

### Where the files go

`user://` is per-project, per-machine, and not synced anywhere.

| Platform | Path |
| --- | --- |
| Linux | `~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_1.tres` |
| Windows | `%APPDATA%\Godot\app_userdata\NumbersGoUp\save_slot_1.tres` |
| macOS | `~/Library/Application Support/Godot/app_userdata/NumbersGoUp/save_slot_1.tres` |

Saves are stored as **text** resources, so they are human-readable and diffable —
handy for debugging, at the cost of size and no obfuscation.

### The on-disk format

**Verified** — the real save on this machine, abbreviated:

```ini
[gd_resource type="Resource" script_class="SaveGame" format=3]

[ext_resource type="Script" path="res://Scripts/Resources/game_data.gd" id="1_0phfy"]
[ext_resource type="Script" path="res://Scripts/Resources/equipment_data.gd" id="2_ycx54"]
[ext_resource type="Script" path="res://Scripts/Resources/player_stats.gd" id="3_17uli"]
[ext_resource type="Script" path="res://Scripts/Resources/save_game.gd" id="4_hrive"]

[sub_resource type="Resource" id="Resource_0phfy"]
script = ExtResource("1_0phfy")
play_time = 4.144059000000002

[sub_resource type="Resource" id="Resource_ycx54"]
script = ExtResource("3_17uli")
base_max_health = 125.0

[resource]
script = ExtResource("4_hrive")
version = 4
player_stats = SubResource("Resource_ycx54")
game_data = SubResource("Resource_0phfy")
```

Note what is absent: no timestamp, no build identifier, no run progress, no
equipment. And `base_max_health = 125.0` against a default of `10.0` is the debug
`E` handler's doing — 5 per press, so 23 presses — which makes that one corruption
rather than a save. See
[P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).

`equipment_data.gd` appears as an `ext_resource` in **every** save file even
though no `EquipmentData` is referenced, because Godot writes script dependencies
for the whole class rather than per instance. Likewise `average_skeleton.tres`
carries a stray `ext_resource` to `equipment_data.gd` that it does not use.

### There is no UI for any of this

Exactly one real call site, and it is not an affordance a user can reason about —
the pause menu's Quit button, and only when no run is in progress. The **load**
side happens with no user action at all, from `Player._ready()`. A third,
undocumented call site also exists: `R` reloads the scene, which re-runs
`Player._ready()` and loads again.

Any save UI you add has to deal with all three.

---

## 5. How to add a stat

Three places, and missing the third throws.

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

2. **Add a line to `Player.populate_save_data()`.** It copies field by field, so
   a new `base_*` is not saved until you do. There is a `#NOTE` on the function
   saying so.

3. **If equipment should affect it,** add a **matching** field name to
   `EquipmentData` **and** a reset line and an accumulation line to
   `update_equipment_bonuses()`. The names must match exactly. They all do today —
   ten of ten.

Then **bump `SaveGame.CURRENT_VERSION`.** A new `base_*` field loads as its default
out of an old save without any error, which is a silent stat reset. See
[Version gate](#version-gate-and-what-it-does-to-your-players).

Two more rules:

4. **Do not try to write a `total_*`.** Assignment is silently ignored. A
   *temporary* modifier — a dash boost, a debuff — belongs in `bonus_*`, which is
   exactly what `PlayerDash` now does. Writing `base_*` instead would be saved and
   would turn a dash into a permanent upgrade. See
   [Player → PlayerDash](player.md#playerdash).

5. **If it is a transient value rather than a character property** — current
   health, a cooldown, a buff timer — it does not belong in `PlayerStats` at all,
   or it will be saved. `current_health` is the cautionary example: it lives
   there, is not exported, is never saved, is initialised to a hardcoded `10.0`
   rather than from `base_max_health`, and is not what the game actually reads for
   health. See
   [P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned)
   and [Combat](combat.md).

---

## 6. Settings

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

**It does nothing.** `save_settings()` takes no parameters and unconditionally writes
hardcoded `0.8` and `true`. `load_settings()` reads both values into locals — both
carrying `@warning_ignore("unused_variable")` — and then stops at the comment
`# Apply loaded values to AudioServer / DisplayServer here`. Nothing is ever
applied, no menu button calls it (both menus print `"No Settings Yet"`), and the
defaults it *writes* (`0.8` / `true`) contradict the fallbacks it *reads*
(`1.0` / `false`).

Treat it as scaffolding: the file format and lifecycle are settled, the behaviour
is not. Any future "apply on boot" code must not trust the file's contents, and the
two default sets should be collapsed into one constant. See
[P6](known-problems.md#p6--settingsmanager-is-entirely-inert).

---

## 7. Remaining gaps in this layer

- **Run progress is not saved.** `RunManager.current_depth` and `current_room` are
  not in `GameData` and `RunManager` has no bridge. Quitting at depth 7 writes a
  valid save that puts you back in the hub at depth 1. See
  [P18](known-problems.md#p18--run-progress-is-not-part-of-the-save).
- **Equipment is not saved.** `PlayerStats.inventory` is the only carrier on the
  save path and nothing writes it. See
  [Finishing the inventory → persistence](inventory.md#step-4--populate-playerstatsinventory-and-save-equipment).
- **There is no new-game path.** See [One slot, by design](#one-slot-by-design).
- **The bridge cannot tell a no-op from a no-op that works.** The `has_method`
  guard reports whether a method exists, not whether it does anything. Both
  methods exist and work today; the contract is still unenforced. See
  [P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).
- **Health is not saved**, and not modelled in the stat block at all. See
  [Combat](combat.md).