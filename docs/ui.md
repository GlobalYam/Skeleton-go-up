# UI and interaction

The UI is a single always-processing `GameUI` overlay owned by the player
scene. It contains the HUD, inventory/equipment screen, chest reward panel,
pause menu, settings, dialogue box, shop/ring/weapon panels, and tooltips. The
main menu is separate. Interaction uses an `Area3D` pair for pickups, treasure
chests, the shopkeeper, and other interactables.

This page describes the current UI, including the parts that are placeholders or
unreachable. The inventory data model is in [Inventory](inventory.md); pausing
and save behaviour are in [Save and stats](save-and-stats.md).

---

## Scene map

| Scene | Script | Process mode | Role |
| --- | --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `main_menu.gd` | default | Main scene |
| `Scenes/UI/loading_screen.tscn` | `loading_screen.gd` | **Always** (`process_mode = 3`) | Autoload game-start loading overlay and effect warmup |
| `Scenes/UI/game_ui.tscn` | `game_ui.gd` | **Always** (`process_mode = 3`) | Overlay root and modal owner |
| `Scenes/UI/hud.tscn` | `hud.gd` | inherits Always | Health, cash, floor/room, interaction prompt and crosshair |
| `Scenes/UI/inventory_UI.tscn` | `inventory_panel.gd` | inherits Always | Character preview, selected equipment, stat sheet |
| `Scenes/UI/settings_panel.tscn` | `settings_panel.gd` | **Always** (set in `_ready()`) | Audio and graphics settings, used by both menus |
| `Scenes/UI/pause_menu.tscn` | `pause_menu.gd` | **Always** (`process_mode = 3`) | Pause, settings, quit |
| `Scenes/UI/item_tooltip.tscn` | `item_tooltip.gd` | inherits Always | Item details, used inside comparison views |
| `Scenes/UI/item_comparison_view.tscn` | `item_comparison_view.gd` | inherits Always | Candidate item beside the equipped item |
| `Scenes/UI/reward_ui.tscn` | `reward_ui.gd` | inherits Always | Treasure chest reward cards |
| `Scenes/UI/reward_card.tscn` | `reward_card.gd` | inherits Always | One reward card, model preview, and equipped comparison |
| `Scenes/UI/shop_panel.tscn` | `shop_panel.gd` | inherits Always | Hub stock, purchases, cash, and item comparison |
| `Scenes/UI/ring_shop_panel.tscn` | `ring_shop_panel.gd` | inherits Always | Hub ring purchases, upgrades, and loadout |
| `Scenes/UI/weapon_rack_panel.tscn` | `weapon_rack_panel.gd` | inherits Always | Hub weapon unlocks and loadout, as paged reward cards |
| `Scenes/UI/interaction_prompt.tscn` | HUD child (`interaction_prompt.gd`) | inherits Always | Contextual action text, key hint, and item comparison |
| `Scenes/Utility/debug_ui.tscn` | `debug_ui.gd` | autoload | Hidden log overlay and debug keys |
| `Scenes/Components/interact_component.tscn` | `interact_component.gd` | default | Interactable area |
| `Scenes/Components/player_interact_component.tscn` | `player_interact_component.gd` | default | Player detector |

`GameUI` is a full-rect `Control` and is part of `skellington.tscn`. The pause
menu and inventory remain responsive while the tree is paused because their
process mode is `Always`.

`Scenes/UI/inventory_panel.tscn` and `Scenes/UI/slot_widget.tscn` still exist, but
nothing in the current game instantiates them. They are legacy versions of the
inventory UI. The legacy `ChestPanel` was removed on 2026-12-10.

---

## Main menu

`Scenes/UI/main_menu.tscn` is the project's main scene. It is both a menu and a
small 3D showcase. It plays the hub song, fading out fast on Play (see
[Audio](audio.md#music)):

- `Background` holds a `SubViewportContainer` → `SubViewport` (1152×648,
  update mode `Always`) with an orthographic `Camera3D` at `z ≈ 7.89`.
- `WorldEnvironment` and the rotating `skeleton` instance are siblings of the
  `SubViewport` under `Background`, not children of it. The camera is scoped to
  the viewport, so the effect works because the menu contains no other camera.
  Adding another camera to this scene will change what is shown.
- `_ready()` creates an infinite tween that rotates the skeleton a full turn
  every 4 seconds.
- `_ready()` also prints a hardcoded developer save path:
  `Save file location for kasper: /home/kasper/.local/share/godot/app_userdata/NumbersGoUp/`.
  See [NP-046](known-problems.md#np-046-main-menu-prints-a-hardcoded-developer-save-path).

Buttons:

| Button | Behaviour |
| --- | --- |
| **Play Game** | `await LoadingScreen.load_game(game)` → warms effects, then `game_manager.tscn` |
| **Settings** | Opens the shared `SettingsPanel` and hides the menu buttons |
| **Quit** | `get_tree().quit()` |

There is no **Continue**, **Load**, **New Game**, or slot picker. The game
scene always loads the single save slot when it starts. See
[NP-027](known-problems.md#np-027-one-hardcoded-save-slot-and-no-load-option).

The title is a `RichTextLabel` using `[rainbow][wave]Skeleton Go UP!!!!`.
All button signals are connected in the scene file. Closing settings restores
the menu, and the controller gets focus back on the Settings button.

---

## Loading screen

`Scenes/UI/loading_screen.tscn` is the `LoadingScreen` autoload. It is hidden
except while starting the game from the main menu.

- It pauses the tree and fades its black `Backdrop` in over the main menu
  (`FADE_IN_SECONDS` 0.6; the menu stays visible under it). Then it shows only a
  small "Loading..." (`CornerLabel`) in the bottom right corner and loads the game
  scene (threaded if it is not already cached). The title, status and progress
  bar panel (`Center`) is hidden for now (`SHOW_PANEL`).
- The game scene is an `@export` on the main menu, so it is already loaded with
  the menu and the threaded load is skipped: the real load happens before the
  menu appears. To be looked at.
- It instantiates every scene in `Scripts/Effects/effect_catalog.gd` once under
  a hidden, non-processing `Node3D`, four at a time, for one frame. This covers
  the death burst, sparkles, crackle trails, crit effect, fireball, damage
  circle, coin pickup ring, attacks, coin and pickup scenes, the loot chest, the
  condition visuals, and the enemy scenes that `BaseRoom` spawns (the Big Guy too).
- It makes the hit flash's cut-out material once (`Character.warm_flash()`).
- It also instantiates each distinct `ItemData.model` and equipment
  `visual_profile.visual_scene`, unless `warm_item_models` is off.
- It then unpauses, fades only its "Loading..." out over 0.25 s and hides. The screen
  stays black: the player's intro has put its own black screen under it and
  fades the hub in from black (see [Player](player.md#intro)).
- If loading fails it unpauses and hides, leaving the main menu in place.

The purpose is to move first-use resource loads, material setup and rendering
pipeline compiles out of gameplay. The catalog is the list to extend when a new
effect or spawnable scene is added. Room-to-room changes are unaffected and
still use `TransitionScreen`.

---

## HUD

`HUD` is a full-rect `Control` under `GameUI`. It also shows the current floor
and room.

### Health bar

The health bar is built by `hud.gd`; there is no `Health_bar.tscn`,
`health_bar.gd`, or `SegmentedHealthBar` any more.

- `HealthContainer/HealthHbox/HealthBarSegments` is an `HBoxContainer` filled at
  runtime with instances of `Scenes/UI/health_bar_segment.tscn`.
- `HealthBarEnd` is a separate end piece with its own fill. Together there is one
  normal segment for every point of max health except the last, plus the end
  piece for the last point. At 6 max HP that is five segments and one end piece.
- `_sync_segment_count(maximum)` creates or removes segments only when max
  health changes. `_apply_health_fill()` fills each segment's `Fill` child by
  `_shown_health - segment_index`, clamped to 0–1. The end fill uses
  `_shown_health - segment_count`.
- Each segment is a 64×64 NinePatch with its fill offset 6 px into the segment,
  so a filled point reaches into the next piece. A `HealthContainer` bone
  `TextureRect` is the static left cap; `segments_end.png`/`red_end.png` make
  the right cap.
- `HealthComponent.health_changed(current, max_health)` drives the redraw.
- The first value snaps, so loading a save does not animate up from empty. Later
  values slide over `fill_animation_time`, which is **0.12 s** in `hud.tscn`
  (the script export default is 0.35).
- A bar wider than the screen is squeezed sideways to fit, from its left end
  (`_fit_health_bar()`, run when max health changes and on resize). It scales
  `HealthHbox` through its offset transform, because the `MarginContainer`
  resets a child's own scale, and `_ready()` makes `HealthContainer` grow to the
  right only, since its layout preset grows both ways and pushed a long bar off
  the left edge. Fixed
  [NP-067](known-problems.md#np-067-the-health-bar-has-no-width-limit) 2026-12-10.
- `HealthComponent` clamps health when max health falls, but equipping a health
  item does not heal. See
  [NP-031](known-problems.md#np-031-changing-max-health-does-not-heal).

### Cash, floor, room, and interaction

- The three labels sit in the **collapsing panel** (`Scenes/UI/colapsing_hud.tscn`
  with `Scripts/UI/hud_collapsing_ui.gd`, since 2026-12-07), instanced in `hud.tscn`
  as `CollapsingHUD` and moved 45 px down so it clears the health bar and 18 px left
  so its frame lines up with the bar's left edge (x 20). Cash stays on top; floor
  and room fold away under it. It stays open (`auto_close_delay` 0; above 0 it
  closes by itself that many seconds after the scene starts), and the `Banner`
  button under it opens and closes it with the mouse. The banner takes no keyboard or controller focus, and
  there is no key or button for it yet. A banner click also counts as an attack,
  because the player reads the attack action directly. The diamond background
  scrolls (`Scenes/UI/hud_background.gd`). The panel is as wide as its widest line
  (`fit_to_text()`, run whenever a label's text or the screen size changes), with
  the same gap after the text as before it (`right_padding` below 0).
- Since 2026-12-10 `hud.tscn` draws the panel at **0.7 scale** (`CollapsingHUD`
  `scale`), moved to offset (-11, 31) so its top-left corner stays where it was at
  full size (x 16, y 56 on the 1152×648 base screen); `fit_to_text()` and the fold height work in the panel's own units,
  so they hold at any scale. Folding is remembered (static
  `remembered_collapsed`): every room builds a new HUD, which starts folded,
  with no slide and no auto close, until the banner opens it again.
- `CashLabel` displays the cash number (`"       %d"`: the spaces leave room for
  the panel's coin picture) from `player.get_cash()`. It refreshes from
  `player.cash_changed`, so the HUD keeps no cash value of its own.
- `FloorLabel` displays ` Floor: %d` from `RunManager.current_floor`.
- `RoomLabel` displays `Room: depth/rooms_per_floor`, `Room: Treasure` for a
  treasure room, or `Room: Skelly's Grave` before a run room is loaded. It is a
  depth readout, not a count of rooms entered, so an elite skip can show room 4
  as the second room of a floor.
- `InteractionPrompt` is a centred panel at the bottom of the screen. It shows
  the target's prompt and the mapped interact glyph. When the target supplies an
  `InventoryItem`, it also shows an `ItemComparisonView` preview (new item vs.
  equipped).
- `InteractIcon` still exists in the HUD, but the pickup/chest/shopkeeper flow
  uses the text prompt rather than this icon.
- The HUD has no enemy health bar, objective text, minimap, or damage numbers.
  Floor/room labels are the only run progress display.

`HUD._ready()` gets the first node in the `player` group, awaits `player.ready`
if necessary, then takes `player.stats`, `player.health`, and
`player.inventory_manager`. It connects `cash_changed`, `health_changed`,
`RunManager.floor_changed`, and `RunManager.room_change_requested`.

`GameUI` toggles the HUD when the pause menu opens or resumes, so the HUD is
hidden behind the pause overlay.

---

## Inventory panel

`InventoryPanel` in `Scenes/UI/inventory_UI.tscn` is hidden at startup. It covers
most of the screen with a dim, animated background when open. `GameUI` opens it
as a modal and pauses the tree.

### Layout

| Area | Contents |
| --- | --- |
| Left column | A 3D preview of the player model with clickable body parts |
| Centre column | **SelectedGearStats**: selected part, equipped item, item list, effects, description, and **Drop** |
| Right column | **Stats**: health, cash, and the live stat rows |
| Hidden legacy controls | `Equip`/`Unequip` buttons, live-model toggle, and old bag/sheet nodes |

There is **no bag grid** in the current screen, and `InventoryManager` has
`backpack_enabled = false`. A picked-up item therefore equips directly into its
slot; if the slot is occupied, the old item is dropped back into the world.
Items that are not equippable are rejected. The `storage` array and its 16 slots
still exist in the manager, but no current UI exposes them.

The equipped parts are the main hand, off-hand, head (a stack of hats), chest,
legs, and shoes. Rings are not part of this panel: they live in the hub ring
shop and `RingComponent`. `Scenes/UI/inventory_panel.tscn` still contains the
old gear grid, bag, capacity label, Loadout label, and hidden Sort button, but
that scene is not used by `game_ui.tscn`.

The stat sheet uses `PlayerStatsPanel.SHOWN_STATS`: max health, move speed,
attack, strength, attack speed, attack velocity, attack size, crit chance, and
cash gain, plus Health and Cash lines. It omits defence, crit multiplier,
i-frames, life steal, stance, windup, and recovery. For max health, move speed,
attack size, and crit chance it shows the total and the item bonus in
parentheses. Attack is shown as the bonus only; attack speed is a percentage;
attack size is shown as `xN`.

### Opening and closing

`GameUI._input()` handles `toggle_inventory` (`Tab` or `I`):

- If the panel is visible, hide it and clear the modal pause.
- Otherwise, if no other modal or the pause menu is open, show it and pause the
  tree.

`GameUI` has `process_mode = Always`, so this input continues to work while the
tree is paused. `Esc`/`ui_cancel` closes the inventory before it can open the
pause menu. There is no close button in the panel; `Tab`, `I`, and `Esc` are the
ways out.

The old pause/inventory desynchronisation is fixed: `GameUI` owns one
`_active_modal`, refuses to open a modal while the pause menu is visible, and
closes the active modal before handling pause. See the archived
[NP-005](known-problems.md#np-005-pause-and-inventory-overlays-can-desynchronise).

### Mouse and controller actions

| Action | Where | Result |
| --- | --- | --- |
| LMB | Body part in the 3D preview | Selects that part and opens it in the equipment panel |
| RMB drag | 3D preview | Rotates the preview horizontally |
| LMB | Item list row | Selects the item shown in the equipment panel |
| LMB | **Drop** | Drops the shown item as a pickup in front of the player |
| Controller right stick | 3D preview | Rotates the preview |
| Controller shoulder buttons | Anywhere in the panel | Cycles Hand, Off-hand, Head, Chest, Legs, Shoes |
| Controller A / Cross | Item list focused | Drops the selected item |
| Controller B / Circle | Anywhere in the panel | Closes the panel |

There is no bag-to-gear or gear-to-bag drag and drop; the old slot widgets are
not used. The equipment panel's `Equip` and `Unequip` buttons are present in the
scene but hidden, and `_on_equip_button_pressed()` is a no-op. Item changes are
handled by equipping on pickup and by the **Drop** action.

The equipment panel shows the selected item's effects above its stat bonuses,
then the flavour description. Condition names in the effects are coloured;
hovering one shows its definition in a small panel by the mouse
(`ConditionHover`, see [Conditions](conditions.md)).
`EquipmentPanel._fit_text()` keeps the whole text inside the panel: when it
would push the title or the Drop button out, the item picture gets shorter (down
to 64 px), then the effects text smaller (down to size 8).

### Slot appearance

There are no inventory slot widgets in the current screen. The 3D preview draws
corner brackets around the hovered part (cyan) and the selected part (black),
and hides that selection when the panel closes. `SlotWidget` and its crimson
occupied/grey empty/gold drag-hover styling belong to the unused
`inventory_panel.tscn` and are not part of normal play.

### Tooltip

`ItemTooltip` is no longer attached to inventory slots. It is instanced inside
`ItemComparisonView`, which is used by the shop and the interaction prompt. The
reward cards, and the weapon rack that reuses them, use their own
equipped-difference box instead.

- It shows the item name, slot and `xN` stack, icon, the item's effects with the
  definitions of the conditions they name (`ConditionText`), the flavour description
  (not when `compact`), every non-zero effective stat, and action hints when the
  caller enables them. The text wraps at `TEXT_WIDTH` (340, compact 260) and the
  tooltip shrinks to it a frame after showing, once the text has measured itself.
  Compact tooltips include the effects, so the pickup pop-up grows with long texts.
- `show_for(item, context)` supports `compact`, `follow_cursor`, `show_hints`,
  `from_equipment`, `backpack_enabled`, and `delta`. `_build_stats()` still
  ignores `delta`; the comparison view instead shows the candidate and equipped
  items as two separate tooltips.
- Effective stats combine the item's `StatBonusStrategy` with
  `InventoryItem.bonus_stats` (affixes) and `rolled_stats`. Affixes are not
  generated anywhere yet.
- Stats are formatted through `CharacterStats.format_key_value()`: attack speed,
  crit chance, and damage percent use `%`; move speed is a flat value and is no
  longer mislabelled as a percentage.
- The roll-range line (`_build_roll_line()`) is present but commented out. The
  actual rolled values are shown as stats, not as a min–max range.

Invalid items hide the tooltip. The comparison previews in the shop and
interaction prompt are implemented through `ItemComparisonView`; the reward
cards, and the weapon rack built from them, have their own equipped-difference
box. See
[NP-034](known-problems.md#np-034-some-stats-are-missing-or-misformatted-in-the-ui).

---

## Treasure chest panel

`GameUI` uses `RewardUI` (`Scenes/UI/reward_ui.tscn`). Interacting with a `LootChest` calls `GameUI.show_chest()`.

- `RewardUI` has five `RewardCard` slots. A chest opens with up to
  `RoomData.loot_choice_count` offers (three for the current treasure room).
- Each card shows the item's 3D model or icon, name, effects/stats, flavor text,
  and an "Equipped" comparison box. Condition names in the effects are coloured;
  hovering one shows its definition (`ConditionHover`). The card's full-size
  `Button` keeps keyboard and controller focus but ignores the mouse (it used to sit
  on top of the text and block the hover); the card itself takes mouse hover and
  clicks (`_route_mouse()`, `_gui_input()`), and the effects label passes the mouse
  up to it, so clicking the card on its text still picks it. Selecting a card calls `LootChest.choose()`,
  which gives the item to the player and consumes the chest on success.
- `Esc` closes the panel without claiming. The **Skip** button does the same.
  Number keys `1`–`5` select an offer directly.
- Opening a chest also heals the player to full.
- While the debug console is visible, `R` rerolls the chest offers from its
  source room and redraws the cards.

The current treasure-room resource offers three distinct item choices by
default. The player takes one. This is the treasure reward flow, separate from
the stock-backed hub shop described below.

---

## Death screen

`Scenes/UI/death_screen.tscn` (`DeathScreen`, CanvasLayer 20), made by `PlayerDeath`
1.2 s after death: a dark veil, "You died", "Reached floor N" and a "Back to the hub"
button (focused, so a controller works), styled like the main menu, fading in over
`fade_time` 0.6 s. The button's `continue_pressed` ends the run, see docs/player.md.

## Pause menu

`PauseMenu` is an always-processing full-rect `Control` under `GameUI`.

- Hidden at startup; `_ready()` also unpauses the tree unless the loading screen is loading.
- `open()` and `close()` only show and hide it (`close()` also closes settings and the quit
  warning). `GameUI.open_pause()` / `close_pause()` call them and then set the pause and HUD.
- `back()` closes an open sub-screen (settings or the quit warning) and returns true.
- **Resume** emits `resume_requested`; `GameUI` closes the menu.
- **Settings** opens the shared `SettingsPanel` and hides the pause buttons.
- **Abandon run** (since 2026-12-10, shown only while `RunManager.is_run_active`)
  ends the run as dying does, with no confirmation: coins in the room are
  collected, the run's items are cleared, and `RunManager.end_run()` saves and
  reloads into the hub with the fall intro. A boss already killed this run still
  gives the hub chest.
- **Quit** checks `RunManager.is_run_active`.

### Settings

Both the main menu and pause menu open the same `SettingsPanel`.

| Control | Applies |
| --- | --- |
| Master / SFX / Music | Bus volume and mute through `AudioServer` |
| Fullscreen | `DisplayServer.window_set_mode()` |
| Vsync | `DisplayServer.window_set_vsync_mode()` |
| Render resolution | `Viewport.scaling_3d_scale`, 0.25–1.0 |
| Character outlines | `outlines_changed` signal, followed by `CharacterOutline` |
| Pixel filter | Saved, but `_apply_pixel_filter()` is still a no-op |
| Reset | Restores the defaults and saves |

Values are stored in `user://settings.cfg`, saved after a short debounce and
when the panel closes. There is no key-rebinding UI. The pixel-filter gap is
[NP-026](known-problems.md#np-026-pixel-filter-setting-is-a-no-op).

### Quit behaviour

| State | What happens |
| --- | --- |
| Not in a run | `SaveManager.save_game(1)`, unpause, change to main menu |
| In a run | Show the loss warning; hide the normal buttons; save nothing |
| Warning → **Go Back** | Restore buttons |
| Warning → **Quit** | `RunManager.abandon_run()`, unpause, change to main menu, **no save** |

`abandon_run()` resets the run like `end_run()` but does not save, does not count a
cleared boss and does not reload the scene. The warning (`QuitWarning`) sits above the
normal pause content, so it hides the three buttons' drawing (`self_modulate`), disables
them and removes them from the focus chain instead of hiding their container. It always
focuses **Go Back** when it opens, every direction has an explicit focus neighbor inside
the two warning buttons, and picking up a controller while it is open moves focus back
into the warning, so its buttons work with either device. The old commented-out check in
`_on_quit_button_pressed()` is kept as it was
([NP-004](known-problems.md#np-004-quit-to-menu-during-a-run-leaves-runmanager-active), fixed 2026-12-02).

The main menu is loaded by a path string rather than an exported
`PackedScene`. A static reference would create
`pause_menu → main_menu → game_manager → player → game_ui → pause_menu`, which
Godot cannot resolve (it reports `Parse Error: Busy`). See
[Conventions](conventions.md#avoid-static-scene-dependency-cycles).

### UI states and Esc (the back stack)

Since 2026-12-10 the in-game UI is a back stack at most three screens deep, owned by
`GameUI`:

1. Gameplay.
2. One panel (inventory, chest reward, wares shop, ring shop, weapon rack) **or** the pause
   menu. Never both, and never two panels: every `show_*` and `open_pause()` refuses while
   something is open.
3. A pause sub-screen: settings or the quit warning.

Rules:

- **Esc / B / Start always go back one screen** through `GameUI.back()`. Only when nothing is
  open does Esc or Start open the pause menu (B does nothing at gameplay). Esc is mapped to
  both `ui_cancel` and `pause`, and `GameUI._input` handles it once. Panels do not handle Esc
  themselves.
- **Pause and HUD are set, never flipped.** `GameUI._apply()` runs after every change: the
  tree is paused while a panel or the pause menu is open, and the HUD hides only under the
  pause menu (panels keep it visible). The loading screen owns the pause while it loads.
- **Panels draw above the HUD.** The modal instances in `game_ui.tscn` use `z_index = 1000`,
  because the HUD's health bone and crosshair use z-indexes 500 and 600 and would otherwise
  show through an open panel.
- **No UI while loading or fading.** Esc, B, Start and Tab are ignored while
  `LoadingScreen.is_loading()` or `TransitionScreen.is_fading()`. Before, Esc during the
  game-start load opened the pause menu under the loading screen and unpaused the load.

A diagram of the old and new states is on the "Game UI states and the Esc key" page
(claude.ai artifact, 2026-12-10). The archived anchor remains at
[NP-005](known-problems.md#np-005-pause-and-inventory-overlays-can-desynchronise).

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
`InteractComponent` with a 1 m sphere.

The hub instance sets `stock_every_item = true`, so it builds a `ShopStock` from
every registered item, using `Resources/Shop/hub_stock.tres` prices where an item
is listed and `default_price` (5) otherwise. It does not use only the entries in
`hub_stock.tres`. The wares shopkeeper itself is behind a `DebugOnly` child in
`hub.tscn`, so it is hidden and disabled unless the debug console is open. The
ring shop and weapon rack are normal hub props. Interacting plays the wave
animation and opens the shop panel when stock exists. If stock is empty or
unassigned, it falls back to a random dialogue line and the five-second typewriter
box. The prompt is `Browse wares` when stock exists and `Talk to Mr. Bones`
otherwise.

## Shop panel

`ShopPanel` is a hidden modal under `GameUI`. It reads the shopkeeper's
`ShopStock.entries`, shows item prices and stock, previews item stat changes, and
updates its cash label from `Player.get_cash()` / `cash_changed`. A purchase
checks cash and inventory capacity, spends cash, acquires the item, decrements
finite stock, saves, and refreshes the panel. Failed acquisition refunds cash.
`-1` stock means unlimited. The hub shop is functional; the run generator does
not currently produce a `SHOP` room.

The hub also has a ring shop (`RingShopPanel`) and a weapon rack
(`WeaponRackPanel`). The ring shop buys and upgrades the five rings in
`Resources/Rings/`, and equips them in five slots. The weapon rack unlocks
weapons for later use. It uses the chest's `RewardCard`s, three per page, with
`<`/`>` buttons (and the inventory's shoulder/bracket actions) paging through
the rack; each card has an **EQUIPPED**, **EQUIP**, or **UNLOCK: N CASH** line,
and a **Put away** button empties the main hand. The rack cards switch to a dark
card and light text to match its dark panel, while chest cards stay light with
dark text. All three hub panels save their changes. See
[NP-025](known-problems.md#np-025-there-is-no-run-shop-room-or-selling). The
item shop still creates stock items without per-instance rolls; see
[NP-059](known-problems.md#np-059-the-shop-does-not-roll-item-stats).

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
the highest priority and, among equal priorities, the nearest target. Pickups
use priority 20, chests 10, and NPCs 0. It reads each target's prompt and data
each frame and updates the contextual prompt when the selected target changes.
Leaving an area removes only that target; it does not automatically hide an
unrelated dialogue box.

On `E`:

- with a target: clear the selected target, call `target.interact()`, then
  refresh candidates;
- without a target: do nothing.

Limitations:

- overlapping interactables are resolved by priority and distance, not a
  dedicated target-selection UI;
- prompt visibility depends on the current target's prompt being non-empty;
- there is no mouse aim indicator. See
  [NP-051](known-problems.md#np-051-there-is-no-mouse-aim-indicator);
- `E` also kills enemies when the debug console is visible.

`InteractComponent.interact()` calls `on_interact()` on its parent if that method
exists. `ItemPickup`, `LootChest`, `Shopkeeper`, `RingShop`, and `WeaponRack`
implement it.

### Pickup flow

`ItemPickup`:

1. On ready, creates an `InventoryItem` through `ItemFactory.create(item_data)`
   if it was not already given one, and instantiates the model
   (`model_scene` or `item_data.model`).
2. On interact, finds the first `player` and calls `player.acquire_item()`.
3. With the backpack disabled, the item equips directly or replaces the item in
   its slot; the replaced item is dropped as a pickup.
4. On success, marks itself taken and frees itself.

If the item cannot be equipped, `acquire_item()` returns a reason and the pickup
stays in the world. The reason is written to `DebugUI`; there is no on-screen
message. See
[NP-032](known-problems.md#np-032-inventory-failure-feedback-is-hidden).

---

## Debug console

`DebugUI` is an autoload `CanvasLayer` with a `RichTextLabel`. It starts
`visible = false`.

- Toggle action: `toggle_console`, bound to physical keycode 48, which is the
  **`0`** key (not the section key), and to gamepad button 4. Since 2026-12-10
  opening takes a **3 second hold** (`OPEN_HOLD_TIME`, counted in `_process`);
  one press closes it, and the key has to be let go before a new hold counts.
- It works in exported builds too (`enabled := true`; it was limited to debug builds
  with `OS.is_debug_build()` from 2026-12-07 to 2026-12-11). Set `enabled` false
  to strip it from a build.
- Each message is stored with an expiry 5 seconds in the future.
- The queue is trimmed when it exceeds 30 messages before appending, so it can
  hold 31 entries.
- The cleanup loop removes expired messages and appends new text.
- There are no console commands; it is a log display.

While it is visible, these keys are active:

| Key | Action |
| --- | --- |
| `E` | Kills every loaded enemy (`Enemy._physics_process`) |
| `R` | Kills the player |
| `C` | Grants 9999 cash |
| `P` | Deletes save slot 1 and reloads the scene |
| `N` | Skips the current room and enters a random open door |
| `L` | Opens the debug room picker; `Floor +1`/`-1` changes the floor |
| `+` / `-` | Zooms the camera 10% closer/further, between 5 and 120 m |
| `,` / `.` | Changes `PixelateEffect.pixel_size` by one, 1–32 |

`L` opens `DebugRoomPicker`, which lists every room in the pool with a rendered
preview and loads a chosen room without moving depth/floor. Its `Floor +1`/`-1`
buttons change the floor, which is how to reach the floor-5 big boss.

With a treasure chest's reward panel open, `R` rerolls its offers from the room's
loot table and redraws the cards (`RewardUI.reroll()` → `LootChest.reroll()`).
This only works while the debug console is visible. The game is paused by the
modal, so `R` cannot also trigger the player's reset key. A chest with no source
room, such as one filled by hand, rerolls the stat rolls of its current offers
instead.

`DebugUI` runs with `PROCESS_MODE_ALWAYS`, so the console can still be toggled and
its keys used while the tree is paused (the chest panel, inventory, or pause
menu).

`+`/`-` move the player's camera along its view line and print the new distance
and `follow_offset`; the change is not saved. `,`/`.` change the pixelation
size and print it; copy a value you like into the `PhantomCamera3D`'s
`follow_offset` in `skellington.tscn` (36 m, `(16, 28, 16)`, by default) or
`Resources/Rendering/pixelate_compositor.tres` (2 by default).

Because `E` is also `interact`, pressing it near a pickup, chest, or shopkeeper
performs the normal interaction too, and with the console open it also kills
enemies. The console starts hidden, but the cheats are compiled into normal
builds. See [NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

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
| Attack | Left mouse button | `B` / Circle, or RB / R1 | Player idle/move states |
| Dash | `Space` | `A` / Cross | Player move state |
| Interact | `E` | `X` / Square | `Player._unhandled_input`, `PlayerInteractComponent` |
| Pause | `Esc` | Start / Options | `GameUI._input` |
| Close/cancel (back one screen) | `Esc` | `B` / Circle | `GameUI.back()` |
| Inventory | `Tab`, `I` | `Y` / Triangle | `GameUI._input` |
| Inventory body part | `[`, `]` | LB / RB or L1 / R1 | `InventoryPanel._unhandled_input` |
| Inventory rotation | Right-drag | Right stick | `InventoryModelPreview._process` |
| Inventory drop | Drop button | `A` / Cross | `InventoryPanel._unhandled_input` |
| Debug console | `0` (physical 48) | Back / Select | `DebugUI._input` |
| Reset / kill player | `R` (debug visible) | — | `Player._unhandled_input` |

Dropped items (`ItemPickup`) take two presses: the first shows a small `Inspect: "Name"` prompt and
inspects the item (`is_inspected`), which turns the prompt into the full pickup view with the item
and its comparison; the next press picks it up. Every dropped item works so, the player's own drops
too, and it folds back to the small prompt when the player walks away (`on_interaction_lost()`).

The interaction prompt shows `InteractButton.png` for the keyboard and the
mapped face-button glyph for a controller. The controller crosshair uses
`Assets/2D/UI/ControllerIcons/crosshair.png`, sits in the right-stick aim
direction, and is capped at `HUD.controller_crosshair_distance` metres. It hides
while the right stick is inside its aiming deadzone.

There is no rebinding UI. Both Settings buttons open a working panel for audio,
fullscreen, vsync, render scale, and outlines; the pixel filter is still inert.
Audio has Master, Music and SFX, and under SFX one slider per sound group
(Player, Enemies, UI, Ambient; `<Group>VolumeScroll`, found by name, see
[Audio](audio.md#buses-and-settings)). Reset and Close share the bottom row.
See [NP-026](known-problems.md#np-026-pixel-filter-setting-is-a-no-op).

---

## Known UI limitations

- There is no backpack UI. Non-equippable pickups are rejected, and replacing an
  equipped item drops the old one; there is no spare-item storage.
- Inventory and pickup errors are only visible in the hidden debug console.
- The stat sheet has no rows for defence, crit multiplier, i-frames, life steal,
  stance, windup, or recovery.
- The tooltip accepts comparison context but ignores its `delta`; comparisons
  rely on the separate equipped tooltip in `ItemComparisonView`.
- The health bar has no width cap and can overflow at high max health.
- The shop and ring shop work, but the run generator has no `SHOP` room and
  there is no selling.
- The interaction system remembers only one target and gives no mouse aim
  indicator.
- The debug console ships with cheats and a non-obvious key.
- There is no key rebinding or accessibility menu.
- Controller glyphs cover face buttons, shoulders, and the two 2D stick movement
  markers; controls without supplied art use text.
- The legacy `inventory_panel.tscn` and `slot_widget.tscn` are still in the
  repository but unused.

The complete register is in [Known problems](known-problems.md).

*China #1*
