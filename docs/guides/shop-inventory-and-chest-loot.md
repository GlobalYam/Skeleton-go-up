# Chest-first implementation runbook

> **Status:** historical implementation proposal, not a current-state reference.
> It describes proposed treasure chest, ground-item pickup/comparison,
> equipment-only inventory, optional backpack, and hub shop work. Check the live
> source before following any step; some foundations and fixes have since landed.
>
> The cash single-source repair in the old Step 4.1 is already implemented:
> cash lives on `PlayerStats.cash`, and the player loads/saves it. Do not apply
> that old repair again. Treasure-room chests and a stock-backed hub shop now
> exist; there is still no generated `SHOP` room, selling, or item-upgrade path.
>
> **Implementation order:** **chest → ground pickup → equipment-only inventory →
> shop**. The chest comes first because it exercises the complete
> `acquire → replace → return old item → drop → compare` flow. Once that pipeline
> exists, the ground pickup and shop are thin wrappers around the same code.
>
> **Phase 1 includes the small inventory foundation the chest needs.** That is
> deliberate. Do not build a temporary bag-only chest first; you would have to
> rewrite it when equipment-only mode arrives.
>
> **If implementing this proposal now, first audit the current inventory and
> cash source.** Cash repair is complete, but the later proposed chest, pickup,
> equipment-only UI, and shop steps may not match current code. Section 0 below
> is a historical checkpoint; it is retained for context, not as a current audit.
>
> **2026-11-20 update:** Per-instance random stats are now implemented for
> chest and pickup items through `StatRollRange`, `ItemFactory`, and
> `InventoryItem.rolled_stats`; equipped rolls save in `PlayerStats.item_rolls`
> (save v8). The shop still creates plain items and does not roll. Tag-based
> loot pools are scaffolded but blocked by a registry stub. Use
> [Inventory](../inventory.md) and [Adding an item](adding-items.md) for the
> current item workflow; the steps below remain historical.

---

## 0. Read this before touching a file

### 0.1 Current checkpoint

This checkpoint was audited against an older `Chest` branch snapshot and is not
the current repository state. The current project has a single `PlayerStats.cash`
owner and a successful headless boot. Treat the detailed status lists in this
section as historical notes until they are rechecked against the current source.

The important distinction for this runbook is:

- the stat, strategy, save-sheet, and inventory data foundations are present;
- the shared acquisition method exists but is misspelled and unused;
- the chest, comparison UI, pickup prompt, equipment-only UI, shop, and complete
  cash path are not implemented.

#### Implemented and safe to build on

- `StatsComponent` is the runtime stat owner. `player.stats.base` is the saved
  base sheet (a `PlayerStats` for the player); `player.stats.total` is what
  gameplay reads.
- `CharacterStats.stat_names()` is the source of truth for stat names. It
  includes `stance`, `windup_time`, and `recovery_time` as well as the older
  stats. Do not hardcode the old ten-stat list.
- Item `.tres` resources use `ItemData.strategies` (`StatBonusStrategy`), and
  `EquipmentData.get_effective_stats()` derives the tooltip dictionary from
  them.
- `Player._on_inventory_changed()` syncs worn items into `StatsComponent` as
  `RUN` sources: it removes sources that are no longer worn, adds each new
  `InventoryItem`, and calls `stats.rebuild()` once. The `stats_changed`
  connection is already made in `Player._ready()`.
- `InventoryManager` already has the equipment-only flag and slot helpers:
  `backpack_enabled`, `get_equipped_item()`, `remove_equipped()`,
  `find_free_slot()`, and `resolve_target_slot()`. `backpack_enabled` defaults
  to `false` and is not overridden in `skellington.tscn`.
- `InventoryManager.aquire_item()` already contains the target acquisition
  body (validation, optional bag behavior, target resolution, stacking,
  returning the replaced item, and one `stats_changed` emission). Only the name
  is wrong. It has no callers at this checkpoint.
- `InventoryManager.preview_delta(candidate, target_slot, stats)` already uses
  the `StatsComponent` API correctly. It builds a separate `CharacterStats`
  preview from `stats.get_stat_strategies(current)` plus the candidate’s
  strategies. `apply_equipment_bonuses()` no longer exists.
- `RoomData.loot_mode` and `loot_choice_count` exist. The treasure resource is
  still in `PICKUPS` mode; it does not override `loot_choice_count`, so it uses
  the default of `3` once switched to `CHEST`.
- `Scenes/UI/chest_panel.tscn` is an empty 40×40 `Control`, and `game_ui.tscn`
  already contains an empty `ChestPanel` instance. There is no chest script,
  panel script, or chest scene under `Scenes/Items/`.
- `RunManager.end_run()` saves before reloading, and the pause-menu hub quit
  saves. `SaveGame.CURRENT_VERSION` is `8` (this checkpoint originally said 6;
  v6/v7 saves migrate to v8).
- Save/load already carries the base `PlayerStats` sheet and item ID arrays.
  `PlayerStats.cash` exists as the intended saved field, but it is not yet
  populated by the current player hooks.

#### Partial or broken at this checkpoint

- `Player` still declares `var cash: int = 0`. This is a duplicate of
  `PlayerStats.cash` and must be deleted.
- `Player._ready()` emits `cash_changed.emit(cash)` from that local field. It
  does not crash, but it announces the wrong owner and always starts from `0`.
- `Player.add_cash()` only emits the signal; it never increases any cash value.
  Enemy and prop cash rewards therefore do nothing.
- `Player.spend_cash()` checks the duplicate local `cash`, then writes
  `stats.cash` on the `StatsComponent`, which has no such property. If anything
  calls it, that line raises an invalid-property error.
- `Player` has no `get_cash()` method. The HUD reads `player.cash` directly, so
  the UI is currently tied to the duplicate field.
- `Player.populate_save_data()` copies the base stats and item IDs but never
  copies cash. A save always writes the snapshot’s default `PlayerStats.cash`
  (`0`) instead of the runtime value.
- `Player.load_from_save_data()` emits the duplicate local `cash`, not the cash
  that arrived in the duplicated saved `PlayerStats`. The loaded sheet is
  correct, but the signal payload is not.
- `Player.drop_item()` unequips through `InventoryManager.unequip_slot()`, which
  requires an empty backpack slot. It then removes the item from storage and
  creates a pickup from `item.data` only, so quantity, affixes, and the
  `InventoryItem` identity are lost. There is no `drop_item_instance()`.
- `ItemPickup._ready()` always replaces `inventory_item` with
  `InventoryItem.new(item_data)`, so a pickup cannot preserve a supplied item.
  `_instantiate_model()` has no icon fallback for items without a 3D model.
- `InventoryManager.equip_item()` still uses the old behavior: it moves the
  replaced item into `storage` and refuses the swap when storage is full. In
  equipment-only mode that storage is a hidden bag. Do not use
  `equip_item()` as the chest path; use the shared acquisition method.
- `InventoryPanel` duplicates `preview_delta()` and `_target_slot_for()`, always
  shows the bag column, ignores `backpack_enabled`, and does not connect the
  secondary (drop) action for equipment slots. Its local preview is
  functionally similar but separate from the manager, so the chest, HUD, and
  inventory can disagree.
- `ItemTooltip.show_for()` accepts a `context` dictionary but calls
  `_build_stats(item)` without it. The comparison delta is discarded. The
  tooltip also always follows the cursor and always shows the description.
  `_build_hints()` reads `from_equipment` but ignores `backpack_enabled` and
  `show_hints`, so it cannot switch modes or suppress hints on a comparison
  card.
- `PlayerInteractComponent` still uses “last area entered”, calls
  `GameUI.hide_all()` on area exit, and has no prompt text, priority, or
  comparison data. `InteractComponent` only forwards `interact()`.
- `GameUI` has no modal API. It toggles the inventory and the pause flag
  directly, and it has no chest/shop methods. `PauseMenu` also owns
  `get_tree().paused`, which is the existing pause/inventory desynchronization
  described in [NP-005](../known-problems.md#np-005-pause-and-inventory-overlays-can-desynchronise).
- `InventoryPanel` and `ItemTooltip` still contain debug `print()` calls. Remove
  them while touching those files; they do not affect behavior but make the
  console noisy.

#### Not implemented

- Chest scene/script, comparison widget, populated chest panel, chest spawning,
  and `GameUI` chest/modal wiring.
- Ground pickup prompt, priority/nearest interaction targeting, HUD prompt, and
  the swap-and-drop pickup path.
- Equipment-only UI gating. The manager flag exists, but the panel still shows
  the bag, and the old equip path still uses hidden storage.
- Shop stock resources, shopkeeper stock, shop panel, and `GameUI` shop wiring.
- A complete cash path: single owner, getter, mutators, HUD refresh, and save
  copy. Step 4.1 is the prerequisite repair for all cash acceptance tests.

Use this as the implementation status summary:

| Area | State | What remains |
|---|---|---|
| Stats and strategies | Implemented | Keep `stats.base`, `stats.total`, `ItemData.strategies`, and `CharacterStats.stat_names()` |
| Inventory data | Partial | Rename `aquire_item()`; use its replacement path; keep old `equip_item()` out of the chest; finish drop preservation |
| Inventory UI | Partial | Hide bag by default, gate equipment clicks, connect right-click drop, remove duplicate preview/resolver, pass `backpack_enabled` |
| Tooltip and comparison | Partial | Context-aware tooltip; static/compact mode; shared preview; `ItemComparisonView` missing |
| Interaction | Legacy | Prompt contract, priority/nearest target selection, HUD prompt, no `hide_all()` on area exit |
| Chest | Not started | `LootChest`, comparison view, panel contents, `GameUI` modal, `BaseRoom` spawn, treasure resource |
| Ground pickup | Not started | Prompt data, priority targeting, HUD prompt, shared acquire path |
| Shop | Not started | Stock resources, shopkeeper stock, shop panel, purchase/save flow |
| Cash | Broken, not startup-blocking | Remove `Player.cash`; add `get_cash()`; fix `add_cash()`/`spend_cash()`; copy cash in save and announce the saved value on load; update HUD |
| Save | Partial | Base stats and item IDs round-trip; cash is omitted from `populate_save_data()`; run-end save exists |

The current build is a valid starting point for the stat and inventory data
work, but it is **not** a valid baseline for cash or chest acceptance tests. Do
Step 4.1 before testing enemy rewards, the HUD total, or any shop purchase.

### 0.2 The new stat system contract

Every code block below must follow these rules. The old `PlayerStats.STAT_ORDER`,
`total_*` getters, `bonus_*` fields, and `update_equipment_bonuses()` are gone.

- `player.stats` is a `StatsComponent`, not a `PlayerStats` resource. Read
  gameplay values from `player.stats.total.<stat>`.
- `player.stats.base` is the starting sheet. For the player it is a
  `PlayerStats` save record; cast it when accessing save-only fields such as
  `cash`.
- Item bonuses come from `ItemData.strategies`. Never read
  `EquipmentData.bonus_*` or `PlayerStats.bonus_*`; those fields no longer exist.
- Iterate `CharacterStats.stat_names()`. Never hardcode `STAT_ORDER` or the old
  ten-stat list. A new stat is one export on `CharacterStats`.
- Synchronize worn items through `StatsComponent`:
  remove `RUN` sources that are no longer worn, add each new `InventoryItem` as
  a source with `item.data.strategies`, then call `stats.rebuild()` once.
- Preview a swap without mutating the player:
  take `stats.get_stat_strategies(current_item)`, add the candidate’s
  `StatStrategy` entries, run
  `StatsComponent.apply_strategies(preview, stats.base, held)`, and compare
  `preview` with `stats.total`.
- Format stats with `CharacterStats.get_stat_label()` and
  `CharacterStats.format_key_value()`. Do not reach into
  `CharacterStats._stat_names`; use the public `stat_names()` method.
- `PlayerStats` remains the save record (`SaveGame.player_stats`). Its
  `cash`, `inventory`, `equipped_ids`, and `storage_ids` fields are not part of
  `CharacterStats` or `StatsComponent`. `equipped_ids` and `storage_ids` are the
  fields the save actually restores; `PlayerStats.inventory` is currently
  dormant and must not be used as a second item store.
- **Cash has exactly one owner: `PlayerStats.cash`.** There is no `Player.cash`
  field, no HUD cash cache, and no second cash field on a manager or shop.
  Read cash through `Player.get_cash()`; mutate it only through
  `Player.add_cash()` and `Player.spend_cash()`. `cash_changed` is a
  notification, not storage.
- **The stat migration is merged.** The remaining work is integration repair,
  not a second stat system. Do not add a parallel inventory path to work around
  the misspelled acquisition method or the old `equip_item()` behavior.

### 0.3 The target behavior

| System | Target behavior |
|---|---|
| Treasure room | Spawns one chest with three distinct item choices. |
| Chest claim | The player picks exactly one item. The chest opens, cannot be looted again, and the UI closes. |
| Occupied slot | The new item replaces the old one. The old item is returned to the world as a pickup. |
| Empty slot | The new item is equipped immediately. |
| Ground item | Near an item, the prompt shows the item name plus two comparison tooltips: `NEW` and `EQUIPPED`. Pressing interact picks up the new item and drops the old one. |
| Inventory | Shows equipment first. The bag is hidden by default. `InventoryManager.backpack_enabled = true` restores the optional bag. |
| Shop | The hub shopkeeper sells items for existing cash. Purchases use the same acquire/replace/drop pipeline and save cash. |

### 0.4 Rules for the whole implementation

1. **One source of truth for acquisition.**
   `Player.acquire_item()` calls `InventoryManager.acquire_item()`. That method
   returns the replaced item. The caller never equips or drops manually.
2. **One source of truth for comparison.**
   `InventoryManager.preview_delta()` computes stat changes using the
   `StatsComponent` base/total sheets and item strategies.
   `ItemComparisonView` renders the two tooltips. Chest, HUD, inventory, and shop
   all use those two things.
3. **One source of truth for stats.**
   `StatsComponent.base` and `StatsComponent.total` own the numbers. Item
   strategies are sources; the player syncs them on `stats_changed` and calls
   `rebuild()` once. Do not reintroduce bonus fields or a second preview sheet
   built from `PlayerStats`.
4. **The inventory mode is a flag, not a fork.**
   `backpack_enabled = false` is the default. Set it to `true` only to test the
   optional bag. Do not keep two copies of the acquisition code.
5. **Cash has one owner.**
   The only stored cash value is `PlayerStats.cash` on the player's saved base
   sheet. `Player` exposes `get_cash()`, `add_cash()`, and `spend_cash()`; the
   HUD and shop read the getter and never keep their own cash value.
   `cash_changed` only tells listeners to refresh.
6. **Do one phase, run the checkpoint test, then continue.**
   Do not implement the shop before the chest works.

### 0.5 Execution order at a glance

Use this as a progress checklist:

- [x] Phase 1.1: add `LootMode` to `RoomData`.
- [x] Shared stat sync and manager preview: `Player._on_inventory_changed()` and
      `InventoryManager.preview_delta()` already use `StatsComponent`.
- [ ] Step 4.1 (prerequisite, even though the shop is Phase 4): repair cash
      ownership, getter/mutators, save copy, and HUD read.
- [ ] Phase 1.2: rename `aquire_item()` to `acquire_item()`; add
      `Player.acquire_item()`/`drop_item_instance()`; preserve the full item on
      dropped pickups; route inventory drops through the new helpers.
- [ ] Phase 1.3–1.4: create the chest scene and script.
- [ ] Phase 1.5–1.6: make static tooltips and the two-card comparison view.
- [ ] Phase 1.7–1.8: build the chest panel and wire `GameUI` modal ownership.
- [ ] Phase 1.9–1.10: spawn the chest from `BaseRoom`; set the treasure resource
      to `CHEST` with three choices.
- [ ] Phase 1.11: pass the chest acceptance test.
- [ ] Phase 2: ground prompt, nearest/priority targeting, swap-and-drop.
- [ ] Phase 3: hide the bag by default; keep optional backpack mode working.
- [ ] Phase 4 after 4.1: add shop stock, shop panel, purchase/save flow.
- [ ] Phase 5: remove test changes, run the final acceptance matrix.

---

## Phase 1 — Chest (start here)

### Definition of done

Phase 1 is finished when all of these are true:

- The treasure room spawns a chest instead of a direct pickup.
- The chest offers three distinct items.
- Hovering an offer shows two tooltips: `NEW` and `EQUIPPED`.
- Clicking an offer equips it.
- If the chosen slot was occupied, the old item appears on the ground.
- The chest opens, makes the claim sound/animation once, and cannot be looted
  again.
- Cancelling the panel leaves the chest unclaimed and still usable.

Do not move on until this test passes.

### Step 1.1 — Confirm loot mode on `RoomData`

**File:** `Scripts/Resources/room_data.gd`

This part is already implemented. Keep the enum and exports:

```gdscript
enum LootMode {
	PICKUPS,
	CHEST,
}

@export var loot_mode: LootMode = LootMode.PICKUPS
@export_range(1, 5, 1) var loot_choice_count: int = 3
```

Keep the existing fields:

```gdscript
@export var loot_table: Array[ItemData] = []
@export var loot_count: int = 1
```

`loot_count` remains the count for `PICKUPS`. `loot_choice_count` is only used by
`CHEST`.

**Checkpoint:** open any `.tres` room resource. The inspector should show
`Loot Mode` and `Loot Choice Count`. Existing resources should still default to
`PICKUPS`, so nothing changes yet.

### Step 1.2 — Finish the shared acquisition foundation

This is the only inventory code the chest needs. Part of the foundation is
already in `InventoryManager`; the rest is a small correction plus the player
handoff. Finish it in place; do not create a parallel inventory class.

At `HEAD 39dba28`:

- already present: `backpack_enabled`, `get_equipped_item()`,
  `remove_equipped()`, `find_free_slot()`, `resolve_target_slot()`,
  `aquire_item()` (the body of the target method), and the `StatsComponent`
  version of `preview_delta()`;
- still missing: the `acquire_item()` spelling, `Player.acquire_item()`,
  `Player.drop_item_instance()`, and full-item pickup preservation;
- still wrong: `Player.drop_item()` uses the old bag-based unequip path;
- already correct: `Player._on_inventory_changed()` synchronizes worn-item
  strategies.

Do the work in this order: verify the manager helpers, rename the acquisition
method, confirm the preview, then add the player handoff and pickup preservation.

#### 1.2.1 Verify the mode flag and slot helpers (already implemented)

**File:** `Scripts/Managers/inventory_manager.gd`

The flag and helpers below are already in the source. Keep them:

```gdscript
@export var backpack_enabled: bool = false


func get_equipped_item(slot: EquipmentSlot.Type) -> InventoryItem:
	return equipment.get(slot, null) as InventoryItem


func remove_equipped(slot: EquipmentSlot.Type) -> InventoryItem:
	var item := equipment.get(slot, null) as InventoryItem
	if item == null:
		return null
	equipment[slot] = null
	stats_changed.emit()
	return item


func find_free_slot(item: InventoryItem) -> EquipmentSlot.Type:
	if item == null or not item.is_equippable():
		return EquipmentSlot.Type.NONE

	var item_slot := item.get_slot_type()
	if item_slot != EquipmentSlot.Type.RING_1:
		return item_slot if equipment.get(item_slot) == null \
			else EquipmentSlot.Type.NONE

	for ring_slot in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		if equipment.get(ring_slot) == null:
			return ring_slot
	return EquipmentSlot.Type.NONE
```

`find_free_slot` returns the actual slot. This matters for rings: an item’s
`get_slot_type()` is `RING_1` for both ring slots, but the player may really need
`RING_2`.

`backpack_enabled` is `false` by default and there is no override on the
`InventoryManager` node in `skellington.tscn`. Do not describe the current game
as “backpack mode”; the flag is false, but the UI hides nothing and the old
`equip_item()` path still uses `storage` behind the scenes.

#### 1.2.2 Verify target-slot resolution (already implemented)

The method below is already after the helpers. Keep it:

```gdscript
func resolve_target_slot(
	item: InventoryItem,
	preferred_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE
) -> EquipmentSlot.Type:
	if item == null or not item.is_equippable():
		return EquipmentSlot.Type.NONE

	if preferred_slot != EquipmentSlot.Type.NONE \
			and _is_valid_slot_for_item(item.data, preferred_slot):
		return preferred_slot

	var item_slot := item.get_slot_type()
	if item_slot != EquipmentSlot.Type.RING_1:
		return item_slot

	# Prefer an existing ring stack that has room.
	for slot in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		var worn := equipment.get(slot, null) as InventoryItem
		if worn != null and worn != item \
				and worn.can_stack_with(item) \
				and worn.quantity + item.quantity <= worn.data.max_stack_size:
			return slot

	# Otherwise use the first empty ring slot, then fall back to ring 1.
	if equipment.get(EquipmentSlot.Type.RING_1) == null:
		return EquipmentSlot.Type.RING_1
	if equipment.get(EquipmentSlot.Type.RING_2) == null:
		return EquipmentSlot.Type.RING_2
	return EquipmentSlot.Type.RING_1
```

`preferred_slot` lets the shop or inventory UI force a specific ring slot. The
chest and ground pickup leave it as `NONE` and let the manager choose.

#### 1.2.3 Rename `aquire_item()` to `acquire_item()`

This is the pipeline every feature uses. The body already exists in
`InventoryManager.aquire_item()`; rename that one method to `acquire_item()`.
There are no callers at this checkpoint, so the change is local to the manager.
Do not add an alias or a second acquisition path.

The body below is the target contract. The current method is semantically
equivalent; keep its existing behavior when you rename it.

```gdscript
func acquire_item(
	item: InventoryItem,
	preferred_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE
) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"reason": "",
		"target_slot": EquipmentSlot.Type.NONE,
		"old_item": null,
		"merged": false,
		"went_to_bag": false,
	}

	if item == null or not item.is_valid():
		result["reason"] = "Invalid item."
		return result

	# Optional backpack mode keeps the old behavior.
	if backpack_enabled:
		if _add_to_existing_stack(item):
			result["ok"] = true
			result["merged"] = true
			stats_changed.emit()
			return result

		var free_slot := find_free_slot(item)
		if free_slot != EquipmentSlot.Type.NONE and equip_item(item, free_slot):
			result["ok"] = true
			result["target_slot"] = free_slot
			return result

		if add_item(item):
			result["ok"] = true
			result["went_to_bag"] = true
			return result

		result["reason"] = "Backpack full."
		return result

	# Default equipment-only mode.
	if not item.is_equippable():
		result["reason"] = "No equipment slot for this item. A backpack is required."
		return result

	var target_slot := resolve_target_slot(item, preferred_slot)
	if target_slot == EquipmentSlot.Type.NONE:
		result["reason"] = "This item cannot be equipped."
		return result

	var previous := equipment.get(target_slot, null) as InventoryItem
	if previous != null and previous != item \
			and previous.can_stack_with(item) \
			and previous.quantity + item.quantity <= previous.data.max_stack_size:
		previous.quantity += item.quantity
		result["ok"] = true
		result["merged"] = true
		result["target_slot"] = target_slot
		stats_changed.emit()
		return result

	# Remove the incoming item from any other storage/slot before equipping it.
	for i in storage.size():
		if storage[i] == item:
			storage[i] = null
	for slot in equipment:
		if slot != target_slot and equipment[slot] == item:
			equipment[slot] = null

	if previous != null and previous != item:
		equipment[target_slot] = null
		result["old_item"] = previous

	equipment[target_slot] = item
	result["ok"] = true
	result["target_slot"] = target_slot
	stats_changed.emit()
	return result
```

Important properties of this method:

- It never drops anything itself. It returns `old_item`; the caller decides where
  to drop it.
- It emits `stats_changed` exactly once on success.
- If the item cannot be carried, `ok` is `false` and `reason` is user-readable.
- It tolerates an item that came from the bag or another slot.
- In backpack mode it preserves the existing behavior, including stacking.
- In equipment-only mode it deliberately **does not** call
  `InventoryManager.equip_item()`. The old `equip_item()` sends the replaced
  item to `storage` and fails when storage is full; the acquisition path returns
  the old item to the caller instead. Do not route the chest through
  `equip_item()`.

#### 1.2.4 Add stat preview on `StatsComponent`

The comparison widget needs a non-destructive preview. The preview must use the
same base sheet and strategies as gameplay, so an item’s `strategies` are the
only source of its stat changes.

`InventoryManager.preview_delta()` at this checkpoint already matches the target
below. Keep it; it already uses the merged `StatsComponent` API. The `stats`
parameter is the player’s `StatsComponent`, not a `PlayerStats` resource:

```gdscript
func preview_delta(
	candidate: InventoryItem,
	target_slot: EquipmentSlot.Type,
	stats: StatsComponent
) -> Dictionary:
	if stats == null or stats.base == null or candidate == null \
			or not candidate.is_equippable() \
			or target_slot == EquipmentSlot.Type.NONE:
		return {}

	var current := equipment.get(target_slot, null) as InventoryItem
	if current == candidate:
		return {}

	# Everything the player holds now, minus the item that would come off.
	# The preview sheet is a CharacterStats of its own, so the player is untouched.
	var held: Array[StatStrategy] = stats.get_stat_strategies(current)
	if not stats.has_source(candidate):
		held.append_array(StatsComponent.stat_strategies_in(candidate.data.strategies))

	var preview := CharacterStats.new()
	StatsComponent.apply_strategies(preview, stats.base, held)

	var delta: Dictionary = {}
	for key: StringName in CharacterStats.stat_names():
		var change := float(preview.get(key)) - float(stats.total.get(key))
		if not is_zero_approx(change):
			delta[key] = change
	return delta
```

Why this implementation is correct:

- `CharacterStats.stat_names()` finds every stat automatically, including
  `stance`, `windup_time`, and `recovery_time`.
- Item stat changes are `StatBonusStrategy` entries in `ItemData.strategies`.
- `stats.get_stat_strategies(current)` removes the item being replaced. Add the
  candidate’s stat strategies and run them in source order.
- `stats.total` is the current gameplay value. Compare the preview with that.
- Stacking is still a placeholder in the inventory; the stat strategies do not
  multiply by quantity. Keep the preview strategy-based even when two identical
  stackable items merge.

At this checkpoint the manager preview has no caller: the inventory panel still
has a duplicate local implementation, and the tooltip throws the context away.
Phase 3 fixes both. Do not “restore” the removed
`update_equipment_bonuses()` API; it does not exist.

**Checkpoint:** the project already gets past `Player._ready()` at this
checkpoint. Do not confuse that with working cash: `add_cash()` is a no-op and
`spend_cash()` is invalid. The chest is not wired yet, so the only visible change
from this step is that the manager has a correctly named acquisition method and
the player can drop returned items without using the bag.

#### 1.2.5 Add the player-facing handoff

**File:** `Scripts/Characters/Player/player_script.gd`

Add this method near `drop_item()`:

```gdscript
func acquire_item(item: InventoryItem) -> Dictionary:
	if inventory_manager == null:
		return {"ok": false, "reason": "No inventory."}

	var result := inventory_manager.acquire_item(item)
	if result.get("ok", false):
		var old_item := result.get("old_item") as InventoryItem
		if old_item != null:
			drop_item_instance(old_item)
	return result
```

`Player.acquire_item()` is the only public entry point for equipping a new item.
It drops the replaced item immediately, so chest/shop/pickup code does not need
to duplicate that logic.

The current `drop_item()` has two problems: it calls
`inventory_manager.unequip_slot()`, which needs an empty bag slot, and it builds
the pickup from `item.data` only. Replace it with this version:

```gdscript
func drop_item(item: InventoryItem) -> void:
	if item == null:
		return

	var slot := _slot_containing(item)
	if slot != EquipmentSlot.Type.NONE:
		var removed := inventory_manager.remove_equipped(slot)
		if removed != null:
			drop_item_instance(removed)
		return

	if inventory_manager.remove_item(item):
		drop_item_instance(item)
```

Add the new helper directly below `drop_item()`:

```gdscript
func drop_item_instance(item: InventoryItem) -> void:
	if item == null or pickup_scene == null:
		return

	var pickup := pickup_scene.instantiate() as ItemPickup
	if pickup == null:
		return
	pickup.setup_from_inventory_item(item)

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	parent.add_child(pickup)
	pickup.global_position = global_position + Vector3.FORWARD * 1.5
```

Why both methods exist:

- `drop_item()` takes an item the player still owns and removes it from the
  inventory first. This is for right-click/drop actions.
- `drop_item_instance()` takes an item that has **already** been removed by
  `acquire_item()`. Calling `drop_item()` on the returned old item would try to
  remove it twice.

#### 1.2.6 Keep `StatsComponent` in sync (already implemented)

**File:** `Scripts/Characters/Player/player_script.gd`

`InventoryManager.stats_changed` already drives stat sources. Keep this method
as it is:

```gdscript
func _on_inventory_changed() -> void:
	var worn := inventory_manager.get_equipped_items()
	for source in stats.get_sources(StatsComponent.Group.RUN):
		if not source in worn:
			stats.remove_source(source)
	for item in worn:
		if not stats.has_source(item):
			stats.add_source(item, item.data.strategies, StatsComponent.Group.RUN)
	stats.rebuild()
```

Rules for this sync:

- The source is the `InventoryItem`, not its `ItemData`. Two identical hats must
  remain two strategy sources.
- Add the item’s `strategies` array; do not copy legacy `bonus_*` fields.
- Remove sources before adding new ones, then call `rebuild()` exactly once.
  `HealthComponent` clamps current health on `stats.changed`.
- The `stats_changed` connection is made in `Player._ready()`. Do not also call
  this method from a second equip path.

#### 1.2.7 Preserve the full item on dropped pickups

**File:** `Scripts/Items/item_pickup.gd`

The current pickup constructor always replaces `inventory_item` with
`InventoryItem.new(item_data)`, which loses quantity, affixes, and bonus stats.
Add:

```gdscript
func setup_from_inventory_item(item: InventoryItem) -> void:
	inventory_item = item
	item_data = item.data if item != null else null
```

Change `_ready()` so it does not overwrite a supplied item:

```gdscript
func _ready() -> void:
	if inventory_item == null:
		inventory_item = InventoryItem.new(item_data)
	_instantiate_model()
```

Change `_instantiate_model()` to fall back to the item icon. This is needed for
rings and hats that have no 3D model:

```gdscript
func _instantiate_model() -> void:
	if model_scene == null and item_data != null:
		model_scene = item_data.model

	if model_scene != null:
		model_holder.add_child(model_scene.instantiate())
		return

	if item_data == null or item_data.icon == null:
		return

	var sprite := Sprite3D.new()
	sprite.texture = item_data.icon
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.01
	model_holder.add_child(sprite)
```

Adjust `pixel_size` if the world pickup is too large or too small. The important
part is that rings and hats remain visible.

**Checkpoint for Step 1.2:** repair the cash path in Step 4.1 first, then open
the project and press `F5`. The player already finishes `_ready()`, so there is
no startup-crash check to perform. Verify instead:

- `Player.acquire_item()` exists and routes through
  `InventoryManager.acquire_item()`;
- calling it with an occupied slot returns the old item and does not need a free
  bag slot;
- `Player.drop_item()` on a worn item uses `remove_equipped()` and preserves the
  full `InventoryItem` on the pickup;
- enemy rewards increase the HUD total only after Step 4.1 is applied.

The chest is not wired yet. That is expected.

### Step 1.3 — Create the chest scene

The existing chest asset is visual-only. Do not add gameplay code to it; wrap it
in a new scene.

**New file:** `Scenes/Items/loot_chest.tscn`

Create this tree:

```text
LootChest (Node3D)                         ← script: Scripts/Items/loot_chest.gd
├── ChestVisual (instance: res://Assets/3D/asset_scenes/chest.tscn)
└── InteractComponent (instance: res://Scenes/Components/interact_component.tscn)
```

Editor steps:

1. Create a new 3D scene and rename the root `LootChest`.
2. Attach `Scripts/Items/loot_chest.gd` after you create it in Step 1.4. The
   scene can temporarily have no script.
3. Drag `Assets/3D/asset_scenes/chest.tscn` onto the root as a child. Rename the
   child `ChestVisual`.
4. Move/scale only `ChestVisual` so the chest sits on the floor and is roughly
   player-width. Do not edit the imported asset.
5. Drag `Scenes/Components/interact_component.tscn` onto the root. Rename it
   `InteractComponent`.
6. Select `InteractComponent`:
   - `collision_layer = 16`
   - `collision_mask = 0`
   - `monitorable = true`
   - `monitoring = false`
   - `priority = 10` (items use `20`, NPCs use `0`)
7. Open the `CollisionShape3D` under `InteractComponent` and replace the sphere
   with a `BoxShape3D` sized to the chest, for example
   `size = Vector3(1.5, 1.0, 1.0)`. This is the area the player must enter to see
   the chest prompt.
8. Select `ChestVisual/AnimationPlayer/AnimationTree` and confirm `Active = true`.
   If the animation tree is inactive, `playback.travel("open_anim")` does
   nothing.
9. Add a `StaticBody3D` only if the chest should physically block the player.
   This is optional; the interaction area works without it.

Save the scene.

### Step 1.4 — Add the chest script

**New file:** `Scripts/Items/loot_chest.gd`

```gdscript
class_name LootChest
extends Node3D

signal consumed

var offers: Array[InventoryItem] = []
var _claimed: bool = false

@onready var interact_area: InteractComponent = $InteractComponent
@onready var animation_tree: AnimationTree = \
	$ChestVisual/AnimationPlayer/AnimationTree


func setup(items: Array[ItemData], count: int = 3) -> void:
	offers.clear()
	_claimed = false

	var seen: Dictionary = {}
	var pool: Array[ItemData] = []
	for item in items:
		if item == null or seen.has(item.id):
			continue
		seen[item.id] = true
		pool.append(item)

	pool.shuffle()
	for i in mini(maxi(count, 1), pool.size()):
		offers.append(InventoryItem.new(pool[i]))


func get_interaction_prompt() -> String:
	if _claimed or offers.is_empty():
		return ""
	return "Open treasure chest"


func get_interaction_data() -> Dictionary:
	return {"kind": "chest", "chest": self}


func on_interact() -> void:
	if _claimed or offers.is_empty():
		return

	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui != null:
		game_ui.show_chest(self)


func choose(index: int) -> bool:
	if _claimed or index < 0 or index >= offers.size():
		return false

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return false

	var result := player.acquire_item(offers[index])
	if not result.get("ok", false):
		return false

	_claimed = true
	if interact_area != null:
		interact_area.set_deferred("monitorable", false)

	_play_open()
	consumed.emit()
	return true


func _play_open() -> void:
	if animation_tree == null:
		return
	var playback := animation_tree.get("parameters/playback") \
		as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.travel("open_anim")
```

Notes:

- `setup()` is called by the room **before** the chest is added to the tree.
  That is why it only touches `offers` and not `@onready` nodes.
- The treasure table is deduplicated by `ItemData.id`. If an item has an empty
  ID, fix the resource rather than relying on this check.
- The chest does not close its own UI. `ChestPanel` closes the modal after
  `choose()` returns `true`.
- `get_interaction_prompt()` returns an empty string after the claim. Phase 2
  uses that to remove the prompt, but the chest is already disabled through
  `monitorable = false`.

**Checkpoint:** do not run the project yet. `on_interact()` calls
`GameUI.show_chest()`, which is added in Step 1.8. Until that method exists, the
typed call does not parse. Build the panel and `GameUI` wiring first, then run
the project; no chest is spawned until Step 1.9.

### Step 1.5 — Make the tooltip usable as a static comparison card

At this checkpoint `ItemTooltip` has four problems that matter to the comparison
UI:

- `show_for()` accepts a `context` dictionary but calls `_build_stats(item)`
  without it, so `if equipped:` deltas never render;
- `_process()` always calls `_follow_cursor()`, so a tooltip cannot stay inside a
  static comparison column;
- `show_for()` always shows the description and never marks a compact card;
- `_build_hints()` reads only `from_equipment`; it ignores `backpack_enabled`
  and `show_hints`, so it cannot suppress hints on a comparison card or switch
  between bag-mode and equipment-only hints.

The file also still has a debug `print(_build_stats(item), ...)` in
`show_for()`. Remove it while you are here.

**File:** `Scripts/UI/item_tooltip.gd`

Add a cursor flag near the existing constants or variables:

```gdscript
var _follow_cursor_enabled: bool = true
```

Replace `show_for()` with this version:

```gdscript
func show_for(item: InventoryItem, context: Dictionary = {}) -> void:
	if item == null or not item.is_valid():
		hide()
		return

	var data: ItemData = item.data
	icon.texture = data.icon
	title.text = data.item_name

	var meta: Array[String] = []
	if item.is_equippable():
		meta.append(EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())])
	if item.quantity > 1:
		meta.append("x%d" % item.quantity)
	subtitle.text = " - ".join(meta)
	subtitle.visible = not meta.is_empty()

	description.text = data.description
	var compact := bool(context.get("compact", false))
	description.visible = not compact and not data.description.is_empty()

	# This is the actual context fix. The old code called _build_stats(item).
	stats.text = _build_stats(item, context)
	stats.visible = not stats.text.is_empty()

	actions.text = " _-_ ".join(_build_hints(item, context))
	actions.visible = not compact and not actions.text.is_empty()

	icon.custom_minimum_size = Vector2(64, 64) if compact \
		else Vector2(128, 128)

	_follow_cursor_enabled = bool(context.get("follow_cursor", true))
	show()
	if _follow_cursor_enabled:
		_follow_cursor()
```

Change `_process()` so a static card stays where the container puts it:

```gdscript
func _process(_delta: float) -> void:
	if visible and _follow_cursor_enabled:
		_follow_cursor()
```

Replace the hint builder with this context-aware version:

```gdscript
func _build_hints(item: InventoryItem, context: Dictionary = {}) -> Array[String]:
	if not bool(context.get("show_hints", true)):
		return []

	var hints: Array[String] = []
	var worn := bool(context.get("from_equipment", false))
	var backpack := bool(context.get("backpack_enabled", true))

	if item.is_equippable():
		if worn:
			hints.append("LMB  Unequip" if backpack else "RMB  Drop")
		else:
			hints.append("LMB  Equip")

	if not worn:
		hints.append("Drag Move" if backpack else "RMB  Drop")

	return hints
```

The exact hint wording is not important. What matters is that comparison cards pass
`show_hints: false`; they must not show action hints while the player is only
looking at a chest or ground item.

`_build_stats()` is already on the new stat system: it reads
`InventoryItem.get_effective_stats()` (which folds `ItemData.strategies`) and
iterates `CharacterStats.stat_names()`. Keep that implementation. The only
context bug is the call from `show_for()`, which omits `context`, so the
`if equipped:` lines never appear. Do not restore `PlayerStats.STAT_ORDER` or
the old `bonus_*` fields.

**Checkpoint:** the normal inventory tooltip should still follow the mouse. Call
`show_for(item, {"follow_cursor": false, "compact": true})` from the comparison
widget later; it should stay in its container and hide its description and
action hints. The inventory tooltip should now show the `if equipped:` block,
but that block is still produced by the panel’s duplicate preview until Phase 3
routes it through the manager.

### Step 1.6 — Create the reusable comparison widget

**New file:** `Scenes/UI/item_comparison_view.tscn`

Build this tree:

```text
ItemComparisonView (Control)              ← script below
└── HBox (HBoxContainer)
    ├── NewColumn (VBoxContainer)
    │   ├── NewHeader (Label)             “NEW”
    │   └── NewTooltip (instance: res://Scenes/UI/item_tooltip.tscn)
    └── EquippedColumn (VBoxContainer)
        ├── EquippedHeader (Label)        “EQUIPPED”
        ├── EquippedTooltip (instance: res://Scenes/UI/item_tooltip.tscn)
        └── EquippedEmpty (Label)         “Empty slot”
```

Properties:

- Root `ItemComparisonView`:
  - `mouse_filter = MOUSE_FILTER_IGNORE`
  - `custom_minimum_size = Vector2(620, 190)`
- `HBox`: full rect, `theme_override_constants/separation = 12`.
- Both columns: `size_flags_horizontal = SIZE_EXPAND_FILL`,
  `theme_override_constants/separation = 4`.
- `NewHeader`, `NewTooltip`, `EquippedHeader`, `EquippedTooltip`, and
  `EquippedEmpty`: all `unique_name_in_owner = true`. The script uses `%Name`
  references for every one of them.
- `NewHeader` and `EquippedHeader`: font size 16, bold if available.
- `NewTooltip` and `EquippedTooltip`: leave `mouse_filter = IGNORE`; the script
  supplies static/compact context. Compact tooltips shrink their icon to 64×64,
  so the pair fits a 620 px row.
- `EquippedEmpty`: centered text.

**New file:** `Scripts/UI/item_comparison_view.gd`

```gdscript
class_name ItemComparisonView
extends Control

@onready var new_header: Label = %NewHeader
@onready var new_tooltip: ItemTooltip = %NewTooltip
@onready var equipped_header: Label = %EquippedHeader
@onready var equipped_tooltip: ItemTooltip = %EquippedTooltip
@onready var equipped_empty: Label = %EquippedEmpty

var player: Player
var inventory: InventoryManager


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null:
		inventory = player.inventory_manager
	clear()


func show_preview(
	candidate: InventoryItem,
	target_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE
) -> void:
	_ensure_refs()
	if candidate == null or player == null or inventory == null:
		clear()
		return

	if target_slot == EquipmentSlot.Type.NONE:
		target_slot = inventory.resolve_target_slot(candidate)
	if target_slot == EquipmentSlot.Type.NONE:
		clear()
		return

	var equipped := inventory.get_equipped_item(target_slot)
	var is_merge := equipped != null \
		and equipped.can_stack_with(candidate) \
		and equipped.quantity + candidate.quantity \
			<= equipped.data.max_stack_size

	new_header.text = "MERGE" if is_merge else "NEW"
	equipped_header.text = "EQUIPPED"

	new_tooltip.show_for(candidate, {
		"delta": inventory.preview_delta(candidate, target_slot, player.stats),
		"compact": true,
		"follow_cursor": false,
		"show_hints": false,
		"from_equipment": false,
	})

	if equipped != null:
		equipped_tooltip.show_for(equipped, {
			"compact": true,
			"follow_cursor": false,
			"show_hints": false,
			"from_equipment": true,
		})
		equipped_empty.hide()
	else:
		equipped_tooltip.hide()
		equipped_empty.text = "Empty %s slot" \
			% EquipmentSlot.SLOT_NAMES[int(target_slot)]
		equipped_empty.show()


func clear() -> void:
	if new_tooltip != null:
		new_tooltip.hide()
	if equipped_tooltip != null:
		equipped_tooltip.hide()
	if equipped_empty != null:
		equipped_empty.show()


func _ensure_refs() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player != null and inventory == null:
		inventory = player.inventory_manager
```

The view deliberately owns no acquisition logic. It asks the inventory manager
what would happen and renders the answer.

**Checkpoint:** open the scene in the editor. It should show `NEW` and
`EQUIPPED` headers, with the two tooltip panels. Do not wire it to the chest yet;
the next step does that.

### Step 1.7 — Build the chest selection panel

The current `Scenes/UI/chest_panel.tscn` is an empty 40×40 `Control`. Keep the
path and replace its contents with the panel below. Do not create a second chest
scene.

**File to edit:** `Scenes/UI/chest_panel.tscn`

Build this tree:

```text
ChestPanel (Control)                        ← full rect, visible = false
├── Dim (ColorRect)                         ← full rect, black, alpha ~0.6
└── CenterContainer (CenterContainer)       ← full rect
    └── Panel (PanelContainer)              ← custom_minimum_size 860×520
        └── Margin (MarginContainer)        ← 20 px margins
            └── VBox (VBoxContainer)
                ├── Header (HBoxContainer)
                │   ├── Title (Label)       “Choose one reward”, font 22
                │   ├── Spacer (Control)    size_flags_horizontal = EXPAND_FILL
                │   └── CloseButton (Button) “X”, 40 px wide
                ├── OfferRow (HBoxContainer) ← custom_minimum_size.y = 150
                ├── Comparison (instance: item_comparison_view.tscn)
                └── StatusLabel (Label)      empty, red text, font 16
```

Required unique names:

- `Title`
- `CloseButton`
- `OfferRow`
- `Comparison`
- `StatusLabel`

Set `ChestPanel.visible = false` and `ChestPanel.mouse_filter = STOP` in the
scene. The offer buttons are created in code; they are not hand-placed. This
keeps the scene small and guarantees that the number of offers is never hardcoded.

**New file:** `Scripts/UI/chest_panel.gd`

Attach it to the `ChestPanel` root.

```gdscript
class_name ChestPanel
extends Control

signal close_requested

@onready var offer_row: HBoxContainer = %OfferRow
@onready var comparison: ItemComparisonView = %Comparison
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var chest: LootChest
var _buttons: Array[Button] = []


func _ready() -> void:
	hide()
	close_button.pressed.connect(_on_close_pressed)


func open(source: LootChest) -> bool:
	chest = source
	_clear_offers()
	status_label.text = ""

	if chest == null or chest.offers.is_empty():
		status_label.text = "This chest is empty."
		return false

	show()
	for i in chest.offers.size():
		_add_offer_button(i, chest.offers[i])

	_on_offer_focused(0)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	return true


func _add_offer_button(index: int, item: InventoryItem) -> void:
	if item == null or item.data == null:
		return

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 130)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = "%d\n%s\n%s" % [
		index + 1,
		item.data.item_name,
		EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())],
	]
	button.icon = item.data.icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 48)
	button.pressed.connect(_on_offer_pressed.bind(index))
	button.mouse_entered.connect(_on_offer_focused.bind(index))
	button.focus_entered.connect(_on_offer_focused.bind(index))
	offer_row.add_child(button)
	_buttons.append(button)


func _on_offer_focused(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	comparison.show_preview(chest.offers[index])
	status_label.text = ""


func _on_offer_pressed(index: int) -> void:
	if chest == null:
		return
	if not chest.choose(index):
		status_label.text = "That item cannot be carried."
		return
	close_requested.emit()


func _on_close_pressed() -> void:
	close_requested.emit()


func _clear_offers() -> void:
	for button in _buttons:
		if is_instance_valid(button):
			offer_row.remove_child(button)
			button.queue_free()
	_buttons.clear()
	comparison.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("pause"):
		close_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var index := -1
		match event.keycode:
			KEY_1:
				index = 0
			KEY_2:
				index = 1
			KEY_3:
				index = 2
		if chest != null and index >= 0 and index < chest.offers.size():
			_on_offer_pressed(index)
			get_viewport().set_input_as_handled()
```

Check these behaviors after wiring:

- Hovering with the mouse or moving keyboard focus updates both tooltips.
- Clicking an offer with no old item equips it and closes.
- Clicking an offer with an occupied slot equips it, drops the old item, and
  closes.
- Pressing `X` or `Esc` closes without claiming. The chest must still be usable.
- Pressing `1`, `2`, or `3` selects the corresponding offer (optional, but useful).

Do not call `get_tree().paused = false` inside `ChestPanel`. The panel does not
own pause state; `GameUI` does.

### Step 1.8 — Wire the panel into `GameUI`

**File to edit:** `Scenes/UI/game_ui.tscn`

1. Open the scene.
2. Right-click the `GameUI` root and choose **Instantiate Child Scene**.
3. Choose `res://Scenes/UI/chest_panel.tscn`.
4. Rename the new child `ChestPanel`.
5. Set `visible = false` and anchors to full rect.
6. Keep it below `PauseMenu` or above the HUD; the dim layer must cover play UI.

**File to edit:** `Scripts/UI/game_ui.gd`

Add the node reference and modal state:

```gdscript
signal modal_closed

@onready var chest_panel: ChestPanel = $ChestPanel

var _active_modal: Control
```

Add these methods near the existing show/hide methods:

```gdscript
func is_modal_open() -> bool:
	return _active_modal != null


func open_modal(panel: Control) -> void:
	if panel == null or _active_modal == panel:
		return
	# The pause menu is a separate pause owner; never stack a modal on top of it.
	if pause_menu != null and pause_menu.visible:
		return
	if _active_modal != null:
		_active_modal.hide()
	_active_modal = panel
	panel.show()
	hide_interact_icon()
	get_tree().paused = true


func close_modal(panel: Control) -> void:
	if panel == null or _active_modal != panel:
		return
	panel.hide()
	_active_modal = null
	get_tree().paused = false
	modal_closed.emit()


func show_chest(chest: LootChest) -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if chest_panel.open(chest):
		open_modal(chest_panel)


func close_chest() -> void:
	close_modal(chest_panel)
```

Connect the panel signal in `_ready()`:

```gdscript
func _ready() -> void:
	hide_all()
	if not chest_panel.close_requested.is_connected(_on_chest_close_requested):
		chest_panel.close_requested.connect(_on_chest_close_requested)


func _on_chest_close_requested() -> void:
	close_chest()
```

Replace `_unhandled_input()` so `Esc` closes the chest instead of opening the
pause menu:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _active_modal == chest_panel:
			close_chest()
			accept_event()
			return
		if _active_modal == inventory_panel:
			hide_inventory_panel()
			accept_event()
			return
		if pause_menu != null:
			pause_menu.toggle_pause()
			hud.toggle_hud()
		return

	if event.is_action_pressed("toggle_inventory"):
		if _active_modal == inventory_panel:
			hide_inventory_panel()
			accept_event()
			return
		if is_modal_open():
			return
		show_inventory_panel()
```

Update the inventory methods to use the same modal state:

```gdscript
func show_inventory_panel() -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	open_modal(inventory_panel)


func hide_inventory_panel() -> void:
	if _active_modal == inventory_panel:
		close_modal(inventory_panel)
	else:
		inventory_panel.hide()
```

Update `hide_all()`:

```gdscript
func hide_all() -> void:
	hide_dialogue_box()
	hide_interact_icon()
	if _active_modal != null:
		close_modal(_active_modal)
	inventory_panel.hide()
	chest_panel.hide()
```

Do not use `get_tree().paused` inside `ChestPanel`, `InventoryPanel`, or
`ShopPanel`. `GameUI` owns modal pause; `PauseMenu` remains the separate
pause-menu owner, and the two must not be open at the same time. Phase 4 uses
the same modal API for the shop.

**Checkpoint:** pressing `I` should still open/close the inventory. If the
inventory is open, `Esc` closes it. If the chest is open, `Esc` closes the chest.
The pause menu should not open while either panel is open.

### Step 1.9 — Spawn a chest instead of direct pickups

**File to edit:** `Scripts/Utility/Generation/base_room.gd`

Add the chest scene beside the pickup scene:

```gdscript
var loot_chest_scene: PackedScene = preload("res://Scenes/Items/loot_chest.tscn")
```

Replace `_spawn_room_loot()` with:

```gdscript
func _spawn_room_loot() -> void:
	if room_data == null:
		DebugUI.print("RoomData is missing!")
		return
	if room_data.loot_table.is_empty():
		DebugUI.print("Loot table is empty!")
		return

	if room_data.loot_mode == RoomData.LootMode.CHEST:
		_spawn_loot_chest()
		return

	for i in mini(room_data.loot_count, item_spawners.size()):
		var item := room_data.loot_table.pick_random()
		var pickup := item_pickup.instantiate() as ItemPickup
		pickup.item_data = item
		item_spawners[i].add_child(pickup)


func _spawn_loot_chest() -> void:
	if item_spawners.is_empty():
		push_error("BaseRoom: loot mode is CHEST but no ItemSpawn marker exists.")
		return

	var chest := loot_chest_scene.instantiate() as LootChest
	if chest == null:
		push_error("BaseRoom: loot_chest.tscn does not instantiate as LootChest.")
		return

	# setup() is deliberately called before add_child(). LootChest._ready() can then
	# assume offers are already populated.
	chest.setup(room_data.loot_table, room_data.loot_choice_count)
	item_spawners[0].add_child(chest)
```

The branch order matters: chest mode must return before the direct-pickup loop.
Otherwise the room would spawn a chest **and** the old pickups.

The treasure room has exactly one `ItemSpawn` marker, so the chest appears at its
origin. Keep the marker empty; do not add a chest as a static child of the room
scene or you will get two chests.

### Step 1.10 — Turn the treasure resource into a chest room

**File to edit:** `Resources/Rooms/Treasure/01Treasure.tres`

Open it in the inspector and set:

| Property | Value |
|---|---|
| `Loot Mode` | `CHEST` |
| `Loot Choice Count` | `3` |
| `Loot Count` | leave as `1`; unused when chest mode is active |

The current table has weapons, armor, and held items. Add the three resources that
exercise the new slots:

- `res://Resources/Items/Armor/Head/item_hat.tres`
- `res://Resources/Items/Rings/01HealthRing.tres`
- `res://Resources/Items/Rings/02AttackRing.tres`

That gives the chest a pool that can produce a head item and both ring slots. The
chest deduplicates by `ItemData.id` and chooses three distinct entries.

If you prefer to edit the `.tres` text, the relevant lines are:

```text
loot_mode = 1
loot_choice_count = 3
```

`1` is `CHEST` from the enum. Add the new `[ext_resource]` entries through the
editor if possible; hand-writing resource IDs is error-prone.

**Checkpoint:** open the treasure resource. The inspector must show `Loot Mode:
CHEST` and `Loot Choice Count: 3`. The resource must still list at least three
items.

### Step 1.11 — Chest acceptance test

Use this test before moving to ground pickups.

#### Fast path: force a treasure room

1. Open `Resources/Run/run_generation_config.tres`.
2. Set `treasure_depths = [2]` temporarily.
3. Start a new run.
4. Clear the first combat room.
5. Choose a door leading to depth 2. It should be the treasure room.
6. Walk into the chest and press the interact key.
7. Verify the three offers, the two tooltips, and the claim behavior.

Revert `treasure_depths` to its original value when the test is finished.

#### What to check

- [ ] The room contains a chest, not a floating pickup.
- [ ] The chest prompt appears when the player enters its interaction area.
- [ ] The panel shows exactly three buttons with distinct items.
- [ ] The first offer is selected automatically and both tooltips are populated.
- [ ] Hovering another offer updates both tooltips.
- [ ] The `NEW` tooltip shows the candidate item and its stat deltas.
- [ ] The `EQUIPPED` tooltip shows the currently equipped item, or
  `Empty <slot> slot`.
- [ ] Choosing an item with an empty target slot equips it immediately.
- [ ] Choosing an item for an occupied slot spawns the old item on the ground.
- [ ] The chest plays the open animation and will not open again.
- [ ] Pressing `Esc` or `X` leaves the chest unclaimed.
- [ ] The player can reopen a cancelled chest.

#### Test the occupied-slot case deliberately

A random chest may offer only empty slots. To force the old-item path:

1. Open `Scenes/Levels/devroom.tscn` (the pickup test scene) and pick up/equip a
   known item, such as the sword.
2. Save or start a run with that equipment.
3. Make sure a chest offer for the same slot is available; temporarily put only
   one weapon and one other item in the treasure table if necessary.
4. Claim the weapon offer.
5. Confirm that the old weapon appears on the floor and the new weapon is worn.

If the old item does not appear, check these in order:

1. `Player.acquire_item()` returned `old_item`.
2. `Player.drop_item_instance()` was called.
3. `pickup_scene` is assigned on the Player.
4. `ItemPickup.setup_from_inventory_item()` preserved the item.
5. The dropped pickup is a child of the current 3D scene, not the UI.

#### Test the empty-slot case

1. Unequip the relevant slot (or use a fresh save).
2. Claim an offer for that slot.
3. Confirm the item equips and no old pickup is created.
4. Confirm the stat panel/tooltip updates immediately.

#### Test cancel/claim once

1. Open the chest.
2. Press `Esc`.
3. Confirm the chest remains in the world.
4. Walk away and come back; the prompt should return.
5. Open and claim an item.
6. Confirm the prompt does not return and the chest cannot be opened again.

**Phase 1 is complete when all of those checks pass.** Do not continue to Phase 2
with a chest that still double-spawns, leaves the old item equipped, or reopens
after claiming.

---

## Phase 2 — Ground pickup, prompt, and comparison

### Definition of done

- Walking near a ground item shows the item name and the `NEW`/`EQUIPPED`
  comparison.
- Pressing interact picks up the new item and drops the replaced item in one
  action.
- Walking out of range hides the prompt without hiding the HUD, dialogue, or
  inventory.
- If two interactables overlap, the nearest one with the highest priority wins.
- The chest and shop prompts still work through the same interaction system.

### Step 2.1 — Give `InteractComponent` a prompt contract

**File:** `Scripts/Components/interact_component.gd`

Replace the tiny script with:

```gdscript
class_name InteractComponent
extends Area3D

## Higher values win when two interactables overlap. Item pickups use 20,
## chests use 10, and NPCs use 0 by default.
@export var priority: int = 0

## Fallback prompt for objects that do not override get_interaction_prompt().
@export var prompt_text: String = "Interact"


func get_priority() -> int:
	return priority


func get_interaction_prompt() -> String:
	var parent := get_parent()
	if parent != null and parent.has_method("get_interaction_prompt"):
		return parent.get_interaction_prompt()
	return prompt_text


func get_interaction_data() -> Dictionary:
	var parent := get_parent()
	if parent != null and parent.has_method("get_interaction_data"):
		return parent.get_interaction_data()
	return {"kind": "generic"}


func interact() -> void:
	var parent := get_parent()
	if parent != null and parent.has_method("on_interact"):
		parent.on_interact()
```

Why a fallback prompt matters: the old system only showed a fixed hand icon.
The new HUD needs text and optional comparison data for every target. A chest,
shopkeeper, or future NPC can expose its own values; a simple prop can use
`prompt_text`.

### Step 2.2 — Replace the player interaction selector

**File:** `Scripts/Components/player_interact_component.gd`

Replace the current last-entered-area logic with this. The scene connections to
`area_entered` and `area_exited` stay valid.

```gdscript
class_name PlayerInteractComponent
extends Area3D

@onready var game_ui: GameUI = $"../GameUI"

var _targets: Array[InteractComponent] = []
var _current: InteractComponent


func _ready() -> void:
	if game_ui != null \
			and not game_ui.modal_closed.is_connected(_refresh_target):
		game_ui.modal_closed.connect(_refresh_target)
	_refresh_target()


func _process(_delta: float) -> void:
	_refresh_target()


func _on_area_entered(area: Area3D) -> void:
	var target := area as InteractComponent
	if target == null:
		return
	if not _targets.has(target):
		_targets.append(target)
	_refresh_target()


func _on_area_exited(area: Area3D) -> void:
	var target := area as InteractComponent
	if target == null:
		return
	_targets.erase(target)
	if target == _current:
		_set_current(null)
	_refresh_target()


func interact() -> void:
	if game_ui != null and game_ui.is_modal_open():
		return
	if _current == null:
		return

	var target := _current
	_set_current(null)
	target.interact()
	call_deferred("_refresh_target")


func _refresh_target() -> void:
	if game_ui == null:
		return

	if game_ui.is_modal_open():
		_set_current(null)
		return

	var best: InteractComponent
	var best_priority := -999999
	var best_distance := INF

	for target in _targets:
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			continue

		var prompt := target.get_interaction_prompt()
		if prompt.is_empty():
			continue

		var distance := global_position.distance_squared_to(target.global_position)
		var priority := target.get_priority()
		if priority > best_priority \
				or (priority == best_priority and distance < best_distance):
			best = target
			best_priority = priority
			best_distance = distance

	if best == _current:
		return
	_set_current(best)


func _set_current(target: InteractComponent) -> void:
	_current = target
	if target == null:
		game_ui.hide_interaction_prompt()
		return

	game_ui.show_interaction_prompt(
		target.get_interaction_prompt(),
		target.get_interaction_data()
	)
```

**Sequencing:** `show_interaction_prompt()` and `hide_interaction_prompt()` are
added to `GameUI` in Step 2.4. Until then these typed calls do not parse. Do
Steps 2.2 and 2.4 before running the project.

Important differences from the old code:

- `_on_area_exited()` no longer calls `GameUI.hide_all()`. Leaving a pickup must
  not close dialogue or the inventory.
- The selected target is recalculated from the whole array. The last area entered
  is no longer automatically the winner.
- Items, chests, and shops can advertise different priorities and prompt data.
- `_refresh_target()` runs only while the player is active. `GameUI` is in
  `PROCESS_MODE_ALWAYS`, so it can still close a modal while the world is paused.
- `modal_closed` is emitted by `GameUI`; after closing a chest or shop the player
  immediately re-resolves the prompt.

### Step 2.3 — Make `ItemPickup` use the shared pipeline

**File:** `Scripts/Items/item_pickup.gd`

Keep the setup and fallback changes from Phase 1. Replace the interaction
methods with:

```gdscript
func get_interaction_prompt() -> String:
	if is_taken or item_data == null:
		return ""
	return "Pick up %s" % item_data.item_name


func get_interaction_data() -> Dictionary:
	return {"kind": "item", "item": inventory_item}


func on_interact() -> void:
	if is_taken or inventory_item == null:
		return

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return

	var result := player.acquire_item(inventory_item)
	if not result.get("ok", false):
		DebugUI.print(result.get("reason", "Cannot pick up item."))
		return

	is_taken = true
	queue_free()
```

Set `priority = 20` on the `InteractComponent` in
`Scenes/Items/item_pickup.tscn`. This ensures a pickup wins over a chest or NPC
when they overlap.

The old `_player_inventory()` helper is no longer needed; remove it if nothing
else calls it.

Why use `player.acquire_item()` here instead of `inventory.add_item()`:

- It works in equipment-only mode without a bag.
- It equips immediately when possible.
- It returns the replaced item, which `Player` drops.
- It keeps the same behavior as the chest and shop.

**Checkpoint:** the pickup script compiles once Step 2.4 adds the HUD prompt
node and the `GameUI` forwarding methods. No prompt appears before that.

### Step 2.4 — Add the HUD interaction prompt

The prompt is a separate reusable scene because it owns both a text label and an
`ItemComparisonView`.

**New file:** `Scenes/UI/interaction_prompt.tscn`

```text
InteractionPrompt (PanelContainer)       ← script below
└── VBox (VBoxContainer)
    ├── PromptLabel (Label)
    └── Comparison (instance: item_comparison_view.tscn)
```

Properties:

- Root: `visible = false`, `mouse_filter = MOUSE_FILTER_IGNORE`. Do **not** give
  it a fixed minimum size. Set the panel style's content margins to about
  14 px left/right and 6 px top/bottom so a label-only prompt is compact.
- `PromptLabel`: centered, `unique_name_in_owner = true`, font size 18.
- `Comparison`: `unique_name_in_owner = true`, `visible = false`,
  `custom_minimum_size = Vector2(620, 190)`.
- `VBox`: separation 6.

The prompt is content-sized: when the interaction data has no `item`, the
comparison is hidden and the panel collapses to just the prompt label. It must
not reserve a comparison-sized box (the old 820×340 placeholder covered half the
screen even when there was nothing to compare).

**New file:** `Scripts/UI/interaction_prompt.gd`

```gdscript
class_name InteractionPrompt
extends PanelContainer

@onready var prompt_label: Label = %PromptLabel
@onready var comparison: ItemComparisonView = %Comparison


func _ready() -> void:
	hide()


func show_for(text: String, data: Dictionary = {}) -> void:
	prompt_label.text = text

	var item := data.get("item") as InventoryItem
	if item != null:
		comparison.show_preview(item)
		comparison.show()
	else:
		comparison.clear()
		comparison.hide()

	show()


func hide_prompt() -> void:
	comparison.clear()
	hide()
```

**File to edit:** `Scenes/UI/hud.tscn`

1. Instantiate `res://Scenes/UI/interaction_prompt.tscn` as a child of `HUD`.
2. Rename it `InteractionPrompt`.
3. Anchor it to the bottom center of the HUD.
4. Set offsets so it sits above the bottom edge and grows upward with its
   content:
   - `anchor_left = 0.5`
   - `anchor_right = 0.5`
   - `anchor_top = 1.0`
   - `anchor_bottom = 1.0`
   - `offset_left = 0`
   - `offset_right = 0`
   - `offset_top = -20`
   - `offset_bottom = -20`
   - `grow_horizontal = GROW_DIRECTION_BOTH`
   - `grow_vertical = GROW_DIRECTION_BEGIN`
5. Keep `mouse_filter = IGNORE`; the prompt must never block the game view.

**File to edit:** `Scripts/UI/hud.gd`

Add the node reference:

```gdscript
@onready var interaction_prompt: InteractionPrompt = $InteractionPrompt
```

Add these methods:

```gdscript
func show_interaction_prompt(text: String, data: Dictionary = {}) -> void:
	interaction_prompt.show_for(text, data)


func hide_interaction_prompt() -> void:
	interaction_prompt.hide_prompt()
```

Keep the existing `show_interact_icon()`/`hide_interact_icon()` for now. The new
prompt replaces their normal use, but the icon path remains harmless; `GameUI`
still calls it from `hide_all()` and `open_modal()`.

**File to edit:** `Scripts/UI/game_ui.gd`

Add the forwarding methods:

```gdscript
func show_interaction_prompt(text: String, data: Dictionary = {}) -> void:
	hud.show_interaction_prompt(text, data)


func hide_interaction_prompt() -> void:
	hud.hide_interaction_prompt()
```

Update `open_modal()` so opening a panel hides the prompt as well as the old icon:

```gdscript
func open_modal(panel: Control) -> void:
	if panel == null or _active_modal == panel:
		return
	# The pause menu is a separate pause owner; never stack a modal on top of it.
	if pause_menu != null and pause_menu.visible:
		return
	if _active_modal != null:
		_active_modal.hide()
	_active_modal = panel
	panel.show()
	hide_interact_icon()
	hide_interaction_prompt()
	get_tree().paused = true
```

Update `hide_all()` so the prompt is hidden on scene changes:

```gdscript
func hide_all() -> void:
	hide_dialogue_box()
	hide_interact_icon()
	hide_interaction_prompt()
	if _active_modal != null:
		close_modal(_active_modal)
	inventory_panel.hide()
	chest_panel.hide()
```

Do not call `GameUI.hide_all()` from `_on_area_exited()`. Area exit is a normal
navigation event, not a scene transition.

### Step 2.5 — Test ground pickup and comparison

Run `Scenes/Levels/devroom.tscn`; it is the scene with the twelve ground
pickups. The hub currently contains no `ItemPickup` instances.

#### Empty-slot pickup

1. Start with no head item equipped.
2. Walk near a head pickup.
3. Confirm the prompt says `Pick up <item name>`.
4. Confirm the prompt shows `NEW` and `EQUIPPED`; the right side says
   `Empty Head slot`.
5. Press interact.
6. Confirm the item is equipped and the pickup disappears.

#### Occupied-slot pickup

1. Equip a head item.
2. Walk near another head pickup.
3. Confirm the `EQUIPPED` tooltip shows the worn item and the `NEW` tooltip shows
   the delta.
4. Press interact.
5. Confirm the new item is worn and the old item is on the ground.
6. Walk to the dropped item and repeat; the old item should swap back.

#### Area-exit regression

Dialogue is the practical movement test because it does not pause the world:

1. Walk near an NPC and trigger dialogue.
2. Walk out of range while the dialogue is visible.
3. Confirm the dialogue stays open.

The target inventory modal pauses the tree, so the player cannot normally walk
out of range while it is open. To exercise the same `_on_area_exited()` path:

4. Stand near a pickup and open the inventory.
5. Temporarily set that pickup's `InteractComponent.monitorable = false`, or
   queue_free the pickup from a debug script.
6. Confirm the inventory stays open.
7. Close the inventory while still in range; the prompt should reappear
   immediately.

If you cannot despawn the pickup, verify by code review that `_on_area_exited()`
no longer calls `GameUI.hide_all()`.

#### Overlap regression

1. Place a pickup and a chest so their areas overlap, or temporarily add a chest
   near a devroom pickup.
2. The pickup should win because it has priority `20`.
3. After the pickup is taken, the chest prompt should appear without moving away.

#### Modal regression

1. Open a chest.
2. Confirm the ground prompt behind it is hidden.
3. Close the chest.
4. Confirm the prompt re-resolves for whatever area the player is standing in.

#### Prompt sizing

1. Walk near an NPC or chest with no item comparison data. Confirm the prompt is
   only as tall as its label; it must not reserve the comparison card's height.
2. Walk near an item pickup. Confirm the `NEW`/`EQUIPPED` card appears and the
   prompt grows upward from the bottom edge.
3. Confirm the prompt and both comparison cards stay inside the 1152×648 default
   viewport.

**Phase 2 is complete when all of those checks pass.** The old behavior of
closing the whole UI on area exit should be gone.

---

## Phase 3 — Equipment-only inventory with optional backpack

### Definition of done

- The inventory opens with the equipment slots and stat sheet visible.
- The bag column is hidden by default.
- `InventoryManager.backpack_enabled = true` restores the bag without changing
  any acquisition rules.
- Left-click on a worn item does nothing in equipment-only mode.
- Right-click on a worn item drops it.
- Tooltips explain the available action for the current mode.
- Ground pickups and chest claims never send gear to a hidden bag.

### Step 3.1 — Hide the bag column by default

`backpack_enabled` already exists on `InventoryManager` and defaults to
`false`; the player scene does not override it. The acquisition method uses it,
but the current inventory UI does not: `InventoryPanel` always shows
`CenterColumn`, always fills the bag slots, and always updates the capacity
label. The old `InventoryManager.equip_item()` also keeps using `storage` for
the replaced item even when the flag is false. This step makes the panel match
the flag; Step 1.2.3’s acquisition path is what keeps a hidden bag out of chest,
pickup, and shop swaps.

**File:** `Scripts/UI/inventory_panel.gd`

Add the center-column reference:

```gdscript
@onready var center_column: VBoxContainer = \
	$CenterContainer/Panel/Columns/CenterColumn
```

Add a mode method:

```gdscript
func _apply_backpack_visibility() -> void:
	var show_bag := inventory != null and inventory.backpack_enabled
	center_column.visible = show_bag
```

Call it at the end of `refresh()`:

```gdscript
func refresh() -> void:
	if inventory == null:
		return
	_apply_backpack_visibility()
	for widget in _bag_slots:
		widget.refresh(_at(widget.slot_index))
	for widget in _gear_slots:
		widget.refresh(inventory.equipment.get(widget.equip_slot))
	_refresh_capacity()
	_refresh_sheet()
	if _hovered != null and is_instance_valid(_hovered):
		_refresh_tooltip()
	else:
		_hovered = null
		item_tooltip.hide()
```

Update `_refresh_capacity()` so it does nothing in equipment-only mode:

```gdscript
func _refresh_capacity() -> void:
	if inventory == null or not inventory.backpack_enabled:
		return
	var used := 0
	for slot in inventory.storage:
		if slot != null:
			used += 1
	if capacity_label != null:
		capacity_label.text = "%d : %d" % [used, inventory.max_storage_slots]
```

Hiding the column is not enough by itself: the hidden grid still contains the
player’s bag items, and the existing right-click/drop code can still operate on
them. That is why the next steps also gate the actions.

### Step 3.2 — Gate equipment clicks and enable right-click drop

**File:** `Scripts/UI/inventory_panel.gd`

At this checkpoint `_on_slot_primary()` always calls `unequip_slot()` for a worn
item, and `_collect_slots()` connects `secondary_pressed` only for bag slots.
The result is that equipment-only mode can still move gear into hidden storage,
and right-click on a worn item does nothing. Replace `_on_slot_primary()` with:

```gdscript
func _on_slot_primary(widget: SlotWidget) -> void:
	if widget == null:
		return

	if widget.source == SlotWidget.Source.EQUIPMENT:
		if not inventory.backpack_enabled:
			return
		inventory.unequip_slot(widget.equip_slot)
		refresh()
		return

	var item := _at(widget.slot_index)
	if item == null or not item.is_equippable():
		return
	inventory.equip_item(item, inventory.resolve_target_slot(item))
	refresh()
```

Replace `_on_slot_secondary()` with:

```gdscript
func _on_slot_secondary(widget: SlotWidget) -> void:
	var item := _item_of(widget)
	if item == null:
		return
	if player.has_method("drop_item"):
		player.drop_item(item)
	refresh()
```

Connect the secondary action for equipment slots in `_collect_slots()`:

```gdscript
	for grid in [gear_grid_left, gear_grid_center, gear_grid_right]:
		for widget in _slots_in(grid):
			widget.container = inventory.equipment
			widget.primary_pressed.connect(_on_slot_primary)
			widget.secondary_pressed.connect(_on_slot_secondary)
			widget.hovered.connect(_on_slot_hovered)
			widget.unhovered.connect(_on_slot_unhovered)
			_gear_slots.append(widget)
```

If `SlotWidget` does not emit `secondary_pressed` for equipment because of a
configuration check, inspect `Scripts/UI/slot_widget.gd` and make sure right-click
is emitted for every source. Do not add a second drop path in the panel.

### Step 3.3 — Use the shared preview logic in the tooltip

The inventory panel currently has its own `preview_delta()`, its own
`_target_slot_for()`, and an unused `equipment_item()` helper. The first two
duplicate the manager versions; remove the copies so the chest, HUD, and
inventory cannot disagree. The panel’s local preview happens to use the
`StatsComponent` API correctly, but it still bypasses the shared manager
contract. Pass `player.stats` (the `StatsComponent`), not a `PlayerStats`
resource; Step 1.2.4 shows the manager implementation.

**File:** `Scripts/UI/inventory_panel.gd`

Delete these methods:

- `preview_delta()`
- `equipment_item()`
- `_target_slot_for()`

Replace `_context_for()` with:

```gdscript
func _context_for(widget: SlotWidget, item: InventoryItem) -> Dictionary:
	var context: Dictionary = {}
	var worn := widget.source == SlotWidget.Source.EQUIPMENT
	context["from_equipment"] = worn
	context["backpack_enabled"] = inventory.backpack_enabled

	if item.is_equippable() and not worn:
		var target := inventory.resolve_target_slot(item)
		context["target_slot"] = target
		context["delta"] = inventory.preview_delta(
			item,
			target,
			player.stats
		)
	return context
```

Any other call to `preview_delta()` or `_target_slot_for()` in this file must be
updated to the manager versions. There should be no local copy left.

### Step 3.4 — Make hints match the mode

The tooltip changes from Phase 1 already accept `backpack_enabled`. Verify the
inventory passes it through. In equipment-only mode:

- Worn item: `RMB Drop`
- Candidate item near/inside a source: `RMB Drop` when it is in an accessible
  slot; the bag is not accessible.
- The comparison widget used by chest and HUD uses `show_hints: false`, so it is
  unaffected.

The exact behavior of the bag-mode hints should remain:

- Worn item in backpack mode: `LMB Unequip`
- Bag item: `LMB Equip`, `Drag Move`, `RMB Drop`

### Step 3.5 — Optional backpack mode

The optional bag is not a separate inventory system. It is the same
`InventoryManager` with:

```gdscript
@export var backpack_enabled: bool = true
```

The property already exists and defaults to `false`. Set it on the
`InventoryManager` node in `skellington.tscn` to test. Remember that the flag
only gates the shared acquisition method and the UI you add in this phase; the
old `equip_item()` path still uses `storage` regardless, so equipment-only
pickup/chest/shop behavior must go through `Player.acquire_item()`. The
following must all work:

1. The center bag column becomes visible.
2. Capacity shows used/max.
3. Left-clicking a worn item unequips it into `storage`.
4. Left-clicking a bag item equips it into a free or valid slot.
5. Non-equippable items can be carried in `storage`.
6. Pickups with no free slot go to the bag instead of failing.
7. Chest claims use the same behavior.
8. Turning the flag back to `false` hides the bag again. Do not delete the
   storage array or rewrite items; hidden storage is retained for optional mode.

Leave the flag `false` in the committed scene. The default experience is
equipment-only.

### Step 3.6 — Test the equipment-only mode

With `backpack_enabled = false`:

- [ ] Open the inventory with `I`.
- [ ] The bag column is not visible.
- [ ] All equipment slots and the stat sheet are still visible.
- [ ] Left-clicking a worn item does nothing.
- [ ] Right-clicking a worn item drops it into the world.
- [ ] Its tooltip says `RMB Drop`.
- [ ] Picking up a new item for an occupied slot swaps and drops the old item.
- [ ] Picking up a non-equippable item reports a clear reason and does not put
      it in a hidden bag.
- [ ] Closing and reopening the inventory does not resurrect dropped items.

With `backpack_enabled = true`:

- [ ] The bag column appears.
- [ ] Left-click unequips into the bag.
- [ ] Left-clicking a bag item equips it.
- [ ] Capacity updates.
- [ ] Drag/drop still works.
- [ ] Pickup overflow goes into the bag.
- [ ] The default scene is restored to `false` after testing.

**Phase 3 is complete when the same acquisition code serves both modes.** If you
find a second `add_item()`-based pickup path or a second preview implementation,
delete it and route it through the shared pipeline.

---

## Phase 4 — Hub shop and cash

### Definition of done

- Killing enemies gives cash once, and the HUD total is correct.
- The hub shopkeeper opens a shop panel instead of only random dialogue.
- The player can buy an item with existing cash.
- A successful purchase goes through the same equip/swap/drop pipeline as the
  chest and ground pickup.
- A purchase cannot take cash unless the item was actually acquired.
- A successful purchase saves the game.
- The shop can be closed with `Esc`/`X`, and the player can resume play.

### Step 4.1 — Make cash single-source on the saved stats

**File:** `Scripts/Characters/Player/player_script.gd`

This is an integration repair, not a shop feature. At `HEAD 39dba28` the player
does **not** crash at startup, but cash is still broken:

- `Player` declares `var cash: int = 0`, a duplicate of `PlayerStats.cash`.
- `Player._ready()` emits `cash_changed.emit(cash)` from that local field.
- `Player.add_cash()` only emits the signal and never changes any value, so all
  enemy/prop cash rewards are no-ops.
- `Player.spend_cash()` checks the local field and then writes `stats.cash`.
  `stats` is a `StatsComponent`, which has no `cash` property, so spending
  raises an invalid-property error.
- `Player` has no `get_cash()` method; the HUD reads `player.cash` directly.
- `Player.populate_save_data()` copies the base stats and item IDs but never
  copies cash. The snapshot’s `PlayerStats.cash` therefore remains `0`.
- `Player.load_from_save_data()` emits the local `cash`, not the value on the
  duplicated saved `PlayerStats`.
- There is no code line `target.cash = stats.cash` in the current
  `populate_save_data()`; cash is simply omitted. Add the copy rather than
  replacing a line that is not there.

The ownership rule is:

- `Player.stats` is a `StatsComponent`, not a `PlayerStats` resource;
- `PlayerStats.cash` is the saved field, reached through
  `stats.base as PlayerStats`;
- a second `Player.cash` value can drift from the saved value and is the
  duplicate this guide removes.

Delete the `var cash: int = 0` declaration. Do not add a replacement field to
`HUD`, `ShopPanel`, `GameManager`, or `GameData`. Add one save-sheet helper and
one read-only cash getter instead:

```gdscript
func _save_stats() -> PlayerStats:
	return stats.base as PlayerStats


func get_cash() -> int:
	var save_stats := _save_stats()
	return maxi(0, save_stats.cash) if save_stats != null else 0
```

`_ready()` must not copy cash into a local field. Load the save, sync equipment,
and fill health:

```gdscript
SaveManager.load_game(1)
_on_inventory_changed()
health.fill()
```

`cash_changed` is only a notification. Its payload is a convenience for
listeners; `get_cash()` remains the source of truth. Change the two mutators so
they write only the saved sheet:

```gdscript
func add_cash(amount: int) -> void:
	var save_stats := _save_stats()
	if save_stats == null:
		return
	save_stats.cash = maxi(0, save_stats.cash + amount)
	cash_changed.emit(get_cash())


func spend_cash(amount: int) -> bool:
	if amount < 0 or get_cash() < amount:
		return false
	var save_stats := _save_stats()
	if save_stats == null:
		return false
	save_stats.cash -= amount
	cash_changed.emit(get_cash())
	return true
```

Update the save/load hooks so they copy cash directly from that same sheet. Do
not assign or read a `Player.cash` field:

```gdscript
# In populate_save_data(), after target.copy_from(stats.base):
target.cash = get_cash()


# In load_from_save_data(), after stats.base = source.duplicate():
cash_changed.emit(get_cash())
```

The current `populate_save_data()` never copies cash, so add
`target.cash = get_cash()` after `target.copy_from(stats.base)`. Do not add a
second payment field anywhere else. `load_from_save_data()` already replaces
`stats.base` with the saved `PlayerStats`, which contains the saved cash; change
its current `cash_changed.emit(cash)` to `cash_changed.emit(get_cash())`.

`_ready()` should not emit the duplicate field. With the load hook announcing
the saved value, the order is:

```gdscript
inventory_manager.stats_changed.connect(_on_inventory_changed)
SaveManager.load_game(1)
_on_inventory_changed()
health.fill()
```

If no save exists, `stats.base` remains the default `PlayerStats` sheet and
`get_cash()` returns its default `0`.

The HUD and shop must read the getter, not keep a value. For the existing
`cash_changed(amount: int)` signal, ignore the payload and refresh from the
player. In `Scripts/UI/hud.gd`, change the `_ready()` call
`update_cash(player.cash)` to `update_cash()` and use:

```gdscript
# HUD
func update_cash(_amount: int = 0) -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)


# ShopPanel
func _on_cash_changed(_amount: int) -> void:
	_update_cash()


func _update_cash() -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)
```

Do not move cash onto `CharacterStats` or `StatsComponent`, and do not add a
second cash field to another manager. `PlayerStats.cash` is the one owner.

**Checkpoint:** the current build already reaches `health.fill()`, so a launch
test does not prove the cash fix. Test the actual behavior:

1. Start with cash `0`.
2. Kill one enemy with cash reward `1`; the HUD must show `1`.
3. Kill another; the HUD must show `2`, not `3` and not `6`.
4. Call `player.spend_cash(1)` through a debug path or the shop once it exists;
   it must return `true`, the HUD must show `1`, and no invalid-property error
   may appear.
5. Save and reload. The HUD must still show `1`, and the saved `.tres` must
   contain `cash = 1`.
6. Search the project:

```text
rg "var cash|player\.cash|stats\.cash|get_cash" Scripts
```

Expected after the fix: the only `var cash` declaration is
`@export var cash: int = 0` in `player_stats.gd`; there is no `player.cash` or
`stats.cash`; `get_cash()` is defined once on `Player` and called by the HUD and
shop. Before the fix, the same search finds the duplicate on `Player`, the HUD
read, and the invalid `spend_cash()` write.

### Step 4.2 — Add shop stock resources

The shop needs data, not a hardcoded list in the panel.

**New file:** `Scripts/Resources/shop_stock_entry.gd`

```gdscript
class_name ShopStockEntry
extends Resource

@export var item: ItemData
@export_range(1, 999999, 1) var price: int = 1

## -1 means unlimited stock.
@export_range(-1, 999999, 1) var stock: int = -1
```

**New file:** `Scripts/Resources/shop_stock.gd`

```gdscript
class_name ShopStock
extends Resource

@export var entries: Array[ShopStockEntry] = []
```

Create the stock resource in the editor later, after the classes exist.

### Step 4.3 — Give the shopkeeper stock and prompt methods

**File:** `Scripts/Characters/NPC/shopkeeper.gd`

Keep the dialogue array and `on_interact()` animation. Add the stock export and
the interaction contract:

```gdscript
@export var stock: ShopStock
```

Add:

```gdscript
func get_interaction_prompt() -> String:
	if stock == null or stock.entries.is_empty():
		return "Talk to Mr. Bones"
	return "Browse wares"


func get_interaction_data() -> Dictionary:
	return {"kind": "shop"}
```

Replace `on_interact()` with:

```gdscript
func on_interact() -> void:
	game_ui = get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui == null:
		return

	animation_player.play("skeleton-skeleton|taunt")

	if stock != null and not stock.entries.is_empty():
		game_ui.show_shop(self)
		return

	game_ui.dialogue_label_text(dialogue_options.pick_random())
	game_ui.show_dialogue_box()
```

Set `priority = 0` (or leave the default) on the shopkeeper’s `InteractComponent`.
Items use `20`, so an item pickup wins when it overlaps the shopkeeper.

**File to edit:** `Scenes/Characters/NPC/Shopkeeper.tscn`

Select the `Shopkeeper` node. The new `Stock` property should be visible. Assign
the resource created in Step 4.6.

**Sequencing:** `on_interact()` calls `GameUI.show_shop()`, which is added in
Step 4.5. Until then the typed call does not parse. Do not run this checkpoint
until the `GameUI` shop wiring exists.

**Checkpoint:** the shopkeeper still plays the taunt and still opens dialogue when
`Stock` is empty. It must not crash when the player interacts.

### Step 4.4 — Build the shop panel

**New file:** `Scenes/UI/shop_panel.tscn`

Build this tree:

```text
ShopPanel (Control)                         ← full rect, visible = false
├── Dim (ColorRect)                         ← full rect, black, alpha ~0.6
└── CenterContainer (CenterContainer)       ← full rect
    └── Panel (PanelContainer)              ← custom_minimum_size 1040×560
        └── Margin (MarginContainer)        ← 20 px margins
            └── VBox (VBoxContainer)
                ├── Header (HBoxContainer)
                │   ├── Title (Label)       “Mr. Bones’ shop”, font 22
                │   ├── Spacer (Control)    size_flags_horizontal = EXPAND_FILL
                │   ├── CashLabel (Label)   unique name, font 20
                │   └── CloseButton (Button) “X”, 40 px wide
                ├── Body (HBoxContainer)
                │   ├── OfferScroll (ScrollContainer)
                │   │   └── OfferList (VBoxContainer)  unique name
                │   └── Comparison (instance: item_comparison_view.tscn)
                └── StatusLabel (Label)     font 16
```

Required unique names:

- `CashLabel`
- `CloseButton`
- `OfferList`
- `Comparison`
- `StatusLabel`
- `Title` (optional)

Set:

- `OfferScroll.custom_minimum_size = Vector2(300, 320)`
- `OfferScroll.size_flags_horizontal = SIZE_EXPAND_FILL`
- `OfferScroll.size_flags_vertical = SIZE_EXPAND_FILL`
- `OfferList`: `theme_override_constants/separation = 6`
- `Body`: `theme_override_constants/separation = 16`
- `Comparison.custom_minimum_size = Vector2(620, 190)`
- The 1040×560 panel leaves room for the 1152×648 default viewport. Keep the
  body minimums at or below 300 + 16 + 620 px so the shop never extends past the
  screen.
- `Panel` style can use the existing inventory theme or the default theme.

**New file:** `Scripts/UI/shop_panel.gd`

Attach it to the `ShopPanel` root.

```gdscript
class_name ShopPanel
extends Control

signal close_requested

@onready var offer_list: VBoxContainer = %OfferList
@onready var comparison: ItemComparisonView = %Comparison
@onready var cash_label: Label = %CashLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var player: Player
var inventory: InventoryManager
var stock: ShopStock
var shopkeeper: Shopkeeper


func _ready() -> void:
	hide()
	close_button.pressed.connect(_on_close_pressed)
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null:
		inventory = player.inventory_manager
		if not player.cash_changed.is_connected(_on_cash_changed):
			player.cash_changed.connect(_on_cash_changed)


func open(source: Shopkeeper) -> bool:
	if source == null or source.stock == null \
			or source.stock.entries.is_empty():
		return false

	shopkeeper = source
	stock = source.stock
	_refresh()
	show()
	return true


func _refresh() -> void:
	_clear_offers()
	if stock != null:
		for entry in stock.entries:
			if entry != null and entry.item != null:
				_add_entry_button(entry)

	_update_cash()
	status_label.text = ""
	comparison.clear()


func _add_entry_button(entry: ShopStockEntry) -> void:
	var candidate := InventoryItem.new(entry.item)
	var can_carry := candidate.is_equippable() \
		or (inventory != null and inventory.backpack_enabled)

	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = "%s\n%s   |   %s" % [
		entry.item.item_name,
		_price_text(entry.price),
		_stock_text(entry.stock),
	]
	button.icon = entry.item.icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 40)
	button.disabled = entry.stock == 0 or not can_carry
	button.pressed.connect(_on_buy_pressed.bind(entry))
	button.mouse_entered.connect(_on_entry_focused.bind(entry))
	button.focus_entered.connect(_on_entry_focused.bind(entry))
	offer_list.add_child(button)


func _on_entry_focused(entry: ShopStockEntry) -> void:
	if entry == null or entry.item == null:
		comparison.clear()
		return
	comparison.show_preview(InventoryItem.new(entry.item))


func _on_buy_pressed(entry: ShopStockEntry) -> void:
	if player == null or entry == null or entry.item == null:
		return
	if entry.stock == 0:
		status_label.text = "Sold out."
		return

	var cost := maxi(1, entry.price)
	if player.get_cash() < cost:
		status_label.text = "Not enough cash."
		return
	if not player.spend_cash(cost):
		status_label.text = "Purchase failed."
		return

	var result := player.acquire_item(InventoryItem.new(entry.item))
	if not result.get("ok", false):
		# Refund the player because the item was never acquired.
		player.add_cash(cost)
		status_label.text = str(result.get("reason", "Cannot carry that item."))
		return

	if entry.stock > 0:
		entry.stock -= 1

	SaveManager.save_game()
	_refresh()
	status_label.text = "Bought %s." % entry.item.item_name


func _on_close_pressed() -> void:
	close_requested.emit()


func _on_cash_changed(_amount: int) -> void:
	_update_cash()


func _update_cash() -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)


func _clear_offers() -> void:
	for child in offer_list.get_children():
		offer_list.remove_child(child)
		child.queue_free()


func _price_text(price: int) -> String:
	return "Price: %d" % maxi(1, price)


func _stock_text(count: int) -> String:
	if count < 0:
		return "Unlimited"
	if count == 0:
		return "Sold out"
	return "In stock: %d" % count
```

Purchase order is intentional:

1. Check stock and cash.
2. Spend cash.
3. Acquire the item.
4. Refund if acquisition fails.
5. Decrement limited stock.
6. Save.

Do not acquire the item before checking cash, and do not save after a failed
purchase. `player.acquire_item()` already drops the old item.

### Step 4.5 — Wire the shop into `GameUI`

**File to edit:** `Scenes/UI/game_ui.tscn`

1. Instantiate `res://Scenes/UI/shop_panel.tscn` as a child of `GameUI`.
2. Rename it `ShopPanel`.
3. Set `visible = false` and full-rect anchors.

**File to edit:** `Scripts/UI/game_ui.gd`

Add the node reference:

```gdscript
@onready var shop_panel: ShopPanel = $ShopPanel
```

Connect the signal in `_ready()`:

```gdscript
func _ready() -> void:
	hide_all()
	if not chest_panel.close_requested.is_connected(_on_chest_close_requested):
		chest_panel.close_requested.connect(_on_chest_close_requested)
	if not shop_panel.close_requested.is_connected(_on_shop_close_requested):
		shop_panel.close_requested.connect(_on_shop_close_requested)


func _on_shop_close_requested() -> void:
	close_shop()
```

Add the shop methods:

```gdscript
func show_shop(shopkeeper: Shopkeeper) -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if shop_panel.open(shopkeeper):
		open_modal(shop_panel)


func close_shop() -> void:
	close_modal(shop_panel)
```

Add the shop branch to `_unhandled_input()`:

```gdscript
	if event.is_action_pressed("pause"):
		if _active_modal == chest_panel:
			close_chest()
			accept_event()
			return
		if _active_modal == inventory_panel:
			hide_inventory_panel()
			accept_event()
			return
		if _active_modal == shop_panel:
			close_shop()
			accept_event()
			return
		if pause_menu != null:
			pause_menu.toggle_pause()
			hud.toggle_hud()
		return
```

Update `hide_all()`:

```gdscript
func hide_all() -> void:
	hide_dialogue_box()
	hide_interact_icon()
	hide_interaction_prompt()
	if _active_modal != null:
		close_modal(_active_modal)
	inventory_panel.hide()
	chest_panel.hide()
	shop_panel.hide()
```

**Checkpoint:** the shopkeeper still opens dialogue when stock is empty, and opens
the shop panel when stock is assigned. Pressing `Esc` closes the shop and resumes
the game.

### Step 4.6 — Create the hub stock and review the free pickups

1. Create the folder `Resources/Shop` if it does not exist.
2. Right-click in the FileSystem dock and create a new `ShopStock` resource.
3. Save it as `Resources/Shop/hub_stock.tres`.
4. Add a `ShopStockEntry` for each item you want to sell.
5. Set `Item`, `Price`, and `Stock` on every entry.
6. Open `Scenes/Characters/NPC/Shopkeeper.tscn`, select the `Shopkeeper`, and
   assign `Stock = Resources/Shop/hub_stock.tres`.
7. Open `Scenes/Levels/hub.tscn` and confirm it has no free item pickups. The
   twelve free pickups are in `Scenes/Levels/devroom.tscn`, a standalone test
   scene; they do not affect the hub shop.

A practical starting stock:

| Item | Price | Stock |
|---|---:|---:|
| `01Sword.tres` | 4 | unlimited |
| `01Axe.tres` | 4 | unlimited |
| `item_hat.tres` | 3 | unlimited |
| `02Helmet.tres` | 6 | unlimited |
| `item_chestplate.tres` | 7 | unlimited |
| `item_belt.tres` | 3 | unlimited |
| `item_skirt.tres` | 4 | unlimited |
| `item_shoes.tres` | 3 | unlimited |
| `item_boots.tres` | 4 | unlimited |
| `item_bottle.tres` | 2 | unlimited |
| `item_can.tres` | 2 | unlimited |
| `01HealthRing.tres` | 6 | unlimited |
| `02AttackRing.tres` | 7 | unlimited |

`Stock = -1` means unlimited. `Stock = 0` shows `Sold out`. A positive value is
consumed at runtime.

The free devroom pickups are useful as a pickup/prompt test fixture and are not
part of the hub economy. Leave them there unless you want the devroom to test the
shop too. Do not delete the pickup scene or the item resources.

The shop stock itself is runtime state. If limited stock must survive a save and
reload, it needs to be added to the save data. That is outside the required
shop/cash scope; unlimited stock is the simplest correct behavior.

### Step 4.7 — Shop and cash acceptance test

#### Cash

1. Start with cash `0`.
2. Kill one enemy with a cash reward of `1`.
3. HUD must show `Cash: 1`.
4. Kill another; HUD must show `2`. If it shows `3`, the `add_cash()` fix from
   Step 4.1 is missing.
5. Save/load or die. Cash must remain the same.
6. Check the saved `.tres` resource after a successful purchase.

#### Shop opens

1. Walk to the shopkeeper.
2. Confirm the prompt says `Browse wares`.
3. Press interact.
4. Confirm the panel shows cash, stock list, and the two comparison tooltips.
5. Confirm the 1040×560 shop panel and every row fit inside the 1152×648 default
   viewport; nothing is clipped off-screen.
6. Press `Esc`; the game resumes and the shop closes.

#### Buy with enough cash

1. Give the player enough cash for the cheapest item (kill enemies or use a debug
   save).
2. Hover an item; check the comparison.
3. Click it.
4. Confirm cash decreases by exactly the price.
5. Confirm the item is equipped.
6. Confirm any replaced item is on the ground.
7. Confirm the HUD, shop label, and item list agree.
8. Reopen the shop; the price/cash state is still correct.

#### Buy without enough cash

1. Spend down to less than an item’s price.
2. Click the item.
3. Confirm `Not enough cash.`
4. Confirm cash and equipment did not change.

#### Failed acquisition

1. Temporarily make the player unable to equip the purchased item, for example
   by testing a non-equippable item in equipment-only mode.
2. Buy it.
3. Confirm the purchase is rejected and the cash is refunded.
4. Confirm no item was added and no old item was dropped.

#### Save and death

1. Buy an item.
2. Save/load directly.
3. Confirm cash and the equipped item persist.
4. Die in a run.
5. Confirm `RunManager.end_run()` saves and the hub reload still has the purchase.
6. If cash or equipment resets, inspect `Player.populate_save_data()`,
   `SaveManager.save_game()`, and `RunManager.end_run()` in that order.

**Phase 4 is complete when the shop cannot create or delete cash on a failed
transaction, and a successful purchase is persisted.**

---

## Phase 5 — Cleanup and final acceptance

### Step 5.1 — Remove every temporary test change

Before calling the system finished, revert test-only work:

- `Resources/Run/run_generation_config.tres`: restore `treasure_depths` after the
  forced-chest test.
- Remove any temporary chest, test node, or debug script added to the hub.
- Remove any temporary “only weapons in the treasure table” edit.
- Remove temporary debug prints from `interact_component.gd`,
  `player_interact_component.gd`, `inventory_panel.gd`, and
  `loot_chest.gd`.
- Do not leave `backpack_enabled = true` in the committed player scene.
- Do not leave a second chest instance inside `01_treasure_room.tscn`.
- Remove any temporary debug prints added while testing; the current panel and
  tooltip prints are listed in Section 0.1.

### Step 5.2 — Verify pause ownership

`GameUI` and `PauseMenu` must both be `process_mode = 3`
(`PROCESS_MODE_ALWAYS`) so `Esc` and panel buttons still work while the tree is
paused.

The target has two pause owners, not one:

- **`PauseMenu` owns pause-menu pausing.** Its `toggle_pause()` is only reached
  when no modal is open.
- **`GameUI.open_modal()` / `GameUI.close_modal()` own modal pausing.** The chest,
  shop, and inventory panels never set `get_tree().paused` themselves.

The two must never be active together. `GameUI.open_modal()` should refuse to
open a panel while the pause menu is visible (the Step 1.8 code includes this
guard), and `GameUI._unhandled_input()` must close an open modal before it
considers toggling the pause menu.

The current source does not meet this yet: `GameUI.show_inventory_panel()` and
`hide_inventory_panel()` set `get_tree().paused` directly, and `PauseMenu` sets
it too. That is the existing desynchronization in
[NP-005](../known-problems.md#np-005-pause-and-inventory-overlays-can-desynchronise).
After Step 1.8, search for `get_tree().paused =` and confirm:

```text
GameUI.open_modal(), GameUI.close_modal(), and PauseMenu's pause methods.
```

No panel script should appear. `ChestPanel`, `ShopPanel`, and `InventoryPanel`
must only show/hide and emit close requests; `GameUI` decides when the tree
pauses.

Expected modal behavior:

- Chest: `Esc` closes, game resumes, chest remains claimable.
- Shop: `Esc` closes, game resumes, stock/cash remain unchanged.
- Inventory: `Esc` closes, game resumes.
- Pause menu: still works when no modal is open; opening it while a modal is
  open is impossible.
- Walking out of an interaction area never hides a modal or dialogue.

### Step 5.3 — Verify save ownership

There are two required save moments:

1. **After a successful shop purchase** — inside `ShopPanel._on_buy_pressed()`.
2. **At the end of a run** — inside `RunManager.end_run()`.

Verify the current `RunManager.end_run()` still calls `SaveManager.save_game()`
before reloading. Do not call save during a failed purchase. Do not write cash to
a separate file. `PlayerStats` is still the save record, and its `cash` field is
the only cash storage. At runtime it is reached through the player’s
`StatsComponent`. Use the player’s getter everywhere outside `Player`:

```gdscript
# Outside Player: read the canonical value, never cache it.
var available := player.get_cash()

# Inside Player only, when the save sheet itself is needed:
var save_stats := stats.base as PlayerStats
```

Inside `Player`, `get_cash()` is the only cash read and `add_cash()` /
`spend_cash()` are the only writes. `CharacterStats` and `StatsComponent` do
not have a `cash` property, and there is no `Player.cash` field. Within the same
save version, a missing `cash` property defaults to `0` because `PlayerStats`
declares it. Older save versions are rejected by `SaveGame.CURRENT_VERSION`, not
migrated; do not treat a version-5 file as a cash source.

### Step 5.4 — Final acceptance matrix

| ID | Scenario | Expected result |
|---|---|---|
| C1 | Clear a treasure room | One chest spawns at the item marker. |
| C2 | Open the chest | Three distinct offers; first comparison visible. |
| C3 | Hover each offer | `NEW` and `EQUIPPED` update; delta is correct. |
| C4 | Claim into an empty slot | Item equips; chest opens; panel closes. |
| C5 | Claim into an occupied slot | New item equips; old item appears on the ground. |
| C6 | Cancel the chest | Chest remains; prompt returns after leaving/re-entering. |
| C7 | Claim a chest twice | Second attempt is impossible. |
| P1 | Walk near a ground item | Prompt includes item name and two tooltips. |
| P2 | Pick up an empty-slot item | Item equips; pickup disappears. |
| P3 | Pick up an occupied-slot item | New item equips; old item drops; old pickup can be picked up. |
| P4 | Exit an interaction area | Dialogue/HUD stay open; area exit never calls `hide_all()`. |
| P5 | Overlap a pickup and chest | Pickup wins by priority, then chest prompt appears. |
| I1 | Open inventory with default flag | Equipment and stats visible; bag hidden. |
| I2 | Left-click worn item, default mode | No unequip into hidden bag. |
| I3 | Right-click worn item | Item drops into the world. |
| I4 | Enable backpack flag | Bag column, capacity, drag/drop, and unequip return. |
| S1 | Approach shopkeeper with stock | Prompt says `Browse wares`. |
| S2 | Buy with enough cash | Cash decreases once; item equips; save written. |
| S3 | Buy without enough cash | No cash change; no equipment change. |
| S4 | Fail to acquire after paying | Cash is refunded; no item is created. |
| S5 | Close/reopen shop | Cash and list are consistent. |
| E1 | Kill two cash enemies | HUD cash increments correctly. |
| E2 | Die after a purchase | Cash and equipment persist through run reload. |

### Step 5.5 — Troubleshooting

#### The chest never appears

- `BaseRoom.room_data` is null: the room was not given loot data.
- `loot_table` is empty.
- `loot_mode` is still `PICKUPS`.
- `BaseRoom.item_spawners` is empty because the treasure room lost its
  `ItemSpawn` marker.
- `_spawn_loot_chest()` is called but the scene path is wrong or does not cast to
  `LootChest`.

#### Both a chest and a pickup appear

`_spawn_room_loot()` is missing `return` after `_spawn_loot_chest()`, or the chest
was manually added to the room scene as well as spawned by `BaseRoom`.

#### The chest panel opens but is empty

- `LootChest.setup()` was never called.
- It was called after `add_child()` and something reset `offers`.
- The treasure table has fewer than one valid item.
- The item resources have duplicate/empty `ItemData.id` values.

#### The chest shows one offer instead of three

Check `room_data.loot_choice_count`. Check that the treasure table has at least
three distinct IDs. Check that `LootChest.setup()` is using
`mini(maxi(count, 1), pool.size())`.

#### The comparison shows no stat changes

- `ItemTooltip.show_for()` still calls `_build_stats(item)` without `context`.
  This is the current defect; the manager preview is already correct.
- The panel or comparison view is still calling its own preview instead of
  `InventoryManager.preview_delta()`, or is not passing `player.stats` (the
  `StatsComponent`).
- The candidate is not equippable, so `resolve_target_slot()` returns `NONE`.
- The item has no `StatBonusStrategy` entries; verify the `.tres` item data.
- The slot is already occupied by the same item object, so the preview
  deliberately returns `{}`.

#### The old item stays equipped

- The caller is using `inventory.add_item()` or `equip_item()` directly.
- The caller is not checking `result["old_item"]`.
- `Player.acquire_item()` is not calling `drop_item_instance()`.
- `Player.drop_item()` is called on the already-removed old item; it removes
  nothing and silently drops nothing. Use `drop_item_instance()` for returned old
  items.

#### The old item disappears instead of dropping

- `drop_item_instance()` has a null `pickup_scene`.
- The pickup is added to a non-3D scene or immediately freed.
- `ItemPickup._ready()` overwrote the supplied `inventory_item`.
- The pickup’s `queue_free()` was called by the caller after the drop.

#### The ground prompt shows only the icon

- `PlayerInteractComponent` is still the old last-entered version.
- `HUD` is missing `InteractionPrompt`.
- `GameUI.show_interaction_prompt()`/`hide_interaction_prompt()` are missing.
- `InteractionPrompt` root is hidden and never shown by `show_for()`.

#### The prompt closes the inventory or dialogue when walking away

The old `_on_area_exited()` still calls `GameUI.hide_all()`. Remove that call.
Area exit must only clear the current target and hide the prompt.

#### The wrong interactable wins

- `_refresh_target()` still assigns the last area entered instead of comparing
  priorities and distances.
- The pickup `InteractComponent.priority` is not `20`.
- Multiple areas are children of one chest/pickup but only the root should be the
  target.

#### The inventory bag still shows

At the current checkpoint this is expected: the panel never reads the flag. After
Step 3.1:

- `InventoryManager.backpack_enabled` is true, or was left true in the player
  scene.
- `center_column` path is wrong; verify
  `$CenterContainer/Panel/Columns/CenterColumn`.
- `_apply_backpack_visibility()` is not called from `refresh()`.
- The bag is hidden but `_on_slot_primary()` still moves a worn item into
  `storage`; that is the old `equip_item()`/`unequip_slot()` path, not the
  shared acquisition path.

#### Left-click unequips in equipment-only mode

`_on_slot_primary()` still calls `unequip_slot()` without checking
`inventory.backpack_enabled`.

#### Cash does not change, or crashes when spent

At `HEAD 39dba28`, startup succeeds, so “the game boots” is not evidence that
cash works. The current source has these exact failure modes:

- `Player.add_cash()` only emits `cash_changed`; enemy rewards never increase
  cash, and the HUD stays at `0`.
- `Player.spend_cash()` reads the duplicate `Player.cash`, then writes
  `stats.cash` on the `StatsComponent`; spending raises an invalid-property
  error.
- `Player.populate_save_data()` never copies cash, so the save writes `0`.
- `Player.load_from_save_data()` emits the duplicate local value instead of the
  loaded sheet value.
- The HUD reads `player.cash`, not a getter.

Make `PlayerStats.cash` the only stored value:

- delete `var cash` from `Player`;
- `_save_stats()` returns `stats.base as PlayerStats`;
- `get_cash()` reads that sheet with a null guard;
- `add_cash()` / `spend_cash()` write that sheet and emit
  `cash_changed(get_cash())`;
- `populate_save_data()` copies `get_cash()` into `target.cash`;
- `_ready()` loads the save and does not copy cash into a local field;
- HUD and shop call `player.get_cash()` and keep no cash value.

Do not put `cash` on `CharacterStats` or `StatsComponent`, and do not restore a
`Player.cash` field. If cash is wrong, check that every path reads and writes
the same base `PlayerStats` sheet at `stats.base`.

#### Shop purchase refunds every time

- Equipment-only mode rejects a non-equippable stock item.
- The item has no valid slot.
- `InventoryManager.acquire_item()` returns `ok = false`; read `reason`.
- In backpack mode, the bag is actually full.

#### Shop opens only dialogue

`Shopkeeper.stock` is null or `entries` is empty. Assign
`Resources/Shop/hub_stock.tres`.

#### Game stays paused after closing a panel

- Two scripts set `get_tree().paused`.
- `close_modal()` was not called; close the panel signal.
- A panel was hidden directly instead of through `GameUI.hide_*`.

#### A purchase does not survive death

- `RunManager.end_run()` no longer saves.
- `Player.populate_save_data()` does not copy cash from `get_cash()` or does not
  export equipment IDs.
- `SaveManager.save_game()` is using a different slot than `load_game()`.
- The purchase path never calls `SaveManager.save_game()`.

### Step 5.6 — Final handoff

When every row in the acceptance matrix passes:

1. Run `git diff --check`.
2. Review `git diff` for accidental debug changes.
3. Confirm only intended files changed:
   - chest scene/script
   - `GameUI`/HUD/chest/shop UI scenes and scripts
   - inventory/player/interaction scripts
   - room data/base room/treasure resource
   - shop stock resources
   - the item tooltip/comparison scripts
4. Commit the implementation separately from this guide.

If a test fails, fix the first failing layer in this order:

```text
data resource → InventoryManager → Player.acquire_item →
room spawn → interaction target → modal/UI → save
```

Do not add a second inventory path to work around a failure in that chain.
