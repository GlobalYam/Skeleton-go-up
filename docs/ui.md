# UI & interaction

Four UI scenes, three UI scripts, two interaction components, and one debug
overlay. About 200 lines of script in total.

| Scene | Script | Class | Group |
| --- | --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `main_menu.gd` | *(none)* | — |
| `Scenes/UI/pause_menu.tscn` | `pause_menu.gd` | `PauseMenu` | `pause_menu` |
| `Scenes/UI/game_ui.tscn` | `game_ui.gd` | `GameUI` | `game_ui` |
| `Scenes/Utility/debug_ui.tscn` | `debug_ui.gd` | *(autoload `DebugUI`)* | — |
| `Scenes/Components/interact_component.tscn` | `interact_component.gd` | `InteractComponent` | — |
| `Scenes/Components/player_interact_component.tscn` | `player_interact_component.gd` | `PlayerInteractComponent` | — |

---

## Main menu

`Scripts/UI/main_menu.gd`. A full-rect `Control` that doubles as a 3D showcase,
and the **main scene** (`run/main_scene`).

- **`Background`** (a `Node3D`) holds a `SubViewportContainer` → `SubViewport`
  (1152×648, `render_target_update_mode = 4` = *Always*) with a `Camera3D` at
  `z ≈ 7.4` inside it.
- **The `skeleton` instance and the `WorldEnvironment` are siblings of the
  `SubViewport`, not children of it.** The 3D backdrop is therefore in the same
  world the rest of the scene would use; only the camera is scoped to the
  sub-viewport. It looks correct only because the main menu contains no other
  camera. Worth knowing before you add one.
- `_ready()` creates an infinite looping tween rotating the skeleton a full `TAU`
  over 4 seconds.
- **Play Game** → `change_scene_to_packed(game)`.
- **Settings** → prints `"No Settings Yet"` to `DebugUI`. A stub.
- **Quit** → `get_tree().quit()`.

The title label is a `RichTextLabel` using `[rainbow][wave]…[/wave][/rainbow]` and
reads `Skeleton Go UP!!!!`. All three button signals are wired in the scene file.

`game` is an `@export var game: PackedScene` pointing at `game_manager.tscn`. That
is a legal static reference because the game manager sits *below* the menu in the
graph — see [Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).

---

## Pause menu

`Scripts/UI/pause_menu.gd`, `class_name PauseMenu`. A full-rect `Control` in the
**`pause_menu`** group, instanced inside `game_ui.tscn` (so it lives under the
player), with `process_mode = 3` (`PROCESS_MODE_ALWAYS`).

- It **hides itself and unpauses on `_ready`**, so the game always boots unpaused.
- `pause()` shows it and sets `get_tree().paused = true`; `resume()` does the
  inverse. `Player._unhandled_input` calls `pause()` on `Esc`.
- **`PROCESS_MODE_ALWAYS` is mandatory.** A paused SceneTree stops GUI input on
  nodes that inherit pause, so without it every button would be dead the moment
  the menu opened.
- **Resume** → `resume()`. **Settings** → `DebugUI` stub. **Quit** → save, unpause,
  then `change_scene_to_file(MAIN_MENU_SCENE)`.
- It is found via `get_tree().get_first_node_in_group("pause_menu")`, cached on
  the player in `_ready`, not by a hard node path.

`SaveManager.save_game(1)` here is the **only** place in the game that writes a
save, and it is the only place a player can lose progress: if the quit happens
mid-run it is routed through the warning panel instead, which deliberately does
not save. See
[P15](known-problems.md#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready)
for the load side, which has no UI at all.

The main menu is referenced **by path constant**, not by export:

```gdscript
## Loaded by path instead of being an @exported PackedScene on purpose.
## A static reference would create a dependency cycle:
## pause_menu -> main_menu -> game_manager -> player -> game_ui -> pause_menu
## Godot cannot resolve cyclic resource dependencies and fails with "Parse Error: Busy".
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"
```

That cycle really happened and broke the whole project once. Read the comment
before changing it.

### The quit warning

```gdscript
@onready var quit_warning: Panel = $HBoxContainer/VBoxContainer/QuitWarning
@onready var button_container: VBoxContainer = $HBoxContainer/VBoxContainer/ButtonContainer
@onready var pause_menu: Control = $"."

func _ready() -> void:
    pause_menu.hide()
    quit_warning.hide()
    button_container.show()
    get_tree().paused = false

func _on_quit_button_pressed() -> void:
    if RunManager.is_run_active:
        quit_warning.show()
        button_container.hide()
        return
    SaveManager.save_game(1)
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)

func _on_warning_quit_button_pressed() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

The `QuitWarning` panel in the scene is real: a `RichTextLabel` reading *"Are you
sure you want to quit? / All progress during the run will be lost!"* and two
labelled buttons, **Go Back** and **Quit**. All five signal connections are wired.

Two things are still imperfect:

- **`RunManager.is_run_active` is never reset.** It is set `true` by
  `start_new_run()` and there is no path back to `false`, so the warning fires for
  the rest of the session once a run has begun — including back in the hub if you
  ever add a way there.
- **The two quit paths behave differently.** The button-container Quit saves; the
  warning-panel Quit deliberately does not, which is correct — but it means the
  same user action has two different save semantics depending on which panel is
  showing.

See
[P29](known-problems.md#p29--the-quit-warning-works-but-the-run-is-not-discarded-cleanly).

### The pause menu *is* hidden in the scene file

Earlier documentation claimed the root `Control` had no `visible = false` and that
a frame of visible overlay existed on boot. That is now wrong in the useful
direction: `game_ui.tscn` sets `visible = false` on the **instance**:

```ini
[node name="PauseMenu" parent="." instance=ExtResource("4_6w80a")]
visible = false
layout_mode = 1
```

`pause_menu.tscn` itself still has no `visible = false` on its root, so **the scene
is only safe because of how it is instanced.** If you ever instance it directly,
restore `visible = false` on the root alongside the existing `_ready()` hide. See
[P44](known-problems.md#p44--pause_menutscn-relies-on-its-instancer-to-start-hidden).

---

## GameUI — the player HUD

`Scripts/UI/game_ui.gd`, `class_name GameUI`. A full-rect `Control` in the
**`game_ui`** group, instanced as a child of the player.

- **`InteractIcon`** (`MarginContainer` → `CenterContainer` → `TextureRect`
  showing `Assets/2D/UI/InteractButton.png`) with `show_interact_icon()` /
  `hide_interact_icon()`.
- **`DialogueBox`** (`VBoxContainer` → `TopMargin` → `HBoxContainer` →
  `RichTextLabel` styled with `dialogue_box_style.tres`) with
  `show_dialogue_box()` / `hide_dialogue_box()`.
- **`dialogue_label_text(text)`** types the text out with a tween driving
  `visible_ratio` from `0.0` to `1.0` over `text.length() * duration_per_character`.
  `duration_per_character` defaults to `0.03` and is overridden to `0.02` in the
  scene.
- **`PauseMenu`** is instanced here.
- `hide_all()` clears icon and dialogue box together.

Both the icon and the dialogue box are hidden on `_ready`. The pause menu
instance is also `visible = false` in the scene.

The `DialogueLabel` in the scene still carries placeholder text
(`MEow` / `mfoemf` / `mfoemf`) which is overwritten at runtime but **is** visible
for one frame before the first interaction.

This is the natural home for a future inventory or stat HUD. `PlayerStats`
declares a `stats_changed` signal that is still never emitted — emitting it at the
end of `update_equipment_bonuses()` would cover both equipment changes and
`base_*` upgrades. See
[P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

---

## The interaction system

Two cooperating `Area3D` components, both with a `SphereShape3D` of radius 1.5.

### InteractComponent — on the interactable

```gdscript
class_name InteractComponent
extends Area3D

func interact():
    var parent : Node3D = get_parent()
    parent.on_interact()
```

That is the entire contract: **an interactable is any node whose child
`InteractComponent` has a parent implementing `on_interact()`.** This is a
duck-typed contract with no `has_method` guard, so a missing `on_interact()` throws
at the moment of interaction rather than failing to register — loudly, but late.
See [Conventions → Duck-typed contracts](conventions.md#duck-typed-contracts-fail-silently).

The component has **no `area_entered` / `area_exited` handlers of its own**. It is
a purely passive trigger; all detection happens player-side.

(This file used to declare `var parent = Node3D` — assigning the *class* to the
variable — and fill it in `_ready`. Fixed in `e123347`; the parent is now resolved
into a local.)

### PlayerInteractComponent — on the player

`Scripts/Components/player_interact_component.gd`, instanced as
`%PlayerInteractComponent` (unique name in owner). Its `area_entered` /
`area_exited` signals **are** wired in `player_interact_component.tscn`.

```gdscript
var current_interactable : Area3D
@onready var game_ui: GameUI = $"../GameUI"

func _on_area_entered(area: Area3D) -> void:
    print("Area entered:" + str(area))
    if area is InteractComponent:
        current_interactable = area
        game_ui.show_interact_icon()
        print("Current Interactable: " + str(current_interactable))

func _on_area_exited(area: Area3D) -> void:
    current_interactable = null
    game_ui.hide_all()

func interact() -> void:
    if current_interactable != null:
        game_ui.hide_interact_icon()
        current_interactable.interact()
        current_interactable = null
```

Three limitations:

- **Detection is entirely player-side**, so an interactable is only ever noticed
  by whichever player is overlapping it. Relevant if a room ever wrongly contains
  a second player — and `devroom.tscn` does contain its own copy of the player.
- **`_on_area_entered` overwrites** `current_interactable` unconditionally when a
  second interactable enters, so the last one in wins with no stack. **This is
  now a live bug**, not latent: `Scenes/Characters/NPC/Shopkeeper.tscn` has an empty
  `ItemPickup` child with its own `InteractComponent`, so a player at the counter has
  two interactables in range and may track the inert one instead of the shopkeeper.
  See [P66](known-problems.md#p66--an-empty-itempickup-is-parented-to-the-shopkeeper).
- **`interact()` no longer clears `current_interactable`** — the assignment is
  commented out — so one interactable can be triggered repeatedly and the prompt
  does not return. See
  [P65](known-problems.md#p65--current_interactable-is-never-cleared-after-an-interaction).

`_ready()` and `_process()` are both empty stubs left in the file.

### The physics layers are now correct

Both components were previously on layer 1 (`World`) with mask 1, and detection
worked only because of that coincidence. They are now on the reserved
`Interactable` layer:

| Node | `collision_layer` | `collision_mask` |
| --- | --- | --- |
| `InteractComponent` | **16** (`Interactable`) | 0 |
| `PlayerInteractComponent` | 0 | **16** (`Interactable`) |

**Verified** by instantiating both: `player sees layer16? true`. This is the correct
arrangement — the `Interactable` layer now means something, and setting a future pickup
to `Loot` (32) instead will require widening the mask again, deliberately.

Note this is the `Area3D` mask, entirely separate from the player's
`CharacterBody3D.collision_mask = 125`. Changing the body mask does nothing for
`area_entered`.

### The interact contract is now silent

```gdscript
func interact():
    var parent : Node3D = get_parent()
    if parent.has_method("on_interact"):    # <- added in the working tree
        parent.on_interact()
```

**This is a regression.** An interactable whose parent is missing `on_interact()` now
does nothing at all, with no error — strictly worse than the throw it replaced, and the
exact failure mode the save bridge hit three times. See
[P64](known-problems.md#p64--the-has_method-guard-makes-the-interact-contract-silent).

### Two debug `print()` calls

`_on_area_entered` does `print("Area entered:" + str(area))` and
`print("Current Interactable: " + str(...))`. These go to the engine log, not to
`DebugUI`, so they print on **every** area entry, forever. Use `DebugUI.print()`
or delete them.

---

## The shopkeeper

`Scripts/Characters/NPC/shopkeeper.gd`, `class_name Shopkeeper`, `extends
CharacterBody3D`. The only current interactable.

```gdscript
@onready var animation_player: AnimationPlayer = $skeleton/AnimationPlayer

var game_ui: GameUI
var dialogue_options: Array = [ ...six placeholder lines... ]

func _ready() -> void:
    game_ui = get_tree().get_first_node_in_group("game_ui")

func on_interact() -> void:
    if game_ui != null:
        animation_player.play("skeleton-skeleton|taunt")
        game_ui.dialogue_label_text(dialogue_options.pick_random())
        game_ui.show_dialogue_box()
```

`Shopkeeper.tscn` carries the `InteractComponent` whose parent supplies
`on_interact()`, at `collision_layer = 8` (NPC) and `collision_mask = 3`.

**It now also carries an `ItemPickup` child** — a `Node3D` with its own `Model`,
`InteractComponent` and `CollisionShape3D`, but with **`item` unset**. It is inert, and
it puts a second `InteractComponent` in the player's range at the counter, which the
unconditional `_on_area_entered` may then track instead of the shopkeeper. See
[P66](known-problems.md#p66--an-empty-itempickup-is-parented-to-the-shopkeeper).

All six dialogue lines are placeholder. The shop is a `RoomType.SHOP` (3) with no
room behind it.

Note the animation name `"skeleton-skeleton|taunt"` is a path into the imported
`Skeleton2/skeleton.fbx` skeleton — if that import preset changes, the string
breaks silently and the NPC stops taunting.

---

## Debug console

`Scripts/Utility/debug_ui.gd`, a `CanvasLayer` registered as the `DebugUI`
autoload. The file's own header comment notes it came from an AI assistant and is
unrelated to the game.

```gdscript
@export var log_duration: float = 5.0 # How long a message stays on screen

var _log_queue: Array[Dictionary] = []
var _timer_active: bool = false

@onready var debug_print_label: RichTextLabel = $DebugPrintLabel

func _input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_console"):
        toggle_visibility()

func toggle_visibility() -> void:
    visible = !visible
```

`DebugUI.print(text)` computes an expiry of
`Time.get_ticks_msec() + log_duration * 1000`, appends `{text, expires_at}`,
rebuilds the `RichTextLabel`, and starts a cleanup coroutine that awaits
`create_timer()` until each entry expires.

- **It is a toggle, not a permanent fixture.** The `` ` `` / `~` key flips the
  whole `CanvasLayer`'s `visible` property.
- **It starts visible.** `debug_ui.tscn` never sets `visible = false`, so on a
  fresh boot the log is on screen and `` ` `` hides it. That starting state matters
  more than aesthetics: `DebugUI.visible` is the guard on two debug behaviours
  that ship in a normal build, and both are live from the first frame. Hiding the
  log does not disable them.
  - `E` adds `+5` to `base_max_health`, permanently — see
    [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).
  - `E` kills every enemy in the room, with no range check — see
    [P19](known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die).
- The input action is bound to `physical_keycode: 167` (`KEY_QUOTELEFT`), which
  Godot reports as `"Section"` on a US layout. It is the tilde / backtick key.
- The queue cap is `if _log_queue.size() > 30: remove_at(0)`, checked **before** the
  append, so it peaks at 31 lines.
- `_timer_active` prevents starting a second cleanup loop; it is reset to `false`
  when the queue drains.
- **The label anchors to the bottom-right** of the viewport and is otherwise
  unstyled — it has no background and no font size override.

Systems that log to it: enemy initialization, enemy state-machine setup and every
state transition, room initialization (`BaseRoom` logs its own node name), door
depth changes, player attack spawns, hit detection, the inventory's failed
equipments, the player's stat mutation, and the Settings stubs.

---

## What is not built yet

There is **no UI at all** for:

- **Inventory or equipment.** No grid, no tooltip, no equip/unequip button. This
  is the biggest UI gap — see
  [the inventory guide](item-drops-and-inventory-ui.md#part-6--the-inventory-ui--⬜-todo).
- **Stats.** No health bar, no numbers, despite `PlayerStats` existing and
  `GameUI` being the obvious host. `PlayerStats.stats_changed` is declared and
  never emitted — emit it and this becomes easy. Note that even with a signal,
  `HealthComponent` is not connected to `PlayerStats`, so there is nothing to
  display. See [Combat](combat.md).
- **Save/load.** The only real call site is the pause menu's Quit button, and the
  player force-loads slot 1 on spawn. There is one slot by design and no picker.
  See [Save & stats → One slot](save-and-stats.md#one-slot-by-design).
- **Settings.** Both menus print `"No Settings Yet"`.
- **Run progress.** No depth counter, no map, no minimap.
- **Damage feedback.** `HealthComponent.take_damage` prints to the debug log and
  does nothing visible — no flash, no knockback, no floating number.
- **A win screen.** There is no win condition to trigger one — see
  [P20](known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).