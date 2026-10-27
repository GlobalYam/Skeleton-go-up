# Finishing the shop, equipment-only inventory, and chest loot

> **Status:** implementation guide. No `.gd`, `.tscn`, or `.tres` file was
> changed while writing this document.
>
> **Baseline:** this guide describes the current working tree, which already has
> local edits in `player_script.gd`, `interact_component.gd`,
> `player_interact_component.gd`, and `skellington.tscn`. Those edits are treated
> as the baseline and are not part of this guide. Review them before starting so
> they are not overwritten.
>
> **Scope:** the hub shopkeeper, the default equipment-only inventory mode, the
> optional backpack mode, the interaction prompt, and the treasure-room chest.
> Selling, item upgrades, item affixes, a run-save system, and a separate
> procedurally generated `SHOP` room are out of scope for the first pass.

---

## 1. What exists today

The shop and chest described in the request are not implemented. The pieces
below are the ones that matter.

### 1.1 Shop and economy

| System | Current behaviour |
| --- | --- |
| `Shopkeeper` | `Scripts/Characters/NPC/shopkeeper.gd` plays a taunt and shows a random dialogue line. It has no stock, prices, purchase flow, or shop UI. |
| Cash source | `EnemyDeath` calls `player.add_cash(enemy.cash_reward)`. The default reward is 1; the ghost scene overrides it to 2. |
| Cash storage | `Player.cash` is a normal `int`. `Player.add_cash()` increments it and emits `cash_changed`; `HUD` displays it. |
| Cash persistence | Cash is **not** in `PlayerStats`, `GameData`, or `SaveGame`. `RunManager.end_run()` reloads the current scene, and a new `Player` starts at 0. Cash is a per-session kill score. |
| Shop rooms | `RoomData.RoomType.SHOP` exists, but no shop room resource is selected by the run generator and the shopkeeper is only in the hub. |
| Free items | `Scenes/Levels/hub.tscn` contains 12 free `ItemPickup`s. They respawn with the hub. A shop cannot be meaningful while the same items are free and unlimited. |

### 1.2 Inventory

- `InventoryManager` has seven equipment slots (`HAND`, `HEAD`, `CHEST`,
  `LEGS`, `SHOES`, `RING_1`, `RING_2`) and a 16-slot `storage` array.
- `InventoryPanel` shows both equipment and the bag; the bag is the
  `CenterColumn`/`BagPanel` in `Scenes/UI/inventory_panel.tscn`.
- `add_item()` only adds to the bag (or merges a stack).
- `equip_item()` moves the previously equipped item into storage. If storage is
  full, the whole equip fails with `Backpack full!`.
- `unequip_slot()` moves the item to storage and fails when the bag is full.
- `ItemPickup.on_interact()` calls `add_item()` first, then calls
  `equip_to_free_slot()` if the item ended up in storage.
- There is no mode flag that makes the backpack optional, and no acquisition
  path that replaces an equipped item and returns the old one.
- All 14 current item resources are `EquipmentData`. There is no non-equippable
  item in the catalogue yet.

### 1.3 Pause, modals, and interaction

- `GameUI` owns the HUD, inventory panel, dialogue box, pause menu, and
  interaction icon.
- Opening the inventory sets `SceneTree.paused = true`; closing it sets
  `paused = false`. `PauseMenu.toggle_pause()` also sets pause independently, so
  the pause menu and inventory can desynchronise.
- `InteractComponent` is an `Area3D` on layer 16. `PlayerInteractComponent`
  masks layer 16 and stores the **last** entered interactable.
- The prompt is only a hand icon. There is no "Press E to pick up X" text and
  no item comparison while standing near a pickup.
- `_on_area_exited()` calls `GameUI.hide_all()`, which also hides the inventory
  and dialogue. Walking away from an NPC can therefore close a completely
  unrelated panel.
- When an interaction finishes, `current_interactable` is cleared. The icon
  stays hidden until the player exits and re-enters an area.
- The current local edit to `PlayerInteractComponent` adds
  `_reset_interaction(area)` and calls `_reset_interaction()` with no argument
  after an interaction. That call is a no-op, and `_interactable_in_range` is set
  for any entered area, not only for an `InteractComponent`.
- The target is not necessarily the nearest one; overlap resolution is
  "last area to enter wins".
- `E` is also used by the debug console when it is visible. New shop and chest
  modals must block world interaction while they are open.

### 1.4 Treasure room, chest, and loot

- `Assets/3D/asset_scenes/chest.tscn` is a visual-only chest: a glTF instance,
  `AnimationPlayer`, and an `AnimationTree` state machine with `closed`,
  `idle`, `open`, and `open_anim` states. It has no script, collision, or
  `InteractComponent`.
- The chest is not used by the treasure room. It appears only as a prop in
  `Scenes/Levels/hub_wip.tscn`.
- `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` has one
  `ItemSpawnMarkers/ItemSpawn` marker.
- `BaseRoom._spawn_room_loot()` instantiates `ItemPickup` directly. It loops
  `mini(room_data.loot_count, item_spawners.size())` and uses
  `loot_table.pick_random()`, so it can pick the same item more than once.
- `Resources/Rooms/Treasure/01Treasure.tres` has an 11-entry table. The Hat is
  absent, and both rings are absent.
- `RoomData` has only `loot_table` and `loot_count`; there is no loot mode, chest
  scene, or reward-choice count.
- There is no 3-choice reward UI, no chest-open panel, and no "pick one" flow.

### 1.5 Tooltips and comparison

- `ItemTooltip` is a cursor-following `PanelContainer` with title, icon,
  description, stats, and action hints.
- `InventoryPanel.preview_delta()` can calculate the stat difference for a
  candidate item, but `ItemTooltip.show_for()` calls
  `_build_stats(item)` without the supplied context, so the existing `if
  equipped:` block is **not actually rendered** today. The context is thrown
  away before the delta is built.
- The tooltip always follows the cursor. It has no compact/static mode and no
  side-by-side presentation.
- There is no comparison view that can be reused by the inventory, ground
  pickup prompt, chest panel, and shop panel.

### 1.6 Dropping items

- `Player.drop_item()` tries to unequip the item to storage first, then calls
  `remove_item()` (which only removes from storage), then creates a new
  `ItemPickup` from `ItemData`.
- Because of that order, dropping an equipped item in a no-backpack mode either
  fails or leaves the item behind. Even today, the old item is not removed
  correctly if `unequip_slot()` failed.
- The recreated pickup carries only `item_data`; quantity, affixes, and
  cooldowns are lost.
- The gear slots do not connect `secondary_pressed`, so right-clicking an
  equipped item does nothing.
- The Health Ring and Attack Ring have no pickup model. A dropped ring is an
  invisible interaction area unless a fallback visual is added.

### 1.7 The gap in one table

| Requirement | Current state | Required work |
| --- | --- | --- |
| Buy items from the shopkeeper | Dialogue only; cash has no sink | Shop stock data, shop UI, purchase transaction, cash spending |
| Cash is usable | Cash exists but is not saved | Persist cash and save before death/purchase |
| Equipment-only inventory | 7 slots + a mandatory 16-slot bag | Default mode flag, hide bag, equipment-first acquisition |
| Optional backpack | No mode switch | Keep storage code and gate it behind the flag |
| Pick up into an occupied slot | Item goes to bag or is rejected | Replace, remove old, drop old |
| Two comparison tooltips | One cursor tooltip; delta not rendered | Reusable static two-up comparison view and fixed delta rendering |
| Interaction label near a ground item | Hand icon only | Prompt text plus two-up comparison |
| Treasure chest with 3 choices | Visual asset only; room spawns one pickup | Chest scene/script, loot mode, 3-choice panel |
| Pick one chest reward | Not implemented | Chest reward selection and acquisition |
| Old item drops on replacement | Not implemented | Shared acquire/return-old/drop pipeline |

---

## 2. Target behaviour

### 2.1 Player-facing flows

#### Shop flow

1. The player walks to the hub shopkeeper and sees `E  Shop`.
2. Pressing `E` opens the shop panel and pauses the world.
3. The shop shows the player's cash, stock items, prices, and a comparison of
   the highlighted item with the item currently in the resolved slot.
4. Pressing **Buy**:
   - checks cash and stock;
   - deducts cash;
   - gives the item through the same acquisition pipeline used by pickups;
   - if the target equipment slot was occupied, drops the old item on the
     ground;
   - saves the transaction and refreshes the panel.
5. If the player cannot afford the item or the item cannot be carried, the
   purchase is rejected with visible text and no cash is lost.
6. Closing the panel resumes the world. The dropped old item is still there.

#### Ground pickup flow

1. The player enters the area of a dropped or placed `ItemPickup`.
2. The interaction label shows `E  Pick up <item>`.
3. Two comparison tooltips appear:
   - **NEW**: the ground item, including its `if equipped` stat delta;
   - **EQUIPPED**: the item currently in the slot that will be replaced, or an
     empty-slot placeholder.
4. Pressing `E` equips the new item. If the slot was occupied, the old item is
   removed from equipment and dropped on the ground. The new ground pickup is
   consumed.
5. Walking out of the area hides only the interaction prompt and comparison. It
   must not close the inventory, shop, chest, or dialogue.

#### Chest flow

1. A treasure room clears and spawns one chest instead of a direct pickup.
2. The player sees `E  Open treasure chest`.
3. Pressing `E` opens a 3-choice reward panel and pauses the world.
4. Hovering/focusing an option shows the same two-up comparison as a ground
   pickup.
5. Selecting one option:
   - gives that item through the acquisition pipeline;
   - drops the old item if the target slot was occupied;
   - plays the chest open animation;
   - consumes the chest and closes the panel.
6. Cancelling the panel leaves the chest available to open again. The chest
   cannot be claimed twice.

### 2.2 Mode matrix

`InventoryManager.backpack_enabled` is the single switch. Default it to
`false`; keep `true` as the optional mode.

| Situation | Equipment-only (`false`, default) | Backpack enabled (`true`, optional) |
| --- | --- | --- |
| Bag UI | Hidden | Visible |
| Empty matching slot | Equip directly | Equip directly, or bag if the equipment path rejects |
| Matching slot occupied | Replace; old item returned and dropped | Prefer a free equipment slot, otherwise put the item in the bag; old item stays equipped |
| Bag uses | None; `storage` is compatibility data only | Existing bag behaviour |
| Stackable ring | Merge into a compatible equipped stack when possible | Merge into an equipped stack or bag stack |
| Non-equippable item | Reject with a visible message | Add to bag |
| Manual drop | Right-click the equipped item | Right-click an equipped or bag item |
| Left-click equipped item | No unequip action (no bag) | Unequip to bag |
| Shop/chest reward | Equipment first, replacement possible | Free equipment slot, otherwise bag |
| Save data | Equipment IDs; `storage_ids` retained but expected empty | Equipment and storage IDs |

The optional backpack must remain functional, but it is no longer the default.
Do not delete `storage`, `add_item()`, `equip_item()`, drag-and-drop, or the bag
nodes. Gate their normal use behind the flag.

### 2.3 Acquisition rules in detail

1. **Only one acquisition path.** Ground pickups, chest choices, and shop
   purchases must all call `Player.acquire_item()`, which calls
   `InventoryManager.acquire_item()`.
2. **No direct `add_item()` from a pickup.** `add_item()` stays as the bag
   implementation for optional mode; it must not be the entry point for the new
   flows.
3. **Target slot resolution:**
   - a fixed-slot item goes to its own slot;
   - a ring goes to a compatible equipped ring stack first, then Ring 1 if
     empty, then Ring 2 if empty, then Ring 1;
   - an explicit preferred slot wins when it is valid.
4. **Stackable items merge when possible.** A ring with the same `ItemData`,
   no affixes, and enough stack capacity merges without dropping anything.
5. **Replacement returns the old item.** The manager removes it from the slot,
   assigns the new item, emits `stats_changed`, and returns the old
   `InventoryItem` in the result. The manager must not put the old item in
   storage in equipment-only mode.
6. **The player drops the returned item.** `Player.acquire_item()` immediately
   calls `drop_item_instance(old_item)` so the chest/shop/pickup code cannot
   forget it.
7. **Preserve the item instance.** A dropped old stack must retain quantity and
   affixes. Rebuilding the pickup from `ItemData` alone is not sufficient.
8. **Reject without side effects.** If the item cannot be carried, return
   `{ok = false, reason = "..."}` before changing equipment, cash, stock, or the
   source pickup.
9. **No bag requirement in equipment-only mode.** The new path must never call
   `_is_storage_full()`, `equip_item()`, or `unequip_slot()`.

---

## 3. Architecture and contracts

### 3.1 Ownership

```text
Player
├── InventoryManager          equipment, optional storage, acquisition, preview
├── PlayerInteractComponent   nearest target, prompt, modal guard
└── GameUI                    HUD, inventory, shop, chest, pause, dialogue
    ├── HUD                   cash, health, InteractionPrompt + comparison
    ├── InventoryPanel        equipment; optional bag
    ├── ShopPanel             stock, prices, buy
    ├── ChestPanel            3 offers, choose one
    ├── ItemComparisonView    two static ItemTooltip instances
    └── PauseMenu             pause/quit
```

The shop, chest, and inventory panels must share one modal/pause owner. Do not
let each panel call `get_tree().paused = true/false` independently.

### 3.2 Cash contract

Use `PlayerStats.cash` for this pass. `PlayerStats` is already the object saved
by `SaveManager`, and keeping cash there preserves the existing `Player.cash`
and `cash_changed` API.

Target additions:

```gdscript
# PlayerStats
@export var cash: int = 0

# Player
func add_cash(amount: int) -> void:
    stats.cash = maxi(0, stats.cash + amount)
    cash = stats.cash
    cash_changed.emit(cash)

func spend_cash(amount: int) -> bool:
    if amount < 0 or cash < amount:
        return false
    stats.cash -= amount
    cash = stats.cash
    cash_changed.emit(cash)
    return true
```

- After `SaveManager.load_game(1)` in `Player._ready()`, set
  `cash = maxi(0, stats.cash)` and emit `cash_changed`.
- In `Player.populate_save_data()`, add `target.cash = stats.cash`.
- In `Player.load_from_save_data()`, after duplicating the stats, refresh the
  local `cash` and emit the signal.
- Save at the points that matter:
  - **on death**, before `RunManager.end_run()` reloads the scene;
  - **after a successful shop purchase**;
  - the existing quit/save path.
- `SaveGame.CURRENT_VERSION` does not need to change for an additive
  `PlayerStats.cash` field; older saves load it as 0. Do not silently discard
  existing saves without a migration decision.
- If cash later becomes account-wide, move the storage to `GameData`/a `Wallet`
  service, but keep `Player.spend_cash()`/`add_cash()` as the call sites.

> **Important:** adding the field alone is not enough. If cash is not saved
> before `RunManager.end_run()`, dying still discards the cash the player earned
> in the run, and the shop is effectively unusable.

### 3.3 Acquisition result contract

Use a dictionary so this can be implemented without adding a new resource type:

```gdscript
# InventoryManager.acquire_item()
{
    "ok": bool,
    "reason": String,                 # visible rejection text when ok is false
    "target_slot": EquipmentSlot.Type,
    "old_item": InventoryItem,        # already removed from equipment, or null
    "merged": bool,
    "went_to_bag": bool,
}
```

`old_item` is never added to storage by the equipment-only path. The caller may
ignore it only if it also does not need to preserve the old item; the shared
`Player.acquire_item()` path always drops it.

### 3.4 Interaction contract

Extend `InteractComponent` with a small duck-typed prompt API:

```gdscript
# InteractComponent
@export var prompt_text: String = "Interact"
@export_range(0, 100) var priority: int = 0

func get_prompt_text() -> String:
    var parent := get_parent()
    if parent.has_method("get_interaction_prompt"):
        return parent.get_interaction_prompt()
    return prompt_text

func get_interaction_data() -> Dictionary:
    var parent := get_parent()
    if parent.has_method("get_interaction_data"):
        return parent.get_interaction_data()
    return {}

func get_priority() -> int:
    return priority
```

Parent implementations:

| Parent | Prompt | Data |
| --- | --- | --- |
| `ItemPickup` | `Pick up <name>` | `{"kind": "item", "item": inventory_item}` |
| `Shopkeeper` | `Shop` | `{"kind": "shop", "stock": stock}` |
| `LootChest` | `Open treasure chest` / empty after claim | `{"kind": "chest", "chest": self}` |

`PlayerInteractComponent` should select priority first, then distance:

- item pickup: priority 20;
- chest: priority 10;
- shopkeeper/NPC: priority 0.

This keeps a dropped item in front of the shopkeeper or chest reachable without
making the player walk away first.

### 3.5 Modal contract

Add a single modal owner to `GameUI`:

```gdscript
signal modal_changed(active: Control)

var _active_modal: Control = null

func open_modal(panel: Control) -> void:
    if _active_modal == panel:
        return
    if _active_modal != null:
        _active_modal.hide()
    _active_modal = panel
    panel.show()
    hud.hide_interaction_prompt()
    get_tree().paused = true
    modal_changed.emit(panel)

func close_modal(panel: Control) -> void:
    if _active_modal != panel:
        return
    panel.hide()
    _active_modal = null
    get_tree().paused = false
    modal_changed.emit(null)

func is_modal_open() -> bool:
    return _active_modal != null
```

This is the target shape, not code that exists. Inventory, shop, and chest
should use it. `PauseMenu` should either be integrated as a modal or be made to
ask `GameUI` to close the active panel before toggling pause. At minimum:

- `Esc` closes shop/chest/inventory first, otherwise pauses;
- `Tab`/`I` do nothing while shop/chest is open;
- `E` is ignored while any modal is open;
- `hide_all()` is not called on interaction-area exit;
- after a modal closes, the interaction target is re-resolved.

If full pause centralisation is deferred, write it down as a known limitation
rather than leaving the old double-pause behaviour hidden.

---

## 4. Implementation plan

Work in this order. The later systems depend on the earlier contracts.

### Phase 0 — Baseline and safety

Files reviewed:

- `Scripts/Managers/inventory_manager.gd`
- `Scripts/Characters/Player/player_script.gd`
- `Scripts/Components/interact_component.gd`
- `Scripts/Components/player_interact_component.gd`
- `Scripts/Items/item_pickup.gd`
- `Scripts/UI/inventory_panel.gd`
- `Scripts/UI/item_tooltip.gd`
- `Scripts/UI/game_ui.gd`
- `Scripts/UI/hud.gd`
- `Scripts/Utility/Generation/base_room.gd`
- `Scripts/Resources/room_data.gd`
- `Scripts/Characters/NPC/shopkeeper.gd`
- `Resources/Rooms/Treasure/01Treasure.tres`
- `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn`
- `Scenes/Levels/hub.tscn`

Steps:

1. Commit or stash the existing local interaction/player edits so the new work
   has a clean comparison point. Do not revert them blindly.
2. Add no behaviour yet. Write the target tests first if that fits the project.
3. Decide whether shop/chest/inventory will all use the new `GameUI` modal
   owner. If not, explicitly scope the pause fix out and do not add new
   independent pause toggles.

### Phase 1 — Cash persistence

Files:

- `Scripts/Resources/player_stats.gd`
- `Scripts/Characters/Player/player_script.gd`
- `Scripts/Characters/Player/player_death.gd`
- `Scripts/UI/hud.gd`
- optionally `Scripts/Managers/save_manager.gd`
- `Scripts/UI/pause_menu.gd` (only if the save point is centralised there)

Steps:

1. Add `@export var cash: int = 0` to `PlayerStats`.
2. Load cash after `SaveManager.load_game(1)` and before the HUD reads it.
3. Add `spend_cash()`; keep `add_cash()` and `cash_changed` as the public API.
4. Copy cash in `populate_save_data()`.
5. Save before the death reload. The simplest location is the branch in
   `PlayerDeath.physics_update()` immediately before `RunManager.end_run()`.
6. Save after a successful shop purchase.
7. Verify old saves still load with `cash = 0`.

Do not make the shop spend `Player.cash` directly from the UI. The panel should
call `Player.spend_cash()` so validation and the `cash_changed` signal stay in
one place.

### Phase 2 — Inventory modes and acquisition

Files:

- `Scripts/Managers/inventory_manager.gd`
- `Scripts/Characters/Player/player_script.gd`
- `Scripts/UI/inventory_panel.gd`
- `Scripts/UI/item_tooltip.gd` (hints only at this phase)
- `Scenes/UI/inventory_panel.tscn` (UI visibility only)

Steps:

1. Add `@export var backpack_enabled: bool = false` to `InventoryManager`.
2. Keep `max_storage_slots = 16`, `storage`, and all storage methods. Do not
   remove the optional mode.
3. Add `resolve_target_slot(item, preferred_slot = NONE)`.
4. Add `acquire_item(item, preferred_slot = NONE) -> Dictionary`.
5. Add `remove_equipped(slot) -> InventoryItem`, which clears the slot, emits
   `stats_changed`, and returns the removed item without changing storage.
6. Add `preview_delta(candidate, target_slot, stats) -> Dictionary` or another
   shared helper. Move the logic out of `InventoryPanel` so shop, chest, HUD,
   and inventory all use the same numbers. Include `candidate.quantity` in the
   totals; the current panel appends the candidate once, while
   `PlayerStats.update_equipment_bonuses()` multiplies bonuses by stack size.
7. Keep `add_item()`, `equip_item()`, and `unequip_slot()` for backpack mode.
   Add guards/messages so equipment-only calls do not enter the storage path.
8. Update `Player`:
   - add `acquire_item(item)` that calls the manager and drops `old_item`;
   - add `drop_item_instance(item)` that preserves the `InventoryItem`;
   - rewrite `drop_item(item)` to remove an equipped item directly or a bag
     item from storage, then call `drop_item_instance()`;
   - update `populate_save_data()`/`load_from_save_data()` only as required for
     cash; keep storage IDs.
9. Update `InventoryPanel`:
   - read `inventory.backpack_enabled`;
   - hide the `CenterColumn`/bag when false;
   - skip capacity UI when hidden;
   - connect gear-slot `secondary_pressed` to the drop path;
   - in equipment-only mode, make left-click on an equipped item a no-op and
     advertise right-click drop;
   - in backpack mode, keep left-click equip/unequip and bag drag/drop.
10. Make sure `stats_changed` fires exactly once per successful mutation so
    `Player._on_inventory_changed()` applies the new bonuses.

Target acquisition pseudocode:

```gdscript
func acquire_item(item: InventoryItem, preferred_slot = EquipmentSlot.Type.NONE) -> Dictionary:
    var result := {
        "ok": false, "reason": "", "target_slot": EquipmentSlot.Type.NONE,
        "old_item": null, "merged": false, "went_to_bag": false,
    }
    if item == null or not item.is_valid():
        result.reason = "Invalid item."
        return result

    if backpack_enabled:
        if _add_to_existing_stack(item):
            result.ok = true
            result.merged = true
            stats_changed.emit()
            return result
        # equip_to_free_slot() emits stats_changed through equip_item().
        if equip_to_free_slot(item):
            result.ok = true
            result.target_slot = item.get_slot_type()
            return result
        # add_item() emits stats_changed itself.
        if add_item(item):
            result.ok = true
            result.went_to_bag = true
            return result
        result.reason = "Backpack full."
        return result

    if not item.is_equippable():
        result.reason = "That item needs a backpack."
        return result

    var target := resolve_target_slot(item, preferred_slot)
    if target == EquipmentSlot.Type.NONE:
        result.reason = "There is no equipment slot for that item."
        return result

    var previous := equipment[target] as InventoryItem
    if previous != null and previous != item and previous.can_stack_with(item):
        var room := previous.data.max_stack_size - previous.quantity
        if room >= item.quantity:
            previous.quantity += item.quantity
            result.ok = true
            result.merged = true
            result.target_slot = target
            stats_changed.emit()
            return result

    # Remove the incoming item from any old owner before assigning it.
    # In normal pickup/shop/chest use it is new and not in storage.
    _detach_if_owned(item)

    if previous != null:
        equipment[target] = null
        result.old_item = previous

    equipment[target] = item
    result.ok = true
    result.target_slot = target
    stats_changed.emit()
    return result
```

Do not copy this blindly; the exact stack/room and ownership checks need to
match the existing `_add_to_existing_stack()` and `equip_item()` behaviour.

### Phase 3 — Tooltips, comparison, and the interaction prompt

Files:

- `Scripts/UI/item_tooltip.gd`
- `Scenes/UI/item_tooltip.tscn`
- new `Scripts/UI/item_comparison_view.gd`
- new `Scenes/UI/item_comparison_view.tscn`
- `Scripts/UI/hud.gd`
- `Scenes/UI/hud.tscn`
- `Scripts/UI/game_ui.gd`
- `Scripts/Components/interact_component.gd`
- `Scripts/Components/player_interact_component.gd`
- `Scripts/Items/item_pickup.gd`
- `Scripts/Characters/NPC/shopkeeper.gd` (prompt methods only at this phase)

Steps:

1. Fix `ItemTooltip.show_for()` so it calls `_build_stats(item, context)`.
   Without this, the existing delta context is unused.
2. Add a non-cursor/static display path and a compact mode:
   - `follow_cursor` or `show_static(item, context)`;
   - compact hides description/actions and uses a smaller icon;
   - full inventory tooltips keep the current cursor behaviour.
3. Build `ItemComparisonView` with two slots:
   - **NEW**: the candidate item and its delta;
   - **EQUIPPED**: the item currently in the resolved target slot;
   - if the target slot is empty, show an explicit "Empty <slot>" placeholder
     rather than silently showing only one panel;
   - if the candidate would merge, label it "MERGE" and show the existing stack.
4. Resolve the target and old item through the same
   `InventoryManager.resolve_target_slot()` used by acquisition. Do not let the
   UI and the acquisition path disagree about Ring 1/Ring 2.
5. Add `InteractionPrompt` to `HUD`:
   - prompt label;
   - `ItemComparisonView`;
   - hide the old hand icon while a comparison is shown, or show both with the
     prompt below;
   - position it so it does not cover the player or modal panels.
6. Add `GameUI` methods:
   - `show_interaction_prompt(prompt, data)`;
   - `hide_interaction_prompt()`;
   - a `hide_all()` startup path that does not get reused on area exit.
7. Update `ItemPickup` with `get_interaction_prompt()` and
   `get_interaction_data()`; its data is the current `inventory_item`, not a
   newly created one with quantity 1.
8. Update `PlayerInteractComponent`:
   - keep an `Array[InteractComponent]` of in-range targets;
   - remove on exit;
   - choose by priority then distance;
   - call `GameUI.show_interaction_prompt()` when the selected target changes;
   - call `hide_interaction_prompt()` only when there is no target;
   - never call `hide_all()` from `_on_area_exited()`;
   - after an interaction, re-resolve on the next frame, not with a no-op
     `_reset_interaction()` call;
   - ignore interaction while a modal is open.
9. Update `ItemPickup.on_interact()` to use `Player.acquire_item()` and to
   respect the returned `ok`/`reason`. On success, mark taken and free the
   pickup. Do not call `add_item()` or `equip_to_free_slot()` in equipment-only
   mode.
10. Fix the pickup payload so a dropped item keeps its quantity/affixes:
    - `ItemPickup.setup_from_inventory_item(item)`;
    - `_ready()` uses the supplied instance instead of always constructing a
      new one;
    - `Player.drop_item_instance()` calls this before adding the node.

Interaction shape:

```gdscript
func _refresh_target() -> void:
    var valid: Array[InteractComponent] = []
    for target in _targets:
        if is_instance_valid(target) and not target.is_queued_for_deletion():
            valid.append(target)
    _targets = valid

    if game_ui.is_modal_open() or _targets.is_empty():
        _current = null
        game_ui.hide_interaction_prompt()
        return

    _targets.sort_custom(func(a: InteractComponent, b: InteractComponent) -> bool:
        if a.get_priority() != b.get_priority():
            return a.get_priority() > b.get_priority()
        return global_position.distance_squared_to(a.global_position) \
            < global_position.distance_squared_to(b.global_position))

    var best: InteractComponent = _targets[0]
    if best != _current:
        _current = best
        game_ui.show_interaction_prompt(best.get_prompt_text(), best.get_interaction_data())
```

The shopkeeper and chest should get their prompt/data methods in this phase even
if their panels arrive later. That keeps the interaction system consistent.

### Phase 4 — Chest loot

Files:

- new `Scripts/Items/loot_chest.gd`
- new `Scenes/Items/loot_chest.tscn`
- new `Scripts/UI/chest_panel.gd`
- new `Scenes/UI/chest_panel.tscn`
- `Scripts/Resources/room_data.gd`
- `Scripts/Utility/Generation/base_room.gd`
- `Resources/Rooms/Treasure/01Treasure.tres`
- `Scripts/UI/game_ui.gd`
- `Scenes/UI/game_ui.tscn`

Steps:

1. Extend `RoomData`:

```gdscript
enum LootMode { PICKUPS, CHEST }
@export var loot_mode: LootMode = LootMode.PICKUPS
@export var loot_choice_count: int = 3
```

   Keep `loot_count` for the direct-pickup mode. Do not reuse it for the chest.
2. Add `loot_chest_scene` (export/preload) to `BaseRoom` and branch in
   `_spawn_room_loot()`:
   - `PICKUPS`: existing behaviour;
   - `CHEST`: instantiate one chest at the first item marker and call
     `setup(loot_table, loot_choice_count)`.
3. Spawn exactly one chest for the treasure room. If there is no marker or no
   eligible item, log a clear error and do not silently spawn a direct pickup
   unless that is an explicit fallback.
4. Roll 3 distinct offers:
   - deduplicate by item ID;
   - do not use `pick_random()` with replacement;
   - if the pool has fewer than 3 items, show what exists;
   - exclude non-equippable items in equipment-only mode, or show them disabled
     with a reason.
5. Create `LootChest.tscn`:
   - wrapper `Node3D` with `loot_chest.gd`;
   - `ChestVisual` instance of `Assets/3D/asset_scenes/chest.tscn`;
   - `InteractComponent` on layer 16 with a collision shape;
   - group `loot_chest` if other systems need to find it;
   - optional solid collision if the chest should block movement.
6. `LootChest` responsibilities:
   - `setup(pool, count)`;
   - `get_interaction_prompt()` / `get_interaction_data()`;
   - `choose(index)` which calls `Player.acquire_item()`, marks consumed, closes
     the panel, and plays the animation;
   - `cancel()` which leaves the chest available;
   - prevent a second claim.
7. Animate the chest through its existing `AnimationTree`. Test the actual
   transition names (`open_anim` then `open`, or the shortest path that looks
   right) in the asset scene; do not guess and ship an animation that never
   leaves `closed`.
8. `ChestPanel`:
   - three option cards with icon, name, slot, and stats;
   - the same `ItemComparisonView` used by the HUD;
   - click or 1/2/3 to choose; `Esc`/close to cancel;
   - visible error if acquisition fails;
   - no second choice after success.
9. Add `GameUI.show_chest(chest)`/`hide_chest()` and register the panel as a
   modal. The player must be paused while choosing.
10. Set the treasure resource:

```text
loot_mode = 1              # CHEST
loot_choice_count = 3
loot_table = ...           # include the Hat and both rings if desired
```

   The existing `ItemSpawn` marker can be reused as the chest spawn point. The
   `loot_count = 1` value remains harmless in `PICKUPS` mode.

11. Decide whether the chest blocks the doors until a choice is made. The
    request does not require this. The simplest first pass lets the player leave
    without looting; if the chest must be mandatory, lock the doors and unlock
    them after `choose()`.

### Phase 5 — Shop

Files:

- new `Scripts/Resources/shop_stock_entry.gd`
- new `Scripts/Resources/shop_stock.gd`
- new `Resources/Shops/MrBonesStock.tres`
- `Scripts/Characters/NPC/shopkeeper.gd`
- `Scenes/Characters/NPC/Shopkeeper.tscn`
- new `Scripts/UI/shop_panel.gd`
- new `Scenes/UI/shop_panel.tscn`
- `Scripts/UI/game_ui.gd`
- `Scenes/UI/game_ui.tscn`
- `Scenes/Levels/hub.tscn` (stock assignment and pickup cleanup)

Steps:

1. Add a shop stock resource:

```gdscript
# ShopStockEntry.gd (one class per file)
class_name ShopStockEntry
extends Resource

@export var item: ItemData
@export var price: int = 10
## -1 is unlimited for the first pass.
@export var stock: int = -1
```

```gdscript
# ShopStock.gd
class_name ShopStock
extends Resource

@export var entries: Array[ShopStockEntry] = []
```

   Keep item resources under `Resources/Items/` so `ItemRegistery` can still
   restore them by ID. The stock resource itself can live under
   `Resources/Shops/`.

2. Add `@export var stock: ShopStock` to `Shopkeeper`. Assign the stock resource
   in `Shopkeeper.tscn` so the hub instance works without an extra override.
3. Change `Shopkeeper.on_interact()`:
   - play the taunt;
   - if `stock` has entries, call `GameUI.show_shop(self)`;
   - otherwise keep the dialogue fallback.
4. Add `get_interaction_prompt()` returning `Shop` and
   `get_interaction_data()` returning the stock/chest-like data.
5. Build `ShopPanel`:
   - header with the shopkeeper name and a close button;
   - cash label bound to `Player.cash_changed`;
   - stock list/grid with icon, name, slot, price, stock, and a Buy button;
   - `ItemComparisonView` on hover/focus;
   - visible result text for success and rejection.
6. Purchase validation, in this order:
   - entry valid and not sold out;
   - item is acquirable in the current inventory mode;
   - `player.cash >= price`;
   - `player.spend_cash(price)`;
   - `player.acquire_item(InventoryItem.new(entry.item))`;
   - if acquisition unexpectedly fails, refund the cash and do not decrement
     stock;
   - decrement finite stock;
   - save the game;
   - refresh cash, stock, and comparison.
7. Disable repeat purchases of non-stackable items that are already equipped, or
   label them "Equipped". Buying the same non-stackable item would replace it
   with an identical copy and drop the old one for no benefit.
8. Keep the panel open after a purchase so the player can buy more. The old
   item drops at the player's feet while the world is paused; after closing, the
   interaction prompt can compare it.
9. Add shop stock and pickups content:
   - remove the 12 free hub pickups, or keep only a starter Sword (see Section
     5);
   - add both rings to the shop and/or chest table;
   - add Hat to the chest table if chest-only items should be complete;
   - tune prices against the actual cash earned per floor.
10. Do not enable `RoomType.SHOP` in the run generator for this pass. The hub
    shopkeeper is the finished flow; a separate shop room can reuse the same
    panel later.

### Phase 6 — Content and economy pass

1. Choose the starter state: either keep one free Sword in the hub or grant it
   through starting equipment/starting cash. A player with 0 cash and no weapon
   cannot use the shop.
2. Remove the free duplicate pickups from the hub after shop stock exists.
   Otherwise the 12 respawning pickups make the shop and chest economy
   meaningless (see NP-018 and NP-025).
3. Add the rings to a real source:
   - shop stock;
   - chest table; or both.
4. Add a fallback visual for items without a model, especially rings. A
   `Sprite3D` using the item icon is enough for the first pass. Otherwise a
   dropped ring is an invisible interaction area.
5. Decide whether the shop is infinite-stock or limited-stock. The first pass
   should use infinite stock (`-1`); limited stock requires a save record and is
   additional scope.
6. Run the economy check after the shop works: one normal floor should fund at
   least one useful item without making rings trivial.

Suggested starting prices (placeholders, tune in playtesting):

| Slot | Item | Price | Notes |
| --- | --- | ---: | --- |
| Hand | Sword | 5 | Starter sword may be free; then mark this as owned |
| Hand | Axe | 20 | Better attack |
| Hand | Bottle | 12 | Hand-slot alternative |
| Hand | Can | 12 | Hand-slot alternative |
| Head | Hat | 5 | Cheap first upgrade |
| Head | Helmet | 12 | |
| Head | Glasses | 12 | |
| Chest | Chestplate | 20 | |
| Legs | Belt | 8 | |
| Legs | Skirt | 8 | |
| Shoes | Shoes | 8 | |
| Shoes | Boots | 12 | |
| Ring | Health Ring | 25 | Stackable |
| Ring | Attack Ring | 25 | Stackable |

Cash is currently 1 per normal enemy and 2 for the ghost. If one floor yields
roughly 5–15 cash, the low tier is reachable in one run and the rings are a
multi-run goal. Adjust after testing; do not balance against a hypothetical
longer run.

---

## 5. UI layout notes

### 5.1 Inventory panel

- **Equipment-only:** hide the entire bag column, not just the grid. The
  inventory should read as equipment + stat sheet, with no empty bag frame.
- **Optional backpack:** restore the current three-column layout and all bag
  interactions.
- **Equipment-only actions:** right-click drops to the ground. Left-click does
  nothing on equipped items because there is nowhere to unequip to.
- **Backpack actions:** left-click equips/unequips; right-click drops; bag
  drag/drop remains as today (with its existing limitations).
- **Tooltip hints:** show `RMB  Drop` in equipment-only mode, and
  `LMB  Unequip` only when a backpack is enabled. Hide `Drag Move` when there is
  no bag.
- **Feedback:** do not use `DebugUI.print()` as the only failure signal for
  pickups/shop/chest. Add a visible label or toast for "Backpack full", "Cannot
  carry", "Not enough cash", and "Already equipped".

### 5.2 Interaction prompt and comparison

```text
┌──────────────────────────────────────────────────────────────┐
│  E  Pick up Helmet                                           │
│  ┌────────────────────┐   ┌────────────────────┐             │
│  │ NEW                │   │ EQUIPPED           │             │
│  │ Helmet             │   │ Hat                │             │
│  │ Head               │   │ Head               │             │
│  │ Defence +2         │   │ Defence +1         │             │
│  │ if equipped:       │   │                    │             │
│  │ Defence +2         │   │                    │             │
│  └────────────────────┘   └────────────────────┘             │
└──────────────────────────────────────────────────────────────┘
```

- The **NEW** tooltip may be a compact static tooltip; it must show the delta
  from `preview_delta()`.
- The **EQUIPPED** tooltip shows the current slot item's stats, not a duplicate
  of the new item.
- If the slot is empty, the right column is an empty-slot placeholder, so the
  player can see that nothing will drop.
- If the acquisition would merge a stack, label the action `MERGE` and show the
  existing stack in the right column.
- If the player has no backpack and the item is non-equippable, the prompt
  should say it cannot be carried rather than silently doing nothing.
- The prompt should hide when a modal opens and reappear after the modal closes
  if the player is still in range.

### 5.3 Chest panel

```text
┌──────────────────────────────────────────────────────────────┐
│  Choose one reward                                      [X]  │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐                   │
│  │ 1 Helmet │  │ 2 Axe    │  │ 3 Belt   │                   │
│  │  Head    │  │  Hand    │  │  Legs    │                   │
│  └──────────┘  └──────────┘  └──────────┘                   │
│  ┌────────────────────┐   ┌────────────────────┐             │
│  │ NEW                │   │ EQUIPPED           │             │
│  └────────────────────┘   └────────────────────┘             │
│  The replaced item drops to the ground.                      │
└──────────────────────────────────────────────────────────────┘
```

- Exactly one choice per chest.
- The panel must block movement and other interaction while open.
- The chest remains available if the panel is cancelled.
- The chest is consumed only after a successful acquisition.
- If one of three offers is a ring stack that would merge, the comparison should
  show the merge rather than a replacement.

### 5.4 Shop panel

- Show cash prominently; update it from `cash_changed`.
- Each card shows the current price and whether the item would replace an
  equipped item, fill an empty slot, merge a stack, or go to the bag.
- The Buy button is disabled with a visible reason when cash is insufficient,
  the item is already equipped, stock is 0, or the item cannot be carried.
- Buying does not close the panel; it refreshes stock and comparison.
- The old item's drop is visible after closing the shop; the player can pick it
  back up with the same comparison flow.

---

## 6. Test matrix

Run the project with Godot 4.7.2 and test in the full game, not only an isolated
scene, because `RoomData`, `RunManager`, `SaveManager`, and the `GameManager`
loot sweep all participate.

### 6.1 Cash and save

| Test | Expected |
| --- | --- |
| Kill an enemy, then die | Cash earned during the run is still present after the hub reload |
| Buy an item, quit to menu, reload | Cash and inventory match the purchase |
| Load an old version-5 save without cash | Loads with 0 cash; no crash |
| Spend more than the player has | `spend_cash()` returns false; cash unchanged |
| Spend exactly the remaining cash | Cash becomes 0; purchase succeeds |

### 6.2 Equipment-only mode

| Test | Expected |
| --- | --- |
| Empty slot + matching pickup | Item equips; stats update; no old drop |
| Occupied slot + matching pickup | New item equips; old item becomes a ground pickup |
| Old item pickup after a swap | Comparison shows the old item; picking it up swaps back |
| Ring, one slot empty | Ring goes to the empty ring slot |
| Ring, both slots occupied by different rings | Deterministic Ring 1 replacement; old ring drops |
| Ring, compatible stack | Quantity merges; no old drop |
| Ring stack replacement | Old stack keeps its quantity when dropped |
| Non-equippable item with no backpack | Rejected with a visible message |
| Right-click equipped item | Drops to ground; slot becomes empty |
| Left-click equipped item in equipment-only mode | No unequip-to-nowhere action; no item lost |
| Inventory panel | No bag column, no capacity label, stats visible |
| Enable backpack flag | Bag returns; old pickup/equip/unequip/drag behaviour still works |

### 6.3 Comparison and prompt

| Test | Expected |
| --- | --- |
| Stand near a ground item with an empty slot | Two columns: new item and empty `<slot>` |
| Stand near a ground item with an occupied slot | Two columns: new item with delta, current item without delta |
| Move out of range | Prompt and both tooltips hide; inventory/dialogue stays open |
| Two overlapping interactables | Higher priority wins; if tied, nearest wins |
| Interact, then remain in range | Prompt returns with the new ground item after a short lockout |
| Open inventory while near an item | Prompt hides; inventory remains usable |
| Close inventory while still near item | Prompt returns |
| Hover a candidate that would merge | `MERGE` and current stack are shown |
| `ItemTooltip` inventory hover | `if equipped` delta is actually rendered |

### 6.4 Chest

| Test | Expected |
| --- | --- |
| Clear a treasure room | Exactly one chest spawns at the marker |
| Before interaction | Prompt says `Open treasure chest` |
| Open chest | Three distinct offers; world paused |
| Hover each offer | Two-up comparison updates for that offer |
| Hover an occupied-slot offer | Equipped column shows the item that will drop |
| Choose an offer | Item acquired; old item drops; chest consumed; animation plays |
| Cancel | Chest remains available; no item granted |
| Re-open after cancel | Same or regenerated offers; no duplicate claim |
| Re-interact after claiming | No prompt or a clear empty state; no second reward |
| Leave room without opening | Chest disappears with the room; no reward |
| Loot table with fewer than 3 items | Panel shows the available count; no duplicate offers |
| Direct-pickup mode (`PICKUPS`) | Existing one-pickup treasure behaviour still works |
| Ring offer chosen with both ring slots full | Old ring drops and is visible/has fallback icon |

### 6.5 Shop

| Test | Expected |
| --- | --- |
| Press `E` at shopkeeper | Shop opens; dialogue does not also open |
| Insufficient cash | Buy disabled or rejects; cash unchanged |
| Buy with empty slot | Cash deducted; item equipped; stock refreshed |
| Buy with occupied slot | Cash deducted; new item equipped; old item on ground |
| Buy a ring with a compatible stack | Ring quantity increases; no old drop |
| Buy a ring with both slots occupied by other rings | Ring 1 replaced; old ring drops |
| Buy a non-stackable item already equipped | Buy disabled/labelled equipped |
| Sold-out finite stock | Cannot buy; no cash deducted |
| Close shop | World unpauses; interaction prompt can return |
| Press `Esc` in shop | Shop closes; pause menu does not also open |
| Press `Tab` in shop | Inventory does not open behind the shop |
| Buy and die | Purchase and cash persist after hub reload |

### 6.6 UI/pause

| Test | Expected |
| --- | --- |
| Inventory open, press `Esc` | Inventory closes; no pause menu/inventory overlap |
| Pause menu open, press `Tab` | Inventory is not opened behind it |
| Shop open, press `E` | No world interaction |
| Walk out of an interaction area | Only the prompt hides; no `hide_all()` side effect |
| Close any modal while still in range | Prompt re-resolves correctly |
| Drop item while shop is paused | Pickup is created; after close it is visible |
| Dialogue open, walk away | Dialogue is not closed by the interaction exit path |

### 6.7 Regression

- Existing backpack mode still restores storage items from a save.
- Existing treasure table/direct pickup mode still spawns loot.
- Existing stat bonuses still update after equip, unequip, replacement, merge,
  and drop.
- Save/load still restores equipment IDs and base stats.
- Room transitions still clear dropped pickups and do not leak old chest nodes.
- No new errors in the debug console on startup or room transition.

---

## 7. Edge cases and known limitations

These should be handled or explicitly documented during implementation.

1. **Cash is lost on a mid-run quit.** The current pause menu saves only when
   `RunManager.is_run_active` is false. That is existing behaviour. The shop
   flow only requires cash to survive death and purchases; changing the quit
   policy is separate scope.
2. **Ring ground models are missing.** A dropped ring is invisible unless a
   fallback `Sprite3D` icon or a model is assigned. Add the fallback before
   testing ring replacement in the field.
3. **`ItemPickup` currently rebuilds from `ItemData`.** If quantity/affixes are
   not passed through, an old ring stack shrinks to one. The new
   `setup_from_inventory_item()` path is required, not optional.
4. **Dropped items are cleared on room change.** `GameManager` queues all
   `item_pickup` nodes when loading the next room. A player who leaves the
   treasure room without picking up the dropped old item loses it. That is
   acceptable for this pass but should be stated in the UI/test notes.
5. **No non-equippable item exists yet.** All 14 current items are
   `EquipmentData`. The equipment-only mode can reject non-equippable items, but
   that path is not exercised until a consumable/quest item is added.
6. **`ItemTooltip` delta is currently broken.** `InventoryPanel` calculates the
   delta, but `show_for()` drops the context. Fix this before trusting any
   comparison screenshot or test.
7. **The current interaction edit is incomplete.** The no-argument
   `_reset_interaction()` after `interact()` does nothing, and
   `_interactable_in_range` is true for arbitrary areas. Replace the boolean
   with the target array.
8. **`GameUI.hide_all()` is too broad for area exits.** It hides inventory and
   dialogue. Use `hide_interaction_prompt()` from `PlayerInteractComponent`.
9. **Pause is not centralized.** The new shop/chest panels must not add another
   independent `paused = true/false` toggle. If centralisation is too large,
   write down the known conflict and guard the new modals.
10. **The shop stock remains unsaved if finite.** Use unlimited stock for the
    first pass. If limited stock is required, persist counts in `GameData` or a
    shop-state resource and decide when it resets.
11. **Hub pickups respawn.** If they remain, the shop is optional rather than
    meaningful. Remove them or keep only a starter item.
12. **The `SHOP` room type is unused.** The hub shopkeeper is the first
    complete shop. Reusing the same `ShopPanel` in a future shop room is fine,
    but do not enable `SHOP` in the weighted roll without a room, stock, and
    exit flow.
13. **Prices are placeholders.** Cash rewards are 1–2 per enemy, and only a few
    rooms contain enemies. Playtest the first floor before treating the table in
    Section 4 as final.
14. **No selling/upgrades.** The shop buys only. A sell price and an upgrade
    path are separate features; do not sneak them into the purchase button.
15. **`ItemData.effects` still do nothing.** Shop and chest items change the
    stat bonuses that already work; do not imply consumable effects in the UI.
16. **`ItemTooltip` currently formats move speed as a percentage** (NP-034).
    The comparison view inherits this. Fix the formatter separately or state the
    limitation in the panel.
17. **All item stock references must remain valid resources under
    `Resources/Items/`.** The registry only scans `.tres` files there; a moved
    item will not restore from a save by ID.
18. **The shop panel must not let a purchase fall through after a modal close.**
    Validate cash, acquirability, and stock before mutating anything; refund only
    for truly unexpected failures.
19. **Chest animation state names must be tested.** The asset has `closed`,
    `idle`, `open`, and `open_anim`; the state machine does not expose a simple
    public `open()` method. Verify the `AnimationTree` travel path in the actual
    scene.
20. **Old item drop location.** Dropping at the player's feet is convenient but
    can immediately re-trigger the pickup prompt. Add a short interaction
    lockout on the new pickup, or drop it slightly farther in front.

---

## 8. Acceptance checklist

The feature is finished when all of these are true:

- [ ] The player can earn cash, die, reload the hub, and still have the cash.
- [ ] The shopkeeper opens a shop with at least one buyable item.
- [ ] A purchase deducts the exact price and updates the HUD.
- [ ] A failed purchase never deducts cash.
- [ ] The default inventory shows equipment only and no bag.
- [ ] `backpack_enabled = true` restores the bag and its existing operations.
- [ ] Picking up into an empty slot equips the item.
- [ ] Picking up into an occupied slot replaces it and drops the old item.
- [ ] The dropped old item retains its quantity/affixes and can be picked up.
- [ ] Standing near a ground item shows two comparison columns and the prompt.
- [ ] The comparison shows the correct old item for Ring 1/Ring 2.
- [ ] Walking away hides only the prompt/comparison.
- [ ] A treasure room spawns one chest, not a direct pickup.
- [ ] The chest offers three distinct items and only one can be claimed.
- [ ] Selecting a chest reward uses the same acquisition/drop path as the shop.
- [ ] Cancelling a chest leaves it available; claiming consumes it.
- [ ] The shop/chest/inventory modals pause and resume cleanly.
- [ ] No interaction-area exit closes an unrelated panel.
- [ ] Old-version saves still load; cash defaults to 0.
- [ ] Backpack mode and direct-pickup treasure mode still work.
- [ ] No new console errors on startup, shop open/close, chest open/close, or
      room transition.

---

## 9. File-by-file change map

### Existing files likely to change

| File | Reason |
| --- | --- |
| `Scripts/Resources/player_stats.gd` | Add `cash` |
| `Scripts/Characters/Player/player_script.gd` | Cash sync/spend, acquire, drop-instance, save fields |
| `Scripts/Characters/Player/player_death.gd` | Save cash/inventory before the hub reload |
| `Scripts/Managers/inventory_manager.gd` | Mode flag, target resolution, acquisition, equipment removal, shared preview |
| `Scripts/UI/inventory_panel.gd` | Hide bag, gear drop, equipment-only actions, shared preview |
| `Scripts/UI/item_tooltip.gd` | Static/compact mode, pass context to delta, hints |
| `Scripts/UI/hud.gd` | Interaction prompt and comparison |
| `Scripts/UI/game_ui.gd` | Modal owner, shop/chest, input routing |
| `Scripts/Items/item_pickup.gd` | Prompt/data, acquire pipeline, preserve item payload |
| `Scripts/Components/interact_component.gd` | Prompt/priority/data API |
| `Scripts/Components/player_interact_component.gd` | Target array, nearest/priority, no `hide_all()` on exit, modal guard |
| `Scripts/Utility/Generation/base_room.gd` | Chest loot mode/spawn |
| `Scripts/Resources/room_data.gd` | Loot mode and choice count |
| `Scripts/Characters/NPC/shopkeeper.gd` | Stock and shop entry |
| `Resources/Rooms/Treasure/01Treasure.tres` | Chest mode, 3 choices, rings/Hat |
| `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` | Possibly reuse marker; no new node needed if chest is spawned |
| `Scenes/UI/game_ui.tscn` | Add shop/chest panels and comparison view instances |
| `Scenes/UI/inventory_panel.tscn` | Mode-specific layout/visibility hooks |
| `Scenes/UI/item_tooltip.tscn` | Caption/compact hooks if the tooltip itself carries the caption |
| `Scenes/Levels/hub.tscn` | Remove free pickups or keep a starter; assign shop stock |
| `Scenes/Characters/NPC/Shopkeeper.tscn` | Stock resource |

### New files

| File | Purpose |
| --- | --- |
| `Scripts/UI/item_comparison_view.gd` | Two-up candidate/equipped comparison |
| `Scenes/UI/item_comparison_view.tscn` | Reusable comparison widget |
| `Scripts/Items/loot_chest.gd` | Chest interaction, offers, claim/cancel |
| `Scenes/Items/loot_chest.tscn` | Chest visual + interaction area |
| `Scripts/UI/chest_panel.gd` | 3-choice reward UI |
| `Scenes/UI/chest_panel.tscn` | Chest panel layout |
| `Scripts/UI/shop_panel.gd` | Stock, prices, purchase transaction |
| `Scenes/UI/shop_panel.tscn` | Shop panel layout |
| `Scripts/Resources/shop_stock_entry.gd` | Item/price/stock entry |
| `Scripts/Resources/shop_stock.gd` | Shop stock collection |
| `Resources/Shops/MrBonesStock.tres` | Hub shop stock and prices |
| optional: `Scenes/UI/shop_item_card.tscn` / `.gd` | Reusable buy row/card |

### Explicitly not deleted

- `InventoryManager.storage`, `add_item()`, `equip_item()`, `unequip_slot()`,
  `exchange()`, and the storage save fields.
- `InventoryPanel` bag nodes and drag/drop handlers.
- The existing `ItemPickup` scene and backpack pickup path.
- The existing direct-pickup treasure mode; it remains the `PICKUPS` branch.
- The `RoomType.SHOP` enum; it is simply not enabled in the run generator yet.

---

## 10. Implementation order summary

If the work is split across sessions, use this order:

1. **Cash persistence** — otherwise the shop cannot be used after death.
2. **Inventory mode + acquisition + drop payload** — otherwise every UI has to
   duplicate replacement logic.
3. **Shared comparison view + interaction prompt + target selection** — this
   makes ground pickups and chest/shop comparisons use one implementation.
4. **Chest mode and 3-choice panel** — reuses the comparison and acquisition
   paths.
5. **Shop stock/panel/keeper** — reuses the same acquisition and comparison.
6. **Content cleanup and economy** — remove free pickups, add rings, tune prices,
   add ring fallback visuals.
7. **Pause/modal cleanup** — do this before shipping, not after the panels are
   already fighting over `SceneTree.paused`.

The first three phases are the critical path. The shop and chest should not be
built before the acquisition pipeline exists, because both would otherwise
reimplement the replacement/drop rules and drift.

---

## 11. Related documentation

- [Inventory](../inventory.md) — current item model, equipment slots, storage,
  pickup, and known inventory limitations.
- [UI and interaction](../ui.md) — current HUD, inventory, pause, dialogue,
  interaction, and shopkeeper.
- [Save and stats](../save-and-stats.md) — what `SaveGame` currently stores and
  what is omitted.
- [Known problems](../known-problems.md) — NP-005, NP-009, NP-017, NP-018,
  NP-019, NP-021, NP-025, NP-029, NP-032, NP-034, NP-035, NP-051.
- [Adding an item](adding-items.md) — item/equipment resource workflow.
- [Adding a room](adding-rooms.md) — `RoomData`, loot tables, and markers.
