# Save system and stats

The save is a single `SaveGame` resource. It persists the player's **base stat
sheet, cash, and item IDs**, plus a small amount of game-level data. It does not
save current health, run state, stack quantities, affixes, cooldowns, shop stock,
or room progress.

The current `Chest` worktree is in the middle of the `CharacterStats` /
`StatsComponent` migration. The new stat model is in place, but `Player` still
has a duplicate `var cash` field and still reads `stats.cash` from the
`StatsComponent`. That last access aborts `Player._ready()` before the save can
be exercised. See [Current blocker](#current-blocker) and the
[shop/inventory guide](guides/shop-inventory-and-chest-loot.md).

The item side of the save is covered in [Inventory](inventory.md). Missing
functionality is tracked in [Known problems](known-problems.md).

---

## Files and classes

| File | Class / autoload | Role |
| --- | --- | --- |
| `Scripts/Resources/character_stats.gd` | `CharacterStats` | One stat sheet; defines every gameplay stat |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | Saved base sheet plus cash and item IDs |
| `Scripts/Components/stats_component.gd` | `StatsComponent` | Runtime `base` / `total` sheets, sources, preview, rebuild |
| `Scripts/Resources/save_game.gd` | `SaveGame` | Root resource written to disk |
| `Scripts/Resources/game_data.gd` | `GameData` | Play time and lifetime counters |
| `Scripts/Managers/save_manager.gd` | `SaveManager` autoload | Reads/writes the save file |
| `Scripts/Resources/item_data.gd` | `ItemData` | Item definition used by IDs |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | Equippable item definition |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | Slot enum and display names |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | Exports/restores item ID arrays |
| `Scripts/Managers/settings_manager.gd` | `SettingsManager` autoload | Separate `settings.cfg`; inert |

---

## Stats: two sheets of the same class

`CharacterStats` is one stat sheet: an exported number for each stat
(`max_health`, `move_speed`, `attack`, `attack_speed`, `attack_size`, `defence`,
`crit_chance`, `crit_multi`, `iframes`, `life_steal`, `stance`, `windup_time`,
and `recovery_time`). Every int or float export on `CharacterStats` is a stat.
`CharacterStats.stat_names()` reads the list from the script, so adding an export
adds a stat to the sheet, tooltips, `StatBonusStrategy`'s dropdown, and the save.

`StatsComponent` is a node on the player and on every enemy, reached as
`player.stats` or `enemy.stats`. It holds two sheets:

| Sheet | What it is | Saved? |
| --- | --- | --- |
| `stats.base` | The starting numbers: the player's `average_skeleton.tres` or an enemy's `.tres` | Yes, for the player |
| `stats.total` | `base` after every held stat strategy ran; what gameplay reads | **No** |

`StatsComponent.rebuild()` copies `base` into `total`, runs each stat strategy
the character holds in source order, and emits `changed` once at the end. The
HUD and inventory sheet refresh on that signal. `total` is rebuilt in place, so
holding a reference to it stays valid. The bonus shown in the inventory sheet is
`stats.get_bonus(key)`, which is `total` minus `base` for that stat.

The player's `stats.base` is a `PlayerStats` resource, not a plain
`CharacterStats`. `PlayerStats` extends `CharacterStats` and adds the save-only
fields: `cash`, `inventory`, `equipped_ids`, and `storage_ids`. An item strategy
changes `total`; it never writes `base` or the saved cash.

### Sources and previews

Items do not carry `bonus_*` fields anymore. Their effects are
`StatBonusStrategy` entries in `ItemData.strategies`. `Player._on_inventory_changed()`
keeps the component in step with the worn items:

- remove every `RUN` source that is no longer worn;
- add each new `InventoryItem` as a source with `item.data.strategies` and
  `StatsComponent.Group.RUN`;
- call `stats.rebuild()` once, so a swap never clamps health to an in-between
  maximum.

The comparison UI must not mutate the player. It builds a separate
`CharacterStats` preview with:

```gdscript
StatsComponent.apply_strategies(preview, stats.base, held)
StatsComponent.get_stat_strategies(current_item)
```

`stats.get_stat_strategies(except_source)` returns every held strategy except
the item being replaced. Add the candidate's strategies, run them on the preview
sheet, and compare the preview with `stats.total`.

### Player defaults

`Resources/Characters/Player/average_skeleton.tres` is a `PlayerStats` with every
stat written out. The defaults in `character_stats.gd` are a rough default enemy,
not the player's numbers.

| Stat | Player base | Read by gameplay? | Inventory row? |
| --- | --- | --- | --- |
| Max health | 6 | Yes: initial health and HUD bones | Yes |
| Move speed | 10 | Yes: walking and dash | Yes |
| Attack | 1 | Yes: weapon damage | Yes |
| Attack speed | 10 | No | Yes |
| Attack size | 1 | No | Yes |
| Defence | 1 | No | Yes |
| Crit chance | 10 | No | Yes |
| Crit multiplier | 1.5 | No | Yes |
| I-frames | 10 | No | Hidden |
| Life steal | 0 | No | Hidden |
| Stance | 0 (default) | Yes: damage before a stagger, through `HealthComponent` | **No node** |
| Windup time | 0 | For the player; enemy AI uses it | **No node** |
| Recovery time | 0 | For the player; enemy AI uses it | **No node** |

The player's max health, move speed, attack, and stance have gameplay consumers.
The enemy states also read `windup_time` and `recovery_time`. The remaining
stats travel through equipment, saves, and the UI without changing combat. See
[NP-015](known-problems.md#np-015-only-four-player-stats-affect-gameplay).

The inventory scene has row nodes for the original ten stats only.
`InventoryPanel._refresh_sheet()` iterates `CharacterStats.stat_names()` and
skips keys with no node, so `stance`, `windup_time`, and `recovery_time` are not
shown there. Item tooltips and the comparison loop still iterate all stat names.
Add rows to the scene if the new stats should appear in the sheet.

### Formatting

`CharacterStats.format_key_value()` formats `move_speed` and `crit_chance` as
percentages and every other value through `format_signed()`, which snaps to 0.1
and prints an integer when possible. Move speed is a flat value, not a
percentage, so the sheet and tooltips are misleading. See
[NP-034](known-problems.md#np-034-stat-sheet-and-tooltip-labels-are-misleading).

---

## Cash: one owner

**Target ownership: `PlayerStats.cash` is the only stored cash value.** There is
no `Player.cash` field, no HUD cash cache, and no second cash field on a manager,
shop, or `GameData`.

Use one save-sheet helper and one read-only getter on `Player`:

```gdscript
func _save_stats() -> PlayerStats:
	return stats.base as PlayerStats


func get_cash() -> int:
	var save_stats := _save_stats()
	return maxi(0, save_stats.cash) if save_stats != null else 0
```

`add_cash()` and `spend_cash()` write `save_stats.cash`; they never copy it into
another variable. `cash_changed` is a notification signal, not storage. HUD and
shop labels read `player.get_cash()` and may use the signal payload only as a
reason to refresh.

The save copies the same value:

```gdscript
# Player.populate_save_data()
target.cash = get_cash()
```

`load_from_save_data()` replaces `stats.base` with a duplicate of the saved
`PlayerStats`, so the saved cash arrives with the sheet. It does not need to
copy cash into a separate field.

### Current blocker

The source still has both of these mistakes:

```gdscript
# Scripts/Characters/Player/player_script.gd
var cash: int = 0
...
cash = maxi(0, stats.cash)
```

`stats` is a `StatsComponent`, which has no `cash` property. A headless run of
`Scenes/Managers/game_manager.tscn` stops at:

```text
Invalid access to property or key 'cash' on a base object of type
'Node (StatsComponent)'.
    at: Player._ready (player_script.gd:31)
```

`Player._ready()` aborts before `_on_inventory_changed()` and `health.fill()`,
so the game is not a valid baseline until Step 4.1 of the
[shop/inventory guide](guides/shop-inventory-and-chest-loot.md) removes the
duplicate field and routes every access through `PlayerStats.cash`.

The current `populate_save_data()` and `load_from_save_data()` also contain
`stats.cash` accesses; they must use `get_cash()` and the saved base sheet in the
same change.

---

## The save file

`SaveGame` currently has:

| Field | Type | Contents |
| --- | --- | --- |
| `version` | `int` | `SaveGame.CURRENT_VERSION` = **6** |
| `player_stats` | `PlayerStats` | Base stats, cash, equipped/storage item IDs |
| `game_data` | `GameData` | Play time, kill statistics, runs beaten |

`GameData` fields:

| Field | Written? | Read? |
| --- | --- | --- |
| `play_time` | Yes, accumulated scene time | Yes |
| `enemies_killed_amount` | Yes, but always 0 | Yes |
| `enemies_killed_dict` | Yes, but always empty | Yes |
| `runs_beaten` | **No** | Never used |

`GameManager.enemies_killed()` is never called, so the kill counter stays zero
and `runs_beaten` is never incremented. See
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
  usually empty);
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
`_unknown_ids` array, but nothing displays them. See
[NP-033](known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

---

## What is saved and what is not

| State | Saved? | Notes |
| --- | --- | --- |
| Base player stats | Yes | Every int/float export on `CharacterStats` |
| Cash | Target: yes | Only `PlayerStats.cash`; current player access is broken |
| Equipment IDs | Yes | Slot-indexed strings |
| Bag item IDs | Yes | Slot-indexed strings |
| Play time | Yes | Accumulated per game scene |
| Current health | No | `health.fill()` resets to full |
| Equipment bonuses | No | Recomputed from item strategies after load |
| Run active flag | No | Session-only |
| Current depth / room | No | Session-only |
| Enemy kills | Counter only, always zero | Not connected |
| Runs beaten | No | Never written |
| Item quantities | **No** | Restored as 1 |
| Affixes / `bonus_stats` | **No** | Lost |
| Item cooldowns | **No** | Reset |
| Shop stock | No | Runtime-only |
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

There are two save moments in the current source, plus one planned shop save:

```text
Pause menu → Quit in the hub
    SaveManager.save_game(1)
    change scene to main menu

RunManager.end_run()
    SaveManager.save_game()
    reload the game scene

Planned: successful shop purchase
    ShopPanel._on_buy_pressed()
    SaveManager.save_game()
```

There is no autosave. Nothing saves when:

- a run starts;
- a room is cleared;
- an item is picked up, equipped, unequipped, or dropped;
- the player takes damage;
- the window is closed;
- the main menu is reached through the run-loss warning path.

Consequences:

- The first launch has no save; the player uses `average_skeleton.tres` until a
  save exists.
- A player who dies reloads the last save and loses the run.
- A player who closes the window loses everything since the last save.
- A player who quits during a run is warned, then loses the run without a save
  through that path. See
  [NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active).

`SaveManager.save_game()` returns a boolean, but the pause menu ignores it. A
failed write is silent except for engine output. See
[NP-052](known-problems.md#np-052-save-errors-have-no-user-facing-feedback).

---

## When loading happens

`Player._ready()` currently:

1. Connects `InventoryManager.stats_changed` to `_on_inventory_changed()`.
2. Calls `SaveManager.load_game(1)`.
3. Tries to copy cash into a local field (the startup error).
4. Calls `_on_inventory_changed()`.
5. Calls `health.fill()`.

The target version removes step 3 and keeps the rest:

```gdscript
inventory_manager.stats_changed.connect(_on_inventory_changed)
SaveManager.load_game(1)
_on_inventory_changed()
health.fill()
```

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

1. Replaces `stats.base` with `source.duplicate() as PlayerStats`.
2. Restores equipped and stored item IDs through `InventoryManager`.
3. Calls `_on_inventory_changed()` to sync sources and rebuild `stats.total`.
4. Emits `cash_changed` with `get_cash()` so any live listener refreshes.

The saved cash is already part of the duplicated `PlayerStats`; it is not copied
into `Player.cash`.

If any step returns `false`, the player keeps `average_skeleton.tres`. There is
no error panel and no "new game" flow. The HUD waits for the player's ready
signal and then reads whatever stats the player ended up with.

### Version gate

`SaveGame.CURRENT_VERSION` is **6**. A file with any other version is refused:

```text
Save at ... is version N, expected 6 — discarding
```

There is no migration and no backup. `load_game()` returns `false`, and the
caller does not delete the file. A local version-5 save is therefore rejected by
the current build. The next successful save writes a new version-6 file over the
old one. If you need to preserve an old save, copy it out of the `user://`
directory before launching a build with a different version.

See [NP-028](known-problems.md#np-028-a-version-mismatch-discards-the-save).

---

## Round-trip behaviour

A successful save/load round trip preserves:

- every base stat on `CharacterStats`;
- `PlayerStats.cash`;
- equipped item IDs and their slots;
- stored item IDs and their slots;
- play time at the moment of the save.

It does not preserve:

- current health;
- run state;
- item quantities;
- affixes or `bonus_stats`;
- cooldowns;
- `runs_beaten`;
- shop stock;
- any kill or room statistics.

A character saved with the sword in Hand and the helmet in Head loads with those
items equipped and the correct strategy-derived bonuses. A character saved with
a stack of two Health Rings loads two separate slots with quantity 1 each, or
fewer rings if the bag cannot hold them.

### Manual verification

Do this after the cash/stat regression in
[Step 4.1](guides/shop-inventory-and-chest-loot.md#step-41--make-cash-single-source-on-the-saved-stats)
is fixed.

1. Delete `user://save_slot_1.tres` (or rename it).
2. Start the game and confirm the HUD shows `Cash: 0`.
3. Kill an enemy. The HUD must show its reward exactly once.
4. Pick up the sword and helmet in the hub and equip both; check the stat sheet.
5. Open the pause menu and choose Quit. The game saves because no run is active.
6. Inspect `user://save_slot_1.tres`: `cash` must equal the HUD value, and the
   equipped/storage ID arrays must match the inventory.
7. Restart and click Play. Cash, the sword, the helmet, and the base stats must
   match.
8. Equip a health item, take damage, then quit to the menu. Relaunch: health is
   full, because current health is not saved.
9. Start a run, take damage, quit from the warning. Relaunch: the run is gone,
   and (because of NP-004) the next Quit may warn again.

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

- The `Player.cash` duplicate and invalid `stats.cash` accesses block startup.
- No run save, resume, checkpoint, or autosave.
- One hardcoded slot and no load/new-game UI.
- Version mismatch discards the save with no migration.
- Health, run state, quantities, affixes, cooldowns, and shop stock are not saved.
- Item IDs are the only link to item definitions; renaming IDs loses items.
- Kill and run statistics are never recorded.
- Save failures have no UI.
- Most player stats still have no gameplay effect.

The complete register is in [Known problems](known-problems.md).

*China #1*
