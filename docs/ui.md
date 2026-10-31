# UI and interaction

The UI is a single always-processing `GameUI` overlay owned by the player
scene. It contains the HUD, inventory, pause menu, dialogue box, and tooltips.
The main menu is a separate scene. Interaction is a small `Area3D` pair that
lets the player press `E` on pickups and the shopkeeper.

This page describes the current UI, including the parts that are placeholders or
unreachable. The inventory data model is in [Inventory](inventory.md); pausing
and save behaviour are in [Save and stats](save-and-stats.md).

---

## Scene map

| Scene | Script | Process mode | Role |
| --- | --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `main_menu.gd` | default | Main scene |
| `Scenes/UI/game_ui.tscn` | `game_ui.gd` | **Always** (`process_mode = 3`) | Overlay root |
| `Scenes/UI/hud.tscn` | `hud.gd` | inherits Always | Health, cash, interact icon |
| `Scenes/UI/inventory_panel.tscn` | `inventory_panel.gd` | inherits Always | Equipment, bag, stat sheet |
| `Scenes/UI/pause_menu.tscn` | `pause_menu.gd` | **Always** (`process_mode = 3`) | Pause, settings stub, quit |
| `Scenes/UI/item_tooltip.tscn` | `item_tooltip.gd` | inherits Always | Item details |
| `Scenes/UI/slot_widget.tscn` | `slot_widget.gd` | inherits Always | One inventory slot |
| `Scenes/Utility/debug_ui.tscn` | `debug_ui.gd` | autoload | Hidden log overlay |
| `Scenes/Components/interact_component.tscn` | `interact_component.gd` | default | Interactable area |
| `Scenes/Components/player_interact_component.tscn` | `player_interact_component.gd` | default | Player detector |

`GameUI` is a full-rect `Control` and is part of `skellington.tscn`. The pause
menu and inventory remain responsive while the tree is paused because their
process mode is `Always`.

---

## Main menu

`Scenes/UI/main_menu.tscn` is the project's main scene. It is both a menu and a
small 3D showcase:

- `Background` holds a `SubViewportContainer` → `SubViewport` (1152×648,
  update mode `Always`) with a `Camera3D` at `z ≈ 7.38`.
- `WorldEnvironment` and the rotating `skeleton` instance are siblings of the
  `SubViewport`, not children of it. The camera is scoped to the viewport, so
  the effect works because the menu contains no other camera. Adding another
  camera to this scene will change what is shown.
- `_ready()` creates an infinite tween that rotates the skeleton a full turn
  every 4 seconds.
- `_ready()` also prints a hardcoded developer save path:
  `Save file location for kasper: /home/kasper/.local/share/godot/...`. See
  [NP-046](known-problems.md#np-046-main-menu-prints-a-hardcoded-developer-save-path).

Buttons:

| Button | Behaviour |
| --- | --- |
| **Play Game** | `change_scene_to_packed(game)` → `game_manager.tscn` |
| **Settings** | Logs `No Settings Yet` to `DebugUI`; no screen opens |
| **Quit** | `get_tree().quit()` |

There is no **Continue**, **Load**, **New Game**, or slot picker. The game
scene always loads the single save slot when it starts. See
[NP-027](known-problems.md#np-027-one-hardcoded-save-slot-and-no-load-option).

The title is a `RichTextLabel` using `[rainbow][wave]Skeleton Go UP!!!!`.
All button signals are connected in the scene file.

---

## HUD

`HUD` is a full-rect `Control` under `GameUI`.

### Health bones

- Redrawn on `HealthComponent.health_changed(current, max_health)`.
- One bone icon per point of `ceil(max_health)`.
- The icons are `TextureRect`s built at runtime from the full/broken bone
  textures, cropped with an `AtlasTexture` to remove empty side padding.
- For icon index `i`, `health_left = current - i`. If
  `health_left < 0.5`, the broken bone is shown at 35% alpha; otherwise the full
  bone is shown.
- Fractional health therefore rounds visually to the nearest half bone.
- The HBox grows and shrinks when max health changes. `HealthComponent` clamps
  health to a lower max, but equipping a health item does not heal. See
  [NP-031](known-problems.md#np-031-changing-max-health-does-not-heal).

### Cash and interaction

- `CashLabel` displays `Cash: %d`. The target behavior is to refresh from
  `player.get_cash()` from the existing `cash_changed` signal, so the HUD keeps
  no cash value of its own. The current source still reads `player.cash`, which
  is part of the cash ownership regression and stops player startup.
- `InteractIcon` is a centered prompt at the bottom of the screen. It is shown
  when the player detector enters an `InteractComponent` and hidden after
  interaction or exit.
- The HUD has no enemy health bar, objective text, depth indicator, minimap, or
  damage numbers.

`HUD._ready()` gets the first node in the `player` group, awaits `player.ready`
if necessary, then takes `player.stats` and connects `changed`. This ordering is
why the HUD sees the stats that were loaded by the player's `_ready()`.

`GameUI` toggles the HUD when the pause menu opens or resumes, so the HUD is
hidden behind the pause overlay.

---

## Inventory panel

`InventoryPanel` is hidden at startup and covers the screen with a dim
background when open. It pauses the tree while visible.

### Layout

| Area | Contents |
| --- | --- |
| Left gear grid | Two filler panels and the **Hand** slot |
| Center gear grid | **Head**, **Chest**, **Legs**, **Shoes** |
| Right gear grid | Filler and **Ring 1**, **Ring 2** |
| Bag | 16 slots in a 4-column grid |
| Capacity label | `used : max` slot count, not quantity |
| Stat sheet | "MR Skeletlington" and rows for the original ten stats |
| Loadout label | Present but never written |
| Sort button | Present but `visible = false` and unconnected |
| Tooltip | Floating item panel |

The visible gear slots are the seven entries in `InventoryManager.equipment`:
Hand, Head, Chest, Legs, Shoes, Ring 1, Ring 2. `NONE` is not shown.

The stat sheet contains nodes for the original ten `CharacterStats` keys.
`CharacterStats.stat_names()` now also returns `stance`, `windup_time`, and
`recovery_time`; those have no sheet nodes, and `InventoryPanel` skips keys
without a matching node. **Iframes** and **Lifesteal** rows are
`visible = false`, although the script still updates their labels. The other
eight original rows are visible. The sheet shows `stats.total` and the bonus
from `stats.get_bonus(key)` in green when it is non-zero.

`Loadout`, the hidden `Sort` button, and the cooldown overlay on slots are dead
paths in the current build. See
[NP-045](known-problems.md#np-045-inventory-sort-loadout-and-cooldown-ui-are-dead-code).

### Opening and closing

`GameUI._unhandled_input()` handles `toggle_inventory` (`Tab` or `I`):

- If the panel is visible, hide it and set `paused = false`.
- Otherwise show it and set `paused = true`.

`GameUI` has `process_mode = Always`, so this input continues to work while the
tree is paused. The inventory panel itself can be used while paused.

There is no close button in the panel. `Tab`, `I`, and leaving the game scene
are the ways out.

### Mouse actions

| Action | Where | Result |
| --- | --- | --- |
| LMB | Bag item | Equip to the first valid slot (rings: Ring 1, then Ring 2, then Ring 1) |
| LMB | Equipped item | Unequip to the first empty bag slot |
| RMB | Bag item | Drop one pickup in front of the player |
| RMB | Equipped item | **Nothing**; gear slots do not connect the signal |
| Drag | Bag ↔ bag | Exchange the two slots |
| Drag | Bag ↔ gear | **Nothing**; gear slots have no drop handler |
| Drag | Gear ↔ bag | **Nothing**; gear slots never start the drop path |

The tooltip advertises `LMB Equip`, `LMB Unequip`, and `Drag Move`. It does not
mention right-click dropping. Drag-and-drop is therefore only reliable between
bag slots; use left click for equipment. See
[NP-021](known-problems.md#np-021-inventory-drag-and-drop-is-incomplete).

If an equip or unequip fails because the bag is full, the inventory emits
`inventory_rejected`, and the panel writes the reason to `DebugUI`. The normal
UI does not show an error. A full pickup is handled by `ItemPickup` and also
only writes to the debug log. See
[NP-032](known-problems.md#np-032-inventory-feedback-is-hidden-in-the-debug-console).

### Slot appearance

Each `SlotWidget` draws:

- a dark panel with a border;
- the item icon, if any;
- a quantity label when `quantity > 1`;
- a placeholder label when empty;
- a crimson border when occupied, grey when empty, gold while a valid drag is
  hovering;
- an optional cooldown overlay.

Cooldown rendering exists, but no item currently calls `start_cooldown()`, and
the overlay's total duration is a fixed 1.0 s unrelated to any item. It never
appears in normal play.

### Tooltip

`ItemTooltip` follows the cursor and clamps itself to the viewport. It shows:

- item name;
- slot name and `xN` for a stack;
- 128×128 icon;
- description;
- every non-zero effective stat;
- an `if equipped:` block with the stat difference when a bag item is hovered;
- action hints.

Effective stats combine the item's `StatBonusStrategy` entries with
`InventoryItem.bonus_stats` (affixes). Affixes are not generated anywhere yet.
Stats are formatted through `CharacterStats.format_key_value()`: `move_speed`
and `crit_chance` are formatted as percentages. Move speed is actually a flat
value, so the tooltip and sheet show a misleading `%`. See
[NP-034](known-problems.md#np-034-stat-sheet-and-tooltip-labels-are-misleading).

`ItemTooltip.show_for(item, context)` receives comparison context, but the
current `show_for()` calls `_build_stats(item)` without it. The `if equipped:`
delta is therefore never rendered even though `_build_stats()` can format a
delta dictionary. The chest guide fixes the call; see
[the shared inventory foundation](guides/shop-inventory-and-chest-loot.md#124-add-stat-preview-on-statscomponent).

Invalid items hide the tooltip and print a message.

---

## Pause menu

`PauseMenu` is an always-processing full-rect `Control` under `GameUI`.

- Hidden at startup; `_ready()` also forces `get_tree().paused = false`.
- `toggle_pause()` flips `visible` and `SceneTree.paused` together.
- **Resume** toggles both and calls `hud.toggle_hud()`.
- **Settings** logs `No Settings Yet`.
- **Quit** checks `RunManager.is_run_active`.

### Quit behaviour

| State | What happens |
| --- | --- |
| Not in a run | `SaveManager.save_game(1)`, unpause, change to main menu |
| In a run | Show the loss warning; hide the normal buttons; save nothing |
| Warning → **Go Back** | Restore buttons |
| Warning → **Quit** | Unpause, change to main menu, **no save** |

The warning path does not call `RunManager.end_run()`, so
`RunManager.is_run_active` stays `true` and `current_depth` keeps its value.
The next game session starts in the hub, but the pause menu still thinks a run is
active: it refuses to save on Quit and keeps showing the warning. This is
[NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active).

The main menu is loaded by a path string rather than an exported
`PackedScene`. A static reference would create
`pause_menu → main_menu → game_manager → player → game_ui → pause_menu`, which
Godot cannot resolve (it reports `Parse Error: Busy`). See
[Conventions](conventions.md#avoid-static-scene-dependency-cycles).

### Pause and inventory can disagree

`PauseMenu` and `GameUI` both set `SceneTree.paused` independently:

- With the inventory open, `Esc` flips the pause menu visible and flips
  `paused` from `true` to `false`. The game resumes with **both** the inventory
  and pause menu on screen.
- With the pause menu open, `Tab` opens the inventory without closing the pause
  menu. Closing the inventory then sets `paused = false` while the pause menu is
  still visible.
- Another `Esc` can hide the pause menu while setting `paused = true`, leaving a
  frozen game with no visible menu.

This is [NP-005](known-problems.md#np-005-pause-and-inventory-overlays-can-desynchronise).
There is no shared UI state or input blocker to prevent it.

---

## Dialogue and shopkeeper

The dialogue box is a full-screen `VBoxContainer` with large margins. It
contains a `RichTextLabel` using `dialogue_box_style.tres`, and a one-shot
`DialogueTimer` with `wait_time = 5.0`.

`GameUI.dialogue_label_text(text)` sets the text and animates `visible_ratio`
from 0 to 1 over `text.length() * duration_per_character`. The scene overrides
`duration_per_character` to **0.02 s**; the script default is 0.03. The dialogue
timer then hides the box after five seconds.

The shopkeeper (`Scenes/Characters/NPC/Shopkeeper.tscn`) is a
`CharacterBody3D` on the NPC layer (8) masking World + Player (3). It has an
`InteractComponent` with a 1 m sphere. Its `on_interact()`:

1. Finds the `game_ui` group.
2. Plays the `skeleton-skeleton|taunt` animation.
3. Picks a random line from a hardcoded array.
4. Shows the dialogue box and starts the typewriter.

There is no shop, no price list, no purchase action, and no way to advance or
dismiss dialogue manually. Interacting again replaces the text and restarts the
timer.

---

## Interaction

`PlayerInteractComponent` is an `Area3D` child of the player:

- layer 0, mask 16 (Interactable);
- `SphereShape3D` radius 1.5 m at the player origin.

`InteractComponent` is an `Area3D` on layer 16 with mask 0:

- radius 1.5 m by default;
- the shopkeeper's instance is overridden to radius 1.0;
- pickups use the default.

On area entered, the player component stores the **last** `InteractComponent`
and calls `game_ui.show_interact_icon()`. On area exited, it clears the target
and calls `GameUI.hide_all()` if it was the current one. `GameUI.hide_all()`
hides the dialogue box, interaction icon, and inventory panel. Walking away from
an interactable while dialogue is open therefore hides the dialogue early.

On `E`:

- with a target: hide the icon, call `target.interact()`, then clear the target;
- without a target: `GameUI.hide_all()`.

Limitations:

- only one interactable is remembered; overlapping areas resolve by the last
  `area_entered`;
- the icon stays hidden after an interaction until the player leaves and
  re-enters;
- the target does not need to be the nearest one;
- there is no prompt text, only the hand icon;
- `E` is also the debug cheat key when the console is visible.

`InteractComponent.interact()` calls `on_interact()` on its parent if that method
exists. `ItemPickup` and `Shopkeeper` both implement it.

### Pickup flow

`ItemPickup`:

1. On ready, creates an `InventoryItem` from `item_data` and instantiates the
   model (`model_scene` or `item_data.model`).
2. On interact, finds the player's `InventoryManager`.
3. Calls `add_item()`.
4. If the item ended up in storage, tries `equip_to_free_slot()`.
5. Marks itself taken and frees itself.

If the bag is full, it logs `Backpack full: <name>` and stays in the world.
There is no on-screen feedback.

---

## Debug console

`DebugUI` is an autoload `CanvasLayer` with a `RichTextLabel`. It starts
`visible = false`.

- Toggle action: `toggle_console`, bound to **physical keycode 167**, which
  Godot reports as `KEY_SECTION` ("Section", `§`). It is **not** the grave/accent
  key (`KEY_QUOTELEFT = 96`) on a US layout.
- Each message is stored with an expiry 5 seconds in the future.
- At most 30 messages are kept.
- The cleanup loop removes expired messages and appends new text.
- There are no console commands; it is a log display.

When visible, `E` does two extra things:

- Player: adds `+1` to `max_health` and prints the new total.
- Every enemy: emits `killed` and frees itself (bypassing death state and cash).

Because `E` is also `interact`, pressing it near a pickup or the shopkeeper
performs the normal interaction too. The console starts hidden, but the cheats
are compiled into normal builds. See
[NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

---

## Input summary

| Action | Binding | Handler |
| --- | --- | --- |
| Attack | Left mouse button | Player idle/move states |
| Interact | `E` | `Player._unhandled_input` |
| Pause | `Esc` | `GameUI._unhandled_input` |
| Inventory | `Tab`, `I` | `GameUI._unhandled_input` |
| Debug console | Section key (physical 167) | `DebugUI._input` |
| Reset / kill | `R` | `Player._unhandled_input` |

There is no rebinding UI. The main menu Settings button and the pause menu
Settings button are both stubs; `SettingsManager` writes a config file but
applies nothing. See
[NP-026](known-problems.md#np-026-settings-are-inert).

---

## Known UI limitations

- Pause and inventory can desynchronise the paused state.
- Drag and drop only works between bag slots.
- Inventory errors are only visible in the hidden debug console.
- The stat sheet has no rows for stance, windup time, or recovery time, and it
  hides i-frames and life steal. It labels flat move speed as a percentage.
- The tooltip receives comparison context but currently drops it.
- The HUD cash label still reads the duplicate `Player.cash` field; it should
  read `player.get_cash()` from `PlayerStats.cash`.
- The Sort button, Loadout label, and cooldown overlay are dead.
- The interaction system remembers only one target and gives no text prompt.
- The shopkeeper has dialogue but no shop.
- The debug console ships with cheats and a non-obvious key.
- There is no controller support, key rebinding, or accessibility menu.

The complete register is in [Known problems](known-problems.md).

*China #1*
