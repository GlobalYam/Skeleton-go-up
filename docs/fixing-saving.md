# Fixing the save system

A practical, ordered guide to making saving work in the **current** system —
`SaveGame` / `PlayerStats` / `GameData` driven by the `SaveManager` autoload,
with the player bridge commented out on both sides.

**Nothing here is applied.** No code in this repository has been changed; this is
a plan. The problem register is in
[Known problems](known-problems.md#p3--the-save-system-never-writes-player-stats).

---

## The bug, in one paragraph

`Player.populate_save_data()` does not exist — it is commented out in
`player_script.gd` — and `SaveManager.save_game()` no longer looks for it. So when
you quit, `ResourceSaver.save()` serialises the `SaveGame` object that
`SaveManager` allocated at boot, whose `player_stats` has never been written to.
The result is a file that loads without error, reports success, and resets every
stat to its default. **Verified** on a fresh install: set `base_max_health = 55`
and `base_attack = 12`, call `save_game(98)`, and the file contains neither field.

```
[gd_resource type="Resource" script_class="SaveGame" format=3]
...
[sub_resource type="Resource" id="Resource_hiacr"]
script = ExtResource("4_28ut8")      # <- no fields set at all
```

There are **four** distinct defects behind this. Fixing any one alone leaves
saving broken.

| # | Defect | File |
| --- | --- | --- |
| 1 | The bridge method is commented out | `player_script.gd` |
| 2 | The call site is commented out | `save_manager.gd` |
| 3 | Load *aliases* the save object instead of copying | `player_script.gd` |
| 4 | `version` is never written or validated | `save_game.gd`, `save_manager.gd` |

Defects 1 and 2 must be fixed together. Defect 3 must be fixed at the same time,
because it is the reason the bug was invisible on machines that already had a
save — and leaving it in place will make your fix look like it worked when it did
not.

---

## Why the existing comment's reasoning is wrong

```gdscript
# I think this is not needed as the stats change straight in the PlayerStats
```

The assumption is that the player writes into `PlayerStats` and the save manager
shares that object. It does not. `SaveManager` holds a **separate** `SaveGame`
whose `player_stats` was constructed by `SaveGame.new()`. On a fresh install the
two are different objects:

```
[player_stats object = (res://Resources/Characters/Player/average_skeleton.tres):<Resource#…>]
[SaveManager.current_save.player_stats = ():<Resource#…>]
[SAME? false]
```

`average_skeleton.tres` is the scene's on-disk resource. The save's copy is
anonymous and in memory. Mutating one does nothing to the other.

There *was* a period where it appeared to work: `load_from_save_data()` aliased
the save object into the player, so after one successful load the two became the
same instance and `save_game()` happened to write live data. That accident died
with the call site. Do not rely on it, and do not restore it.

---

## Step 1 — restore the bridge, copying on both sides

### The write path

`populate_save_data` receives `SaveManager.current_save.player_stats` as a
**parameter**. Rebinding the parameter does nothing, so the copy must go *into*
the argument. This is the exact mistake the old one-liner made.

```gdscript
# Scripts/Characters/Player/player_script.gd

func populate_save_data(target: PlayerStats) -> void:
    if player_stats == null or target == null or target == player_stats:
        return

    # Explicit, field by field. `bonus_*` is derived state and is deliberately
    # not copied - it is recomputed from equipment on load.
    target.base_max_health   = player_stats.base_max_health
    target.base_move_speed   = player_stats.base_move_speed
    target.base_attack       = player_stats.base_attack
    target.base_attack_speed = player_stats.base_attack_speed
    target.base_attack_size  = player_stats.base_attack_size
    target.base_defence      = player_stats.base_defence
    target.base_crit_chance  = player_stats.base_crit_chance
    target.base_crit_multi   = player_stats.base_crit_multi
    target.base_iframes      = player_stats.base_iframes
    target.inventory         = player_stats.inventory.duplicate(true)
```

Why field by field rather than `target = player_stats.duplicate(true)`:

- `target` is a parameter. Assigning to it is discarded on return — that is the
  original bug. You would need `target.base_…` on every line regardless.
- Being explicit means a stat you forget to copy is visible in review. Adding a
  tenth stat means adding a tenth line, which is a deliberate act.
- `bonus_*` must **not** be copied. Those are recomputed from equipment, and
  `duplicate()` does not carry them anyway (see below).

`current_health` is not copied either. It is not exported, never saved, and there
is no health system yet. See
[P15](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

### The read path

```gdscript
func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        return
    player_stats = source.duplicate(true) as PlayerStats
```

`duplicate()` is what breaks the alias. Without it, `player.player_stats` *is*
`current_save.player_stats`, and:

- `save_game(2)` after `load_game(1)` writes slot 1's values into slot 2.
- Mutating the player mutates the resource cache, so the debug `E` handler's
  `base_max_health += 5` leaks into unrelated saves.

### Re-enable the call site

```gdscript
# Scripts/Managers/save_manager.gd
func save_game(slot: int) -> bool:
    var player = get_tree().get_first_node_in_group("player")
    if player and player.has_method("populate_save_data"):
        player.populate_save_data(current_save.player_stats)

    var game_manager = get_tree().get_first_node_in_group("game_manager")
    if game_manager and game_manager.has_method("populate_save_data"):
        game_manager.populate_save_data(current_save.game_data)

    var file_path = SAVE_PATH_FORMAT % slot
    var error = ResourceSaver.save(current_save, file_path)
    ...
```

`current_save.player_stats` and `.game_data` are pre-instantiated by
`SaveGame.new()`, so there are no null checks to add.

---

## Step 2 — recompute the bonus layer after every load

This is the step that is easy to miss, and it is why a save can round-trip the
base stats perfectly while equipment still does nothing.

`bonus_*` are plain script variables, not exported properties, so they are not
part of a resource's stored state. **Verified:**

```
before dup: total_attack=11.0  bonus_attack=10.0  inventory=1
after  dup: total_attack=1.0   bonus_attack=0.0   inventory=1
after recompute on dup: total_attack=11.0
```

`duplicate()` keeps the exported `inventory` and drops every `bonus_*`. So a
loaded player starts with all equipment and none of its bonuses.

Once the equipment layer is wired (see
[Wiring the bonuses](equipment-bonuses.md)), recompute at the end of load:

```gdscript
func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        return
    player_stats = source.duplicate(true) as PlayerStats
    _on_inventory_changed()          # recompute bonus_* from equipment
```

`Player._ready()` should do the same, and **after** `load_game`, because the load
may have replaced the object:

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()          # last: load may have replaced player_stats
```

Recomputing last is the robust order. It does not care whether the load
succeeded.

---

## Step 3 — serialise and validate `version`

`SaveGame.version` is `1`, which equals the default, so **Godot omits it from
`.tres` output entirely**. There is no version marker, no timestamp and no build
identifier in any save file. Two incompatible format changes have already
shipped (`PlayerData` → `PlayerStats`, `max_health` → `base_max_health`), and an
old save loads *successfully* while resetting every renamed field to its default.

The value must differ from the default to be written at all:

```gdscript
# Scripts/Resources/save_game.gd
const CURRENT_VERSION := 2
@export var version: int = 0     # deliberately != CURRENT_VERSION

func _init() -> void:
    version = CURRENT_VERSION
```

Then gate the load before handing the resource to anyone:

```gdscript
# Scripts/Managers/save_manager.gd
const SAVE_PATH_FORMAT := "user://save_slot_%d.tres"

func load_game(slot: int) -> bool:
    var file_path := SAVE_PATH_FORMAT % slot
    if not ResourceLoader.exists(file_path):
        push_warning("No save at %s" % file_path)
        return false

    var res := ResourceLoader.load(file_path, "", ResourceLoader.CACHE_MODE_REPLACE)
    if not res is SaveGame:
        push_warning("Not a SaveGame: %s" % file_path)
        return false

    if res.version != SaveGame.CURRENT_VERSION:
        push_warning("Save at %s is version %d, expected %d — discarding"
            % [file_path, res.version, SaveGame.CURRENT_VERSION])
        return false

    current_save = res
    ...
```

Bump `CURRENT_VERSION` on **any** change to the serialised field set. With a gate
in place, an incompatible save is rejected loudly instead of silently resetting.

---

## Step 4 — stop aliasing slots to each other

`current_save` is allocated once when the autoload is constructed and is only
ever replaced by a successful load. After `load_game(2)`, `current_save` **is**
the resource from disk, so a later `save_game(1)` writes that object's fields
into slot 1. Untouched fields carry over between slots instead of resetting.

```gdscript
func save_game(slot: int) -> bool:
    # Snapshot into a fresh object rather than mutating whatever was loaded.
    var snapshot := SaveGame.new()
    snapshot.version = SaveGame.CURRENT_VERSION
    ...populate from participants into snapshot...
    current_save = snapshot
    return ResourceSaver.save(snapshot, SAVE_PATH_FORMAT % slot) == OK
```

This also gives you the "new game" path for free: allocate a fresh `SaveGame`
and skip the populate step. See Step 6.

---

## Step 5 — verify it

Do not trust "it compiled". Check the file.

```bash
# after quitting from the pause menu
cat ~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_1.tres
```

`PlayerStats` should carry the fields you changed:

```ini
[sub_resource type="Resource" id="Resource_hriv3"]
script = ExtResource("3_ycx54")
base_max_health = 55.0
base_attack = 12.0
version = 2            # <- present only after step 3
```

Three checks worth automating once this matters:

1. **Round trip.** Set a stat, save, load, read it back — expect equality.
2. **Slot isolation.** `load_game(1)`, mutate, `save_game(2)` — slot 1 on disk
   must be unchanged.
3. **No aliasing.** `player.player_stats == SaveManager.current_save.player_stats`
   must be **`false`** after a load. If it is `true`, step 1's `duplicate()` is
   missing.

The headless load checks do **not** cover any of this — they exit `0` today with
the bridge entirely commented out. See
[Verifying the project](getting-started.md#what-these-checks-cannot-tell-you).

---

## Step 6 — move the load off `_ready()`, behind a menu choice

`Player._ready()` calls `SaveManager.load_game(1)` unconditionally and
unconditionally writes slot `1`. There is no way to start a new game, and the
load re-fires on every player spawn — including the `R` reload key, which
silently discards unsaved changes.

```
[S1] Savefile doesnt exist at: user://save_slot_1.tres
     at: push_warning (core/variant/variant_utility.cpp:1033)
     GDScript backtrace (most recent call last):
         [0] load_game (res://Scripts/Managers/save_manager.gd:35)
         [1] _ready (res://Scripts/Characters/Player/player_script.gd:15)
```

That warning appears on **every boot** of a fresh install, before the player has
touched an input.

Once steps 1–4 are done, remove the line from `_ready()` and expose an explicit
choice in the main menu — Continue / New Game / slot picker — that calls
`load_game(n)` or `new_game()` before entering the world.

Be careful with the scene graph here. The cycle that once broke this project was

```
pause_menu → main_menu → game_manager → player → game_ui → pause_menu
```

A save menu that both *contains* the player and *points back at* the save holder
will reintroduce it. See
[Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).

---

## Step 7 — GameData and run progress

`GameData` is still never populated. `GameManager` does not define the two bridge
methods `SaveManager` looks for, so `play_time`, `runs_beaten` and
`killed_enemies` stay at their defaults forever.

```gdscript
# Scripts/Managers/game_manager.gd
func populate_save_data(data: GameData) -> void:
    data.play_time = accumulated_play_time
    data.killed_enemies = killed_enemies.duplicate()

func load_from_save_data(data: GameData) -> void:
    accumulated_play_time = data.play_time
    killed_enemies = data.killed_enemies.duplicate()
```

`SaveManager` already looks for exactly these two names on the `game_manager`
group, so nothing in the save layer changes.

Two things to settle first:

- **`play_time` needs a source of truth.** Nothing accumulates it today. Track it
  from a process delta while the tree is unpaused, or count it from a run.
- **`runs_beaten` has no producer**, because there is no win condition — the boss
  room repeats forever. See
  [P7](known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).
  Fix the win condition before wiring the counter.

**Run progress is a design problem, not a wiring one.** `RunManager.current_depth`
and `current_room` are not in `GameData`, and `RunManager` has no bridge. Adding
the two methods above will not fix it. Persisting it needs a room **identifier**
— a path or a stable key — not a `RoomData` resource reference, or you will bake
absolute `res://` paths into every save. See
[P18](known-problems.md#p18--run-progress-is-not-part-of-the-save).

---

## Also do this while you are in the file

`E` adds `+5` to `base_max_health` every press, guarded only by
`if DebugUI.visible:` — which is always true, because `DebugUI` is a
`CanvasLayer` that is visible by default. It is committed, live in a release
build, and it writes into the save file. There is real evidence: a development
machine's `save_slot_1.tres` reads `base_max_health = 166.0` against a default of
`10.0`.

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    if DebugUI.visible:                    # <-- delete these three lines
        player_stats.base_max_health += 5
        DebugUI.print(str(player_stats.base_max_health))
```

Do this **before** you start verifying round trips, or your test data will be
corrupted by the very act of testing it. See
[P16](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).

---

## Order of work

| Step | Change | Closes | Risk |
| --- | --- | --- | --- |
| 0 | Delete the `E` debug mutation | [P16](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler) | none |
| 1 | Restore `populate_save_data`, copy on write, `duplicate()` on read | [P3](known-problems.md#p3--the-save-system-never-writes-player-stats), [P10](known-problems.md#p8--player-and-savemanager-share-one-playerstats-object-after-a-load) | low — isolated, no format change |
| 2 | Recompute `bonus_*` after load | [P4](known-problems.md#p4--equipping-an-item-changes-no-stats) | low |
| 3 | Serialise and validate `version` | [P9](known-problems.md#p7--version-is-never-validated-and-never-even-written) | **invalidates existing saves** — do it once, deliberately |
| 4 | Snapshot into a fresh `SaveGame` per save | [P7](known-problems.md#p7--version-is-never-validated-and-never-even-written) | low |
| 5 | Verify round trip, slot isolation, non-aliasing | — | — |
| 6 | Move the load behind an explicit menu choice | [P12](known-problems.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready) | medium — touches the scene graph, watch for `Parse Error: Busy` |
| 7 | Add the `GameManager` bridge; design run-progress persistence | [P13](known-problems.md#p13--gamedata-is-never-populated), [P18](known-problems.md#p18--run-progress-is-not-part-of-the-save) | medium |

Steps 1 and 2 are the minimum for saving to work at all. Step 3 is the one to do
**before** any further field churn, because every rename from here on otherwise
silently resets players' progress.
