# Save system and stats

The save system persists **base player stats and item IDs** in one file. It
works for that narrow purpose and fails everywhere else: current health, cash,
run depth, current room, stack quantities, affixes, cooldowns, kill counts, and
run progress are not saved.

This page describes the stat model, the save format, when a save happens, and
what a load actually restores. The item side is in [Inventory](inventory.md).
Missing functionality is tracked under
[Known problems](known-problems.md).

---

## Files and classes

| File | Class / autoload | Role |
| --- | --- | --- |
| `Scripts/Resources/save_game.gd` | `SaveGame` | Root resource written to disk |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | Base stats, equipment bonuses, totals |
| `Scripts/Resources/game_data.gd` | `GameData` | Play time and lifetime statistics |
| `Scripts/Managers/save_manager.gd` | `SaveManager` autoload | Reads/writes the save file |
| `Scripts/Resources/item_data.gd` | `ItemData` | Item definition used by IDs |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | Equippable item definition |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | Slot enum and display names |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | Exports/restores item ID arrays |
| `Scripts/Managers/settings_manager.gd` | `SettingsManager` autoload | Separate `settings.cfg`; inert |

---

## Stats: two sheets of the same class

`CharacterStats` (`Scripts/Resources/character_stats.gd`) is one stat sheet: an
exported number for each stat (`max_health`, `move_speed`, `attack`, …, plus
`windup_time` and `recovery_time`). Every int or float export on it is a stat;
`CharacterStats.stat_names()` reads the list from the script. `PlayerStats`
extends it and adds the inventory fields the save needs.

`StatsComponent` (`Scripts/Components/stats_component.gd`) is a node on the
player and on every enemy, reached as `player.stats`. It holds two sheets:

| Sheet | What it is | Saved? |
| --- | --- | --- |
| `stats.base` | The starting numbers: the player's `average_skeleton.tres` or an enemy's `.tres`. Nothing writes to it during play | Yes, for the player |
| `stats.total` | `base` after every held stat strategy ran. What gameplay reads, e.g. `stats.total.move_speed` | **No** |

`StatsComponent.rebuild()` copies `base` into `total`, then runs each stat
strategy the player holds (from worn items, in equip order) on `total`. It emits
`changed` once at the end, which refreshes the HUD and the inventory sheet.
`total` is rebuilt in place, so a reference to it stays valid. What items add to
a stat, shown green in the inventory sheet, is `stats.get_bonus(key)`: `total`
minus `base`. The component also holds current health until chunk C2.

### Defaults

The player's `StatsComponent` uses `Resources/Characters/Player/average_skeleton.tres`,
a `PlayerStats` with every stat written out. The defaults in `character_stats.gd`
are a rough default enemy (max health 1, move speed 5, windup and recovery 0.5)
and only fill in what an enemy's `.tres` leaves out. The player's numbers:

| Stat | Default | Read by gameplay? | Shown in UI? | Saved? |
| --- | --- | --- | --- | --- |
| Max health | 6 | Yes: initial health, HUD bones | Yes | Yes |
| Move speed | 10 | Yes: walking and dash | Yes, incorrectly as `%` | Yes |
| Attack | 1 | Yes: weapon damage | Yes | Yes |
| Attack speed | 10 | No | Yes | Yes |
| Attack size | 1 | No | Yes | Yes |
| Defence | 1 | No | Yes | Yes |
| Crit chance | 10 | No | Yes, as `%` | Yes |
| Crit multiplier | 1.5 | No | Yes | Yes |
| I-frames | 10 | No | Hidden row | Yes |
| Life steal | 0 | No | Hidden row | Yes |

Only `total.max_health`, `total.move_speed`, and `total.attack` are read by
gameplay. The other seven travel through equipment, saves, and the UI without
affecting combat. See
[NP-015](known-problems.md#np-015-only-three-player-stats-affect-gameplay).

Godot does not save a value that equals the script default, so re-saving
`average_skeleton.tres` in the editor drops lines such as `attack = 1.0`. The
numbers stay the same.

### Current health

`current_health` is a variable on the `StatsComponent` with a setter that emits
`changed`. It is not part of the stats resource, so it is not written to the
save. It moves to `HealthComponent` in chunk C2 of the
[character plan](character-plan.md). When the player is created it sets:

```text
stats.current_health = stats.total.max_health
```

After every stats rebuild the player clamps current health to the new maximum.
Equipping a +2 health item raises the maximum but does not heal. See
[NP-031](known-problems.md#np-031-changing-max-health-does-not-clamp-or-heal).

### Formatting

`CharacterStats.format_key_value()`:

- formats `move_speed` and `crit_chance` as percentages (`%+0.1f%%`);
- formats other values through `format_signed()`, which snaps to 0.1 and prints
  an integer when possible.

Move speed is a flat value, not a percentage, so the sheet and tooltips are
misleading. See
[NP-034](known-problems.md#np-034-stat-sheet-and-tooltip-labels-are-misleading).

---

## The save file

`SaveGame` currently has:

| Field | Type | Contents |
| --- | --- | --- |
| `version` | `int` | `SaveGame.CURRENT_VERSION` = **6** (5 had the stats as `base_*`) |
| `player_stats` | `PlayerStats` | Base stats plus equipped/storage item IDs |
| `game_data` | `GameData` | Play time, kill stats, runs beaten |

`GameData` fields:

| Field | Written? | Read? |
| --- | --- | --- |
| `play_time` | Yes, accumulated scene time | Yes |
| `enemies_killed_amount` | Yes, but always 0 | Yes |
| `enemies_killed_dict` | Yes, but always empty | Yes |
| `runs_beaten` | **No** | Never used |

`GameManager.enemies_killed()` is never called, so the kill counter is always
zero and `runs_beaten` is never incremented. See
[NP-030](known-problems.md#np-030-kill-and-run-statistics-never-update).

### Location

`SaveManager.SAVE_PATH_FORMAT` is:

```text
user://save_slot_%d.tres
```

Both call sites pass `1`, so the only file is:

```text
user://save_slot_1.tres
```

On Linux this is normally:

```text
~/.local/share/godot/app_userdata/NumbersGoUp/save_slot_1.tres
```

The project name is part of that path. Changing `config/name` in
`project.godot` moves the directory and makes old saves appear missing. There is
no slot picker, no load button, and no new-game choice. See
[NP-027](known-problems.md#np-027-one-hardcoded-save-slot-and-no-load-option).

### Item ID arrays

The save does not embed item resources. It stores strings:

- `equipped_ids`: one ID per equipment slot index (0–7, with index 0 `NONE`
  usually empty).
- `storage_ids`: one ID per bag slot (normally 16 entries).

`InventoryManager.export_equipped_ids()` and `export_storage_ids()` write the ID
of each item and an empty string for empty slots. On load,
`restore_from_ids()` looks each ID up through the `ItemRegistery` autoload.

That means:

- renaming an item's `id` breaks every existing save reference;
- deleting an item resource silently drops it from the load;
- changing an item's slot type can make its saved slot invalid, so it is skipped;
- the registry must have scanned the item before the player loads (it is an
  autoload and scans at startup);
- the save is only as stable as the item IDs.

Unknown IDs produce a warning and are collected in the registry's
`_unknown_ids` array, but nothing displays them.

See [NP-033](known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

---

## What is saved and what is not

| State | Saved? | Notes |
| --- | --- | --- |
| Base max health / speed / attack / other base stats | Yes | All ten |
| Equipment bonuses | No | Recomputed from item IDs |
| Current health | No | Reset to max on load |
| Cash | No | Starts at 0 |
| Run active flag | No | Session-only |
| Current depth | No | Session-only |
| Current room | No | Session-only |
| Enemy kills | Counter only, always zero | Not connected |
| Runs beaten | No | Never written |
| Play time | Yes | Accumulated per game scene |
| Equipped item IDs | Yes | Slot-indexed |
| Bag item IDs | Yes | Slot-indexed |
| Item quantities | **No** | Restored as 1 |
| Affixes / `bonus_stats` | **No** | Lost |
| Item cooldowns | **No** | Reset |
| Player position / room | No | Hub spawn on load |
| Shop or permanent upgrades | No | No shop exists |

Item quantity loss is particularly visible for rings: they are stackable up to
9999, but a save writes one ID per slot and a load creates quantity 1. See
[NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

A restore can also resize the in-memory bag beyond the 16 visible slots if a
save contains more stored IDs. The extra items occupy storage indices with no
UI widget. See
[NP-022](known-problems.md#np-022-a-restore-can-create-invisible-bag-slots).

---

## When saving happens

There is **one** save call in normal gameplay:

```text
Pause menu → Quit → (only if RunManager.is_run_active == false)
    SaveManager.save_game(1)
    change scene to main menu
```

There is no autosave. Nothing saves when:

- a run starts;
- a room is cleared;
- an item is picked up, equipped, unequipped, or dropped;
- the player dies;
- the window is closed;
- the main menu is reached from the warning path during a run.

Consequences:

- The first launch has no save; stats stay at `average_skeleton.tres` until the player
  quits from the pause menu in the hub.
- A player who dies loses everything gained since the last manual save.
- A player who closes the window loses the same progress.
- A player who quits during a run is warned, then loses the run and does not
  save.
- Because the warning path leaves `is_run_active` true, the next hub session's
  Quit button may refuse to save. See
  [NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active).

`SaveManager.save_game()` returns a boolean, but the pause menu ignores it. A
failed write is silent except for engine output. See
[NP-052](known-problems.md#np-052-save-errors-have-no-user-facing-feedback).

---

## When loading happens

`Player._ready()`:

1. Connects `InventoryManager.stats_changed` to `_on_inventory_changed()`.
2. Calls `SaveManager.load_game(1)`.
3. Calls `_on_inventory_changed()` to apply equipment bonuses.
4. Sets `current_health = total.max_health`.

`SaveManager.load_game(1)`:

1. Returns `false` if the file does not exist.
2. Loads with `CACHE_MODE_REPLACE`.
3. Returns `false` if the resource is not a `SaveGame`.
4. Returns `false` if `version != SaveGame.CURRENT_VERSION`.
5. Stores the resource in `current_save`.
6. Calls `player.load_from_save_data(current_save.player_stats)`.
7. Calls `game_manager.load_from_save_data(current_save.game_data)`.
8. Prints `Game loaded succefully from ...` and returns `true`.

`Player.load_from_save_data(source)`:

1. `stats = source.duplicate()`.
2. `inventory_manager.restore_from_ids(source.equipped_ids, source.storage_ids)`.
3. Applies equipment bonuses.

If any step returns `false`, the player keeps `average_skeleton.tres`. There
is no error panel and no "new game" flow. The HUD waits for the player's ready
signal and then reads whatever stats the player ended up with.

### Version gate

`SaveGame.CURRENT_VERSION` is **6**. A file with any other version is refused:

```text
Save at ... is version N, expected 6 — discarding
```

There is no migration and no backup. `load_game()` returns `false`, and the
caller does not delete the file. The next successful save writes a new version-5
file over the old one. If you need to preserve an old save, copy it out of the
`user://` directory before launching a build with a different version.

See [NP-028](known-problems.md#np-028-a-version-mismatch-discards-the-save).

---

## Round-trip behaviour

A successful save/load round trip preserves:

- all ten base stats;
- equipped item IDs and their slots;
- stored item IDs and their slots;
- play time at the moment of the save.

It does not preserve:

- current health;
- cash;
- run state;
- item quantities;
- affixes or `bonus_stats`;
- cooldowns;
- `runs_beaten`;
- any kill or room statistics.

A character saved with the sword in Hand and the helmet in Head loads with those
items equipped and the correct bonuses. A character saved with a stack of two
Health Rings loads two separate slots with quantity 1 each, or fewer rings if
the bag cannot hold them.

### Manual verification

1. Delete `user://save_slot_1.tres` (or rename it).
2. Start the game, pick up the sword and helmet in the hub.
3. Equip both; check the stat sheet.
4. Open the pause menu and choose Quit. The game saves because no run is active.
5. Restart and click Play. The sword and helmet should still be equipped and the
   base stats should match.
6. Equip a health item, take damage, then quit to the menu. Relaunch: health is
   full, because current health is not saved.
7. Start a run, take damage, quit from the warning. Relaunch: the run is gone,
   cash is 0, and (because of NP-004) the next Quit may warn again.

---

## Settings

`SettingsManager` writes `user://settings.cfg` with:

```text
[audio] master_volume = 0.8
[graphics] fullscreen = true
```

It reads the file and then does nothing with the values. The main menu and pause
menu settings buttons only log `No Settings Yet`. This is separate from the save
file and affects no gameplay. See
[NP-026](known-problems.md#np-026-settings-are-inert).

---

## Known save/stat limitations

- No run save, resume, checkpoint, or autosave.
- One hardcoded slot and no load/new-game UI.
- Version mismatch discards the save with no migration.
- Health, cash, run state, quantities, affixes, and cooldowns are not saved.
- Item IDs are the only link to item definitions; renaming IDs loses items.
- Kill and run statistics are never recorded.
- Save failures have no UI.
- Seven of the ten player stats have no gameplay effect.

The complete register is in [Known problems](known-problems.md).

*China #1*
