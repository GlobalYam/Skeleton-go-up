# UI and interaction

The UI is a single always-processing `GameUI` overlay owned by the player
scene. It contains the HUD, inventory, treasure chest selection, pause menu,
dialogue box, and tooltips. The main menu is separate. Interaction uses an
`Area3D` pair for pickups, treasure chests, and the shopkeeper.

This page describes the current UI, including the parts that are placeholders or
unreachable. The inventory data model is in [Inventory](inventory.md); pausing
and save behaviour are in [Save and stats](save-and-stats.md).

---

## Scene map

| Scene | Script | Process mode | Role |
| --- | --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `main_menu.gd` | default | Main scene |
| `Scenes/UI/loading_screen.tscn` | `loading_screen.gd` | **Always** (`process_mode = 3`) | Game-start loading overlay and effect warmup |
| `Scenes/UI/game_ui.tscn` | `game_ui.gd` | **Always** (`process_mode = 3`) | Overlay root |
| `Scenes/UI/hud.tscn` | `hud.gd` | inherits Always | Health, cash, interaction icon and prompt |
| `Scenes/UI/inventory_panel.tscn` | `inventory_panel.gd` | inherits Always | Equipment, bag, stat sheet |
| `Scenes/UI/pause_menu.tscn` | `pause_menu.gd` | **Always** (`process_mode = 3`) | Pause, settings stub, quit |
| `Scenes/UI/item_tooltip.tscn` | `item_tooltip.gd` | inherits Always | Item details |
| `Scenes/UI/slot_widget.tscn` | `slot_widget.gd` | inherits Always | One inventory slot |
| `Scenes/UI/chest_panel.tscn` | `chest_panel.gd` | inherits Always | Treasure chest choices and item comparison |
| `Scenes/UI/item_comparison_view.tscn` | `item_comparison_view.gd` | inherits Always | Candidate item preview in chest UI |
| `Scenes/UI/shop_panel.tscn` | `shop_panel.gd` | inherits Always | Hub stock, purchases, cash, and item comparison |
| `Scenes/UI/interaction_prompt.tscn` | HUD child | inherits Always | Contextual action text and key hint |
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
| **Play Game** | `await LoadingScreen.load_game(game)` → warms effects, then `game_manager.tscn` |
| **Settings** | Logs `No Settings Yet` to `DebugUI`; no screen opens |
| **Quit** | `get_tree().quit()` |

There is no **Continue**, **Load**, **New Game**, or slot picker. The game
scene always loads the single save slot when it starts. See
[NP-027](known-problems.md#np-027-one-hardcoded-save-slot-and-no-load-option).

The title is a `RichTextLabel` using `[rainbow][wave]Skeleton Go UP!!!!`.
All button signals are connected in the scene file.

---

## Loading screen

`Scenes/UI/loading_screen.tscn` is the `LoadingScreen` autoload. It is hidden
except while starting the game from the main menu.

- It pauses the tree, shows a full-screen black `Backdrop` with a progress bar,
  and loads the game scene (threaded if it is not already cached).
- It instantiates every scene in `Scripts/Effects/effect_catalog.gd` once under
  a hidden, non-processing `Node3D`, four at a time, for one frame. This covers
  the death burst, sparkles, crackle trails, crit effect, fireball, damage
  circle, coin pickup ring, attacks, coin and pickup scenes, the loot chest, and
  the enemy scenes that `BaseRoom` spawns.
- It also instantiates each distinct `ItemData.model` and equipment
  `visual_profile.visual_scene`, unless `warm_item_models` is off.
- It then unpauses, fades the overlay out, and lets the game run.
- If loading fails it unpauses and hides, leaving the main menu in place.

The purpose is to move first-use resource loads, material setup and rendering
pipeline compiles out of gameplay. The catalog is the list to extend when a new
effect or spawnable scene is added. Room-to-room changes are unaffected and
still use `TransitionScreen`.

---

## HUD

`HUD` is a full-rect `Control` under `GameUI`.

### Health bar

`Scenes/UI/Health_bar.tscn` is instanced as `HealthBar` under
`HealthContainer/HealthHbox`. It is a `SegmentedHealthBar` (see
`Scenes/UI/health_bar.gd`).

- Redrawn on `HealthComponent.health_changed(current, max_health)`.
- One segment per HP (`hp_per_segment = 1`).
- Bone icons from `Healt_points_full_bone.png` form the first and last health
  caps; the middle cells are normal segments. The right bone switches to
  `Healt_points_half_bone.png` whenever health is below max; at 0 HP both bones
  are broken.
- The bar grows one cell width per HP until 15 HP, reaching about half the
  viewport width. Above 15 HP the length stays fixed and the extra HP becomes
  more cells inside the same length.
- The red fill runs halfway into each bone cap. At full HP it reaches the
  centre of the right bone; below full HP it stops at the last filled cell, and
  the broken right bone signals the missing health.
- There is no separate rounded end cap, so one point of damage empties exactly
  one cell (the last middle cell or the right bone cap).
- `HUD._bar_width()` implements that growth. `HUD._refresh_bar_geometry()` also
  lowers `cap_left` when the cells get narrow, so the NinePatch pieces do not
  overlap.
- Width is recalculated when the viewport resizes.
- The fill slides to a new value over `drain_time` (0.5 s in the scene).
- `HealthComponent` clamps health to a lower max, but equipping a health item
  does not heal. See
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

Effective stats combine the stats of the item's `StatBonusStrategy` with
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

## Treasure chest panel

`GameUI` contains a hidden `ChestPanel`. When the player interacts with a
`LootChest`, `GameUI.show_chest()` opens the panel and presents its offers as
buttons with the item name, slot, and icon. Focusing an offer previews its stat
changes in `ItemComparisonView`; selecting one calls `LootChest.choose()`, which
hands the item to the player's inventory and consumes the chest on success.

The current treasure-room resource offers three distinct item choices by
default. The player takes one. The panel can also be closed with its close
button or `Esc`. This is the treasure reward flow, separate from the stock-backed
hub shop described below.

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
| Warning → **Quit** | `RunManager.abandon_run()`, unpause, change to main menu, **no save** |

`abandon_run()` resets the run like `end_run()` but does not save, does not count a
cleared boss and does not reload the scene. The warning (`QuitWarning`) is a child of
`QuitButton` inside `ButtonContainer`, so hiding the container would hide it too: the
warning instead hides the three buttons' drawing (`self_modulate`), disables them, and
is placed where they are. The old commented-out check in `_on_quit_button_pressed()` is
kept as it was ([NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active), fixed 2026-12-02).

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
`InteractComponent` with a 1 m sphere and `Resources/Shop/hub_stock.tres`.
Interacting plays the taunt animation and opens the shop panel when stock exists.
If stock is empty or unassigned, it falls back to a random dialogue line and the
five-second typewriter box.

## Shop panel

`ShopPanel` is a hidden modal under `GameUI`. It reads the shopkeeper's
`ShopStock.entries`, shows item prices and stock, previews item stat changes, and
updates its cash label from `Player.get_cash()` / `cash_changed`. A purchase
checks cash and inventory capacity, spends cash, acquires the item, decrements
finite stock, saves, and refreshes the panel. Failed acquisition refunds cash.
`-1` stock means unlimited. The hub shop is functional; the run generator does
not currently produce a `SHOP` room.

---

## Interaction

`PlayerInteractComponent` is an `Area3D` child of the player:

- layer 0, mask 16 (Interactable);
- `SphereShape3D` radius 1.5 m at the player origin.

`InteractComponent` is an `Area3D` on layer 16 with mask 0:

- radius 1.5 m by default;
- the shopkeeper's instance is overridden to radius 1.0;
- pickups use the default.

The player component keeps all overlapping `InteractComponent`s, then selects
the highest priority and, among equal priorities, the nearest target. It reads
each target's prompt and data each frame and updates the contextual prompt when
the selected target changes. Pickups have higher priority than chests, which
have higher priority than NPCs. Leaving an area removes only that target; it
does not automatically hide an unrelated dialogue box.

On `E`:

- with a target: clear the selected target, call `target.interact()`, then
  refresh candidates;
- without a target: do nothing.

Limitations:

- overlapping interactables are resolved by priority and distance, not a
  dedicated target-selection UI;
- prompt visibility depends on the current target's prompt being non-empty;
- there is no separate aim indicator;
- `E` is also the debug cheat key when the console is visible.

`InteractComponent.interact()` calls `on_interact()` on its parent if that method
exists. `ItemPickup`, `LootChest`, and `Shopkeeper` implement it.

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

With a treasure chest's reward panel open, `R` rerolls its offers from the room's loot table and
redraws the cards (`RewardUI.reroll()` → `LootChest.reroll()`). This only works while the debug
console is visible. The game is paused by the modal, so `R` cannot also trigger the player's reset
key. A chest with no source room, such as one filled by hand, rerolls the stat rolls of its current
offers instead.

`DebugUI` runs with `PROCESS_MODE_ALWAYS`, so the console can still be toggled and its keys used
while the tree is paused (the chest panel, inventory, or pause menu).

While it is visible, `+` and `-` (also on the number pad; matched by character, so any
keyboard layout works) move the player's camera 10% closer or further along its view line,
between 5 and 120 m (`DebugUI.zoom_camera`). Holding a key repeats. The new distance and
`follow_offset` are printed; the change is not saved, so copy a value you like into the
`PhantomCamera3D`'s `follow_offset` in `skellington.tscn` (36 m, `(16, 28, 16)`, by default).

`,` and `.` make the pixelation finer and coarser: they change `PixelateEffect.pixel_size` by one,
between 1 (no pixelation at 1080p) and 32 (`DebugUI.change_pixel_size`). The effect reads it every
frame, and the character outline follows. The new size is printed; it is not saved, so copy it into
`Resources/Rendering/pixelate_compositor.tres` (2 by default).

Because `E` is also `interact`, pressing it near a pickup, chest, or shopkeeper
performs the normal interaction too. The console starts hidden, but the cheats
are compiled into normal builds. See
[NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

---

## Input summary

`InputManager` (autoload) tracks the last device used. It hides the mouse cursor
while a controller is active, restores it on mouse movement, and supplies Xbox or
PlayStation glyphs based on the controller name. Menus take focus automatically
when the controller becomes active, and panels expose `focus_first()` for their
first useful control.

| Action | Keyboard/mouse | Controller | Handler |
| --- | --- | --- | --- |
| Move | `WASD` | Left stick / D-pad | Player states |
| Aim | Mouse cursor | Right stick | `Player.get_aim_direction()` |
| Attack | Left mouse button | `B` / Circle | Player idle/move states |
| Dash | `Space` | `A` / Cross | Player move state |
| Interact | `E` | `X` / Square | `Player._unhandled_input`, `PlayerInteractComponent` |
| Pause | `Esc` | Start / Options | `GameUI._input` |
| Close/cancel | `Esc` | `B` / Circle | `GameUI._input`, panels |
| Inventory | `Tab`, `I` | `Y` / Triangle | `GameUI._input` |
| Inventory body part | `[`, `]` | LB / RB or L1 / R1 | `InventoryPanel._unhandled_input` |
| Inventory rotation | Right-drag | Right stick | `InventoryModelPreview._process` |
| Inventory drop | Drop button | `A` / Cross | `InventoryPanel._unhandled_input` |
| Debug console | Section key (physical 167) | Back | `DebugUI._input` |
| Reset / kill | `R` | — | `Player._unhandled_input` |

The interaction prompt shows `InteractButton.png` for the keyboard and the
mapped face-button glyph for a controller. The controller crosshair uses
`Assets/2D/UI/ControllerIcons/crosshair.png`, sits in the right-stick aim
direction, and is capped at `HUD.controller_crosshair_distance` metres. It hides
while the right stick is inside its aiming deadzone.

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
- The HUD cash label reads `player.get_cash()` from `PlayerStats.cash`; cash
  persistence works, but the shopkeeper still has no complete purchase flow.
- The Sort button, Loadout label, and cooldown overlay are dead.
- The interaction system remembers only one target and gives no text prompt.
- The hub shop works, but there is no generated `SHOP` room.
- The debug console ships with cheats and a non-obvious key.
- There is no key rebinding or accessibility menu.
- Controller glyphs cover face buttons, shoulders, and the two 2D stick movement
  markers; controls without supplied art use text.

The complete register is in [Known problems](known-problems.md).

*China #1*
