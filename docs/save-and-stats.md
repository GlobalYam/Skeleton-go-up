# Save system and stats

The save is a single `SaveGame` resource. It persists the player's **base stat
sheet, cash, equipped item IDs, equipped item rolls, rings, and unlocked weapon
IDs**, plus a small amount of game-level data. It does not save current health,
run state, bag contents, stack quantities, affixes, cooldowns, shop stock, or
room progress.

The `CharacterStats` / `StatsComponent` migration is implemented. Cash is
stored on `PlayerStats.cash`, and the player loads and saves it through
`SaveManager`. The save format is **version 8**. Run progress, current health,
and bag contents are not persisted.

The item side of the save is covered in [Inventory](inventory.md). Missing
functionality is tracked in [Known problems](known-problems.md).

---

## Files and classes

| File | Class / autoload | Role |
| --- | --- | --- |
| `Scripts/Resources/character_stats.gd` | `CharacterStats` | One stat sheet; defines every gameplay stat |
| `Scripts/Resources/player_stats.gd` | `PlayerStats` | Saved base sheet plus cash, item IDs/rolls, rings and weapon unlocks |
| `Scripts/Components/stats_component.gd` | `StatsComponent` | Runtime `base` / `total` sheets, sources, preview, rebuild |
| `Scripts/Resources/save_game.gd` | `SaveGame` | Root resource written to disk |
| `Scripts/Resources/game_data.gd` | `GameData` | Play time and lifetime counters |
| `Scripts/Managers/save_manager.gd` | `SaveManager` autoload | Reads/writes the save file |
| `Scripts/Managers/save_migration.gd` | `SaveMigration` | Upgrades older saves to the current version |
| `Scripts/Resources/item_data.gd` | `ItemData` | Item definition used by IDs, including random-stat ranges |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | Equippable item definition |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | Slot enum and display names |
| `Scripts/Items/item_factory.gd` | `ItemFactory` | Static item creation and stat rolling |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | Exports/restores item IDs and rolls |
| `Scripts/Managers/settings_manager.gd` | `SettingsManager` autoload | Separate `settings.cfg`; applied audio, display and outline settings |

---

## Stats: two sheets of the same class

`CharacterStats` is one stat sheet with 18 exported numbers:
`max_health`, `move_speed`, `attack`, `strength`, `damage_percent`,
`attack_speed`, `attack_velocity`, `attack_size`, `defence`, `crit_chance`,
`crit_multi`, `iframes`, `life_steal`, `cash_gain`, `body_size`, `stance`,
`windup_time`, and `recovery_time`. Every int or float export on `CharacterStats`
is a stat. `CharacterStats.stat_names()` reads the list from the script, so
adding an export adds a stat to the sheet, tooltips, `StatBonusStrategy`'s list
of fields, and the save.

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
fields: `cash`, `single_equipment_ids`, `item_rolls`, `ring_levels`,
`equipped_rings`, and `unlocked_weapon_ids`. Legacy fields such as `storage_ids`,
`hat_ids`, `ring_ids` and `recovery_pickup_ids` remain for older saves and the
migration but are not written by the current player. An item strategy changes
`total`; it never writes `base` or the saved cash.

### Sources and previews

Items do not carry `bonus_*` fields anymore. Their effects are
`StatBonusStrategy` entries in `ItemData.strategies`. `Player._on_inventory_changed()`
keeps the component in step with the worn items:

- remove every `RUN` source that is no longer worn;
- add each new `InventoryItem` as a source with `item.get_strategies()` and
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

| Stat | Player base | Read by gameplay? | Live stat panel? |
| --- | --- | --- | --- |
| Max health | 6 | Yes: initial health and HUD segments | Yes |
| Move speed | 10 | Yes: walking and dash | Yes |
| Attack | 1 | Only through item bonuses: `Weapon.get_damage()` adds `get_bonus("attack")`, not the base value | Yes, shown as the bonus |
| Strength | 0 | Yes: adds to weapon damage through `WeaponData.strength_scaling` | Yes |
| Damage percent | 0 | Yes: multiplies the weapon's whole damage | No |
| Attack speed | 0 | Yes: shortens weapon recovery | Yes |
| Attack velocity | 0 | Yes: adds to attack travel speed | Yes |
| Attack size | 1 | Yes: multiplies the weapon's hitbox | Yes |
| Defence | 1 | No | No |
| Crit chance | 10 | Yes: every weapon rolls crits from it | Yes |
| Crit multiplier | 1.5 | Only the Broken Sword's `FixedDamageStrategy`; normal crits are hard-coded to ×2 | No |
| I-frames | 10 | No | No |
| Life steal | 0 | No | No |
| Cash gain | 0 | Yes: extra coins per kill through `Player.get_kill_coins()` | Yes |
| Body size | 1 | Enemies only: model and collision size | No |
| Stance | 0 (default) | Yes: damage before a stagger, through `HealthComponent` | No |
| Windup time | 0 | Enemy AI without a `WeaponData` (the gargoyle) only | No |
| Recovery time | 0 | Enemy AI without a `WeaponData` (the gargoyle) only | No |

Player gameplay reads max health, move speed, strength, damage percent, attack
speed, attack velocity, attack size, crit chance, cash gain and stance. Enemy AI
reads its own windup and recovery from the enemy's weapon, or from the stats for
an enemy without one. Defence, i-frames and life steal are saved and displayed
but ignored. See
[NP-015](known-problems.md#np-015-defense-i-frames-and-life-steal-are-still-unused).

The live stat panel is `PlayerStatsPanel`, not a set of per-stat row nodes. Its
`SHOWN_STATS` list covers max health, move speed, attack, strength, attack speed,
attack velocity, attack size, crit chance and cash gain. It leaves out defence,
crit multiplier, i-frames, life steal, body size, stance, windup and recovery.
Item tooltips and the comparison loop still iterate every stat name.

### Formatting

`CharacterStats.format_key_value()` formats every key in `PERCENT_KEYS`
(`attack_speed`, `crit_chance`, `damage_percent`) as a percentage and every other
value through `format_signed()`, which snaps to 0.1 and prints an integer when
possible. Move speed is a flat value and now prints without a `%`. The live
`PlayerStatsPanel` gives attack size a `×` prefix and shows attack as the item
bonus only. The equipment panel still formats every item effect flat, so crit
chance there lacks its `%`. See
[NP-034](known-problems.md#np-034-some-stats-are-missing-or-misformatted-in-the-ui).

---

## Cash: one owner

`PlayerStats.cash` is the only stored cash value. There is no duplicate
`Player.cash` field or second cash field on a manager or `GameData`.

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

### Cash reads and writes

`Player.get_cash()` reads from its `stats.base as PlayerStats`. `add_cash()` and
`spend_cash()` write to that same saved resource and emit `cash_changed`. The
headless project boot succeeds with this path; no cash startup blocker remains.

---

## The save file

`SaveGame` currently has:

| Field | Type | Contents |
| --- | --- | --- |
| `version` | `int` | `SaveGame.CURRENT_VERSION` = **8** |
| `player_stats` | `PlayerStats` | Base stats, cash, equipped item IDs and rolls, ring levels/slots, unlocked weapon IDs |
| `game_data` | `GameData` | Play time, kill statistics, run counters |

`GameData` fields:

| Field | Written? | Read? |
| --- | --- | --- |
| `play_time` | Yes, accumulated scene time | Yes |
| `enemies_killed_amount` | Yes, but always 0 | Yes |
| `enemies_killed_dict` | Yes, but always empty | Yes |
| `is_hub_chest_unlocked` | Yes, from `RunManager.hub_reward_pending` | Yes; restored on load and cleared when the hub chest is claimed. Set at the end of a run only if the boss was really killed (`BaseRoom._boss_was_killed()`, since 2026-12-10): a debug room skip or debug kill clears the boss room without it. An unclaimed reward stays until it is claimed |
| `runs_beaten` | **No** | Never used |

`GameManager.enemies_killed()` is never called, so the kill counter stays zero
and `runs_beaten` is never incremented. See
[NP-030](known-problems.md#np-030-kill-and-run-statistics-never-update).

### Location

`SaveManager.SAVE_PATH_FORMAT` is:

```text
user://save_slot_%d.tres
```

Every call site uses slot `1` (explicitly or through the default), so the only
file is:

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

### Item IDs and rolls

The save does not embed item resources. It stores strings and small roll
dictionaries:

- `single_equipment_ids`: slot key (`HAND`, `HEAD`, `CHEST`, `LEGS`, `SHOES`,
  `OFF_HAND`) → item ID;
- `item_rolls`: slot key → `{"stats": {stat: value}, "seed": int}` for items
  with per-instance rolls;
- `unlocked_weapon_ids`: item IDs of weapons unlocked at the hub weapon rack.

`InventoryManager.export_single_equipment_ids()` writes the IDs.
`export_equipped_rolls()` writes the roll dictionaries. On load,
`restore_from_save()` looks each ID up through the `ItemRegistery` autoload,
creates an `InventoryItem`, and applies `item_rolls` with
`apply_roll_data()`. After restoring, the player unlocks whichever weapon is held,
so an older save with a weapon in hand still counts as unlocked.

That means:

- renaming an item's `id` breaks every existing save reference;
- reusing an old `id` for a new item silently restores the new item;
- deleting an item resource silently drops it from the load;
- changing an item's slot type can make its saved slot invalid, so it is skipped;
- the registry must have scanned the item before the player loads (it is an
  autoload and scans at startup);
- the save is only as stable as the item IDs;
- a rolled item without saved roll data loads with its authored stats.

Unknown IDs produce a warning and are collected in `InventoryManager._unknown_ids`,
but nothing displays them. See
[NP-033](known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

**The bag is not saved.** `InventoryManager.storage` is runtime-only; the legacy
`storage_ids` field is only read by the v6 migration. A rolled item left in the
bag loses its roll on reload.

---

## What is saved and what is not

| State | Saved? | Notes |
| --- | --- | --- |
| Base player stats | Yes | Every int/float export on `CharacterStats` |
| Cash | Yes | Only `PlayerStats.cash`, through `Player.get_cash()` |
| Equipped item IDs | Yes | Slot-keyed dictionary |
| Equipped item rolls | Yes | Slot-keyed `item_rolls` dictionaries |
| Ring levels and slots | Yes | `ring_levels`, `equipped_rings` |
| Unlocked weapon IDs | Yes | `unlocked_weapon_ids`; older saves default empty |
| Play time | Yes | Accumulated per game scene |
| Current health | No | `health.fill()` resets to full |
| Equipment bonuses | No | Recomputed from item strategies after load |
| Bag items and their rolls | **No** | Storage is runtime-only |
| Run active flag | No | Session-only |
| Current depth / room | No | Session-only |
| Enemy kills | Counter only, always zero | Not connected |
| Runs beaten | No | Never written |
| Item quantities | **No** | Restored as 1 |
| Affixes / `bonus_stats` | **No** | Lost |
| Item cooldowns | **No** | Reset |
| Shop stock | No | Runtime-only; hub entries are unlimited |
| Ring levels and weapon unlocks | Yes | Permanent hub upgrades |
| Hub chest unlocked flag | Written in `GameData` | Never read back; the chest uses the in-memory run result |
| Generated `SHOP` room | No | Hub shops only |

Item quantity loss is particularly visible for stackable items: a save writes one
ID per slot and a load creates quantity 1. See
[NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

---

## When saving happens

The current source calls `SaveManager.save_game()` from these places:

```text
Pause menu → Quit in the hub
    SaveManager.save_game(1)
    change scene to main menu

RunManager.end_run()
    SaveManager.save_game()
    reload the game scene

Successful wares-shop purchase
    ShopPanel._on_buy_pressed()
    SaveManager.save_game()

Ring shop buy, equip or unequip
    RingShopPanel
    SaveManager.save_game()

Weapon rack unlock/take or put away
    WeaponRackPanel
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
- A player who quits during a run is warned, then loses the run without a save:
  the warning's Quit calls `RunManager.abandon_run()`. Nothing can be saved during a
  run (decided 2026-12-02).

`SaveManager.save_game()` returns a boolean, but the pause menu ignores it. A
failed write is silent except for engine output. See
[NP-052](known-problems.md#np-052-save-errors-have-no-user-facing-feedback).

---

## When loading happens

`Player._ready()`:

1. Connects `InventoryManager.stats_changed` to `_on_inventory_changed()`.
2. Calls `SaveManager.load_game(1)`.
3. That loads the save, restores equipment/rings and rebuilds total stats.
4. Calls `_on_inventory_changed()` again.
5. Calls `health.fill()`.

The current sequence is:

```gdscript
inventory_manager.stats_changed.connect(_on_inventory_changed)
SaveManager.load_game(1)
_on_inventory_changed()
health.fill()
```

`PlayerStats` gained `ring_levels` / `equipped_rings` and later
`unlocked_weapon_ids` with empty defaults, so saves made before those features
load without them and the version did not change for either addition.

`SaveManager.load_game(1)`:

1. Returns `false` if the file does not exist.
2. Loads with `CACHE_MODE_REPLACE`.
3. Returns `false` if the resource is not a `SaveGame`.
4. Returns `false` if `version` is newer than `SaveGame.CURRENT_VERSION`.
5. Calls `SaveMigration.migrate()` when `version` is older.
6. Stores the resource in `current_save`.
7. Calls `player.load_from_save_data(current_save.player_stats)`.
8. Calls `game_manager.load_from_save_data(current_save.game_data)`.
9. Prints `Game loaded succefully from ...` and returns `true`.

`Player.load_from_save_data(source)`:

1. Replaces `stats.base` with `source.duplicate(true) as PlayerStats`.
2. Emits `cash_changed` with `get_cash()` so any live listener refreshes.
3. Restores equipped item IDs and their rolls through `InventoryManager`.
4. Restores rings through `RingComponent.restore()` and applies them.
5. Calls `_on_inventory_changed()` to sync sources and rebuild `stats.total`.
6. Unlocks the held weapon, if any, so a save made before the weapon rack still
   treats it as owned.
7. Drops any legacy `recovery_pickup_ids` back into the level, then clears them.

The saved cash, `item_rolls`, `ring_levels`, `equipped_rings` and
`unlocked_weapon_ids` are already part of the duplicated `PlayerStats`; they are
not copied into separate fields.

If any step returns `false`, the player keeps `average_skeleton.tres`. There is
no error panel and no "new game" flow. The HUD waits for the player's ready
signal and then reads whatever stats the player ended up with.

### Version gate

`SaveGame.CURRENT_VERSION` is **8**. A file with a newer version is refused:

```text
Save at ... is version N, newer than 8 — discarding
```

A file with an older version is passed to `SaveMigration.migrate()`:

- v6 → v7 converts the old equipped array to slot-keyed IDs, turns spare stored
  body items into `recovery_pickup_ids`, and drops old ring items with warnings;
- v7 → v8 is a no-op that leaves `item_rolls` empty, so old items keep their
  authored stats instead of being rerolled.

There is no backup and no user-facing prompt. `load_game()` returns `false` for
a newer file and the caller does not delete it. The next successful save writes a
new version-8 file over the old one. If you need to preserve an old save, copy
it out of the `user://` directory before launching a build with a different
version.

See [NP-028](known-problems.md#np-028-a-version-mismatch-discards-the-save).

---

## Round-trip behaviour

A successful save/load round trip preserves:

- every base stat on `CharacterStats`;
- `PlayerStats.cash`;
- equipped item IDs and their slots;
- equipped item rolls (`item_rolls`);
- ring levels and worn ring slots;
- unlocked weapon IDs;
- play time at the moment of the save.

It does not preserve:

- current health;
- run state;
- bag contents or bag item rolls;
- item quantities;
- affixes or `bonus_stats`;
- cooldowns;
- `runs_beaten`;
- shop stock;
- any kill or room statistics.

A character saved with the sword in Hand and the helmet in Head loads with those
items equipped, their rolls restored, and the correct strategy-derived bonuses.
A character saved with a rolled chestplate in Chest loads the same rolled value,
not a new roll.

### Manual verification

Use this to verify the current save path:

1. Delete `user://save_slot_1.tres` (or rename it).
2. Start the game and confirm the HUD shows 0 cash (next to the coin).
3. Kill an enemy. The HUD must show its reward exactly once.
4. Reach a treasure room, open its chest, choose an item, and check the stat
   sheet after equipping it.
5. Return to the hub after ending the run, then use the pause-menu Quit path to
   save. Run progress itself is not saved.
6. Inspect `user://save_slot_1.tres`: `cash` must equal the HUD value,
   `single_equipment_ids` must match the equipped slots, and `item_rolls` must
   hold the rolled stats. `storage_ids` is legacy and is not written.
7. Restart and click Play. Cash, the selected chest item, its roll, ring levels
   and unlocked weapons must match.
8. Equip a health item, take damage, then quit to the menu. Relaunch: health is
   full, because current health is not saved.
9. Start a run, take damage, quit from the warning. Relaunch: the run is gone,
   and the next Quit in the hub saves without a warning.

---

## Settings

`SettingsManager` reads and writes `user://settings.cfg`, separate from the save
file. It stores:

```text
[audio] master_volume, music_volume, sfx_volume
[graphics] fullscreen, vsync, pixel_filter, render_scale, outlines
```

It applies the audio buses, window mode, VSync, 3D render scale and the character
outline. The pixel filter value is stored and exposed but `_apply_pixel_filter()`
is still a stub. Changes request a delayed save; `SettingsPanel` in the main and
pause menus exposes sliders for audio and render scale, checkboxes for
fullscreen, VSync, pixel filter and outlines, and a reset button. See
[NP-026](known-problems.md#np-026-pixel-filter-setting-is-a-no-op) for the
remaining limit.

---

## Known save/stat limitations

- Cash is saved on `PlayerStats.cash`; the earlier startup regression is fixed.
- No run save, resume, checkpoint, or autosave.
- One hardcoded slot and no load/new-game UI.
- A newer save version is discarded; older versions go through
  `SaveMigration` (v6→v7→v8). There is no backup or prompt.
- Health, run state, bag contents, quantities, affixes, cooldowns, and shop stock
  are not saved.
- Item IDs are the only link to item definitions; renaming or reusing IDs
  changes what a save restores.
- Equipped item rolls are saved; bag item rolls are not.
- Ring levels and unlocked weapon IDs are saved; the wares shop's debug stock is
  not.
- Kill and run statistics are never recorded.
- Save failures have no UI.
- Defence, i-frames and life steal still have no gameplay effect.

The complete register is in [Known problems](known-problems.md).

*China #1*
