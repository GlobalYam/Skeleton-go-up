# UI & interaction

Four scenes and four scripts, about 120 lines total.

| Scene | Script | Class | Group |
| --- | --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `main_menu.gd` | *(none)* | — |
| `Scenes/UI/pause_menu.tscn` | `pause_menu.gd` | `PauseMenu` | `pause_menu` |
| `Scenes/UI/game_ui.tscn` | `game_ui.gd` | `GameUI` | `game_ui` |
| `Scenes/Components/*.tscn` | `interact_component.gd`, `player_interact_component.gd` | `InteractComponent`, `PlayerInteractComponent` | — |

## Main menu

`Scripts/UI/main_menu.gd`. A full-rect `Control` that doubles as a 3D showcase.

- **`Background`** (a `Node3D`) holds a `SubViewportContainer` → `SubViewport`
  (1152×648, `render_target_update_mode = 4` = *Always*) with a `Camera3D` at
  `y ≈ 7.4` inside it.
- **The `skeleton` instance and the `WorldEnvironment` are siblings of the
  `SubViewport`, not children of it.** The 3D backdrop is therefore in the same
  world the rest of the scene would use; only the camera is scoped to the
  sub-viewport. It looks correct only because the main menu contains no other
  camera.
- `_ready()` creates an infinite looping tween rotating the skeleton a full `TAU`
  over 4 seconds.
- **Play Game** → `change_scene_to_packed(game)`.
- **Settings** → prints `"No Settings Yet"` to `DebugUI`. A stub.
- **Quit** → `get_tree().quit()`.

The title label is a `RichTextLabel` using `[rainbow][wave]…[/wave][/rainbow]`
and reads `Skeleton Go UP!!!!`. Button signals are wired in the scene file to
`_on_play_button_pressed`, `_on_settings_button_pressed`, `_on_quit_button_pressed`.

`game` is an `@export var game: PackedScene` pointing at `game_manager.tscn`.
That is a legal static reference because the game manager sits *below* the menu in
the graph — see [Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).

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

Implemented in `4a71fd0`. Quitting mid-run no longer silently discards the run:

```gdscript
@onready var quit_warning: Panel = $HBoxContainer/VBoxContainer/QuitWarning
@onready var button_container: VBoxContainer = $HBoxContainer/VBoxContainer/ButtonContainer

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

func _on_warning_return_button_pressed() -> void:
    button_container.show()
    quit_warning.hide()

func _on_warning_quit_button_pressed() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

The `QuitWarning` panel in the scene is real: a `RichTextLabel` reading *"Are you
sure you want to quit? / All progress during the run will be lost!"* and two
labelled buttons, **Go Back** and **Quit**. All five signal connections are wired.

Two things are still imperfect:

- **`RunManager.is_run_active` is never reset.** It is set `true` by
  `start_new_run()` and there is no path back to `false`, so the warning fires
  for the rest of the session once a run has begun.
- **The two quit paths behave differently.** The button-container Quit saves; the
  warning-panel Quit deliberately does not, which is correct — but it means the
  same user action has two different save semantics depending on which panel is
  showing.

See
[P29](known-problems.md#p29--the-quit-warning-works-but-the-run-is-not-discarded-cleanly).

The pause menu root still has **no `visible = false`** in the scene file. It is
harmless because `_ready()` hides it, but a frame exists where the overlay is
visible on boot — see
[P44](known-problems.md#p44--pause_menutscn-still-has-no-visible--false).

## GameUI — the player HUD

`Scripts/UI/game_ui.gd`, `class_name GameUI`. A full-rect `Control` in the
**`game_ui`** group, instanced as a child of the player.

- **`InteractIcon`** (`MarginContainer` → `CenterContainer` → `TextureRect`
  showing `Assets/2D/UI/InteractButton.png`) with `show_interact_icon()` /
  `hide_interact_icon()`.
- **`DialogueBox`** (`VBoxContainer` → `HBoxContainer` → `RichTextLabel`) with
  `show_dialogue_box()` / `hide_dialogue_box()`.
- **`dialogue_label_text(text)`** types the text out with a tween driving
  `visible_ratio` from `0.0` to `1.0` over `text.length() * duration_per_character`
  (`duration_per_character` defaults to 0.03 and is overridden to 0.02 in the
  scene).
- **`PauseMenu`** is instanced here.

Both the icon and the dialogue box are hidden on `_ready`. `hide_all()` clears
both at once.

This is the natural home for a future inventory or stat HUD. `PlayerStats`
declares a `stats_changed` signal that is still never emitted — emitting it at the
end of `update_equipment_bonuses()` would cover both equipment changes and
`base_*` upgrades. See
[P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

## The interaction system

Two cooperating `Area3D` components, both `SphereShape3D` with radius 1.5.

### InteractComponent — on the interactable

`Scripts/Components/interact_component.gd`:

```gdscript
class_name InteractComponent
extends Area3D

func interact():
    var parent : Node3D = get_parent()
    parent.on_interact()
```

That is the entire contract: **an interactable is any node whose child
`InteractComponent` has a parent implementing `on_interact()`.** This is a
duck-typed contract with no `has_method` guard, so a missing `on_interact()`
throws at the moment of interaction rather than failing to register. See
[Conventions → Duck-typed contracts](conventions.md#duck-typed-contracts-fail-silently).

The component has **no `area_entered` / `area_exited` handlers of its own**. It
is a purely passive trigger; all detection happens player-side.

(This file used to declare `var parent = Node3D` — assigning the *class* to the
variable — and fill it in `_ready`. Fixed in `e123347`; the parent is now
resolved into a local.)

### PlayerInteractComponent — on the player

`Scripts/Components/player_interact_component.gd`, instanced as
`%PlayerInteractComponent` (unique name in owner). Its `area_entered` /
`area_exited` signals **are** wired in `player_interact_component.tscn`.

```gdscript
func _on_area_entered(area: Area3D) -> void:
    if area is InteractComponent:
        current_interactable = area
        game_ui.show_interact_icon()

func _on_area_exited(area: Area3D) -> void:
    current_interactable = null
    game_ui.hide_all()

func interact() -> void:
    if current_interactable != null:
        game_ui.hide_interact_icon()
        current_interactable.interact()
        current_interactable = null
```

Two limitations:

- **Detection is entirely player-side**, so an interactable is only ever noticed
  by whichever player is overlapping it. Relevant if a room ever wrongly contains
  a second player — and `devroom.tscn` does contain its own copy of the player.
- **`_on_area_exited` is unconditional.** It does not check whether the area that
  left is the one being tracked. With two interactables in range, walking out of
  one hides the other's prompt and drops the tracking for both. Latent today
  because the shopkeeper is the only interactable, but it will bite as soon as
  the first loot pickup is added. See
  [P34](known-problems.md#p34--playerinteractcomponent_on_area_exited-is-unconditional).

`_ready()` and `_process()` are both empty stubs left in the file, both carrying
`@warning_ignore("unused_parameter")` on `_process` since `01bbb2b`.

## The shopkeeper

`Scripts/Characters/NPC/shopkeeper.gd`, `class_name Shopkeeper`, `extends
CharacterBody3D`. The only current interactable.

```gdscript
@onready var animation_player: AnimationPlayer = $skeleton/AnimationPlayer

var game_ui: GameUI
var dialogue_options: Array = [ ...six placeholder lines... ]
```

`_ready()` grabs the `GameUI` from the `game_ui` group. `on_interact()` plays the
`skeleton-skeleton|taunt` animation **and** shows a dialogue box with one of six
random lines — "I am Mr. Bones, i will eat your bones!", the bread-bank speech,
"It's dangerous to go alone! Take this.", and so on. All placeholder.

`Shopkeeper.tscn` carries the `InteractComponent` whose parent supplies
`on_interact()`.

## Debug console

`Scripts/Utility/debug_ui.gd`, a `CanvasLayer` registered as the `DebugUI`
autoload.

```gdscript
@export var log_duration: float = 5.0
var _log_queue: Array[Dictionary] = []
var _timer_active: bool = false
```

`DebugUI.print(text)` computes an expiry of `Time.get_ticks_msec() +
log_duration * 1000`, appends `{text, expires_at}`, rebuilds the `RichTextLabel`,
and starts a cleanup coroutine that awaits `create_timer()` until each entry
expires.

- **It is a toggle, not a permanent fixture.** `toggle_console` — the
  `` ` `` / `~` key — flips the whole `CanvasLayer`'s `visible` property:

  ```gdscript
  func _input(event: InputEvent) -> void:
      if event.is_action_pressed("toggle_console"):
          toggle_visibility()
  ```

- **It starts visible.** `debug_ui.tscn` never sets `visible = false`, so on a
  fresh boot the log is on screen and `` ` `` hides it. That starting state matters
  more than aesthetics: `DebugUI.visible` is the guard on two debug behaviours
  that ship in a normal build, and both are live from the first frame. Hiding the
  log does not disable them.
  - `E` adds `+5` to `base_max_health`, permanently — see
    [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
  - `E` kills every enemy in the room, with no range check — see
    [P19](known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left).
- The input action is bound to `physical_keycode: 167` (`KEY_QUOTELEFT`), which
  Godot reports as `"Section"` on a US layout. It is the tilde / backtick key.
- The queue cap is `if _log_queue.size() > 30: remove_at(0)`, checked **before**
  the append, so it peaks at 31 lines.
- `_timer_active` prevents starting a second cleanup loop; it is reset to `false`
  when the queue drains.

Systems that log to it: enemy initialization, enemy state-machine setup and every
state transition, room initialization (`BaseRoom` logs its own node name), door
depth changes, the player's stat mutation, the `GameData`/save messages, and the
Settings stubs.

The script's own header comment notes it came from an AI assistant and is
unrelated to the game. The player controller and state machines were originally
adapted from a previous project referred to as "TOTE".

## What is not built yet

There is **no UI at all** for:

- **Inventory or equipment.** No grid, no tooltip, no equip/unequip button. This
  is the biggest UI gap — see
  [Finishing the inventory → Step 6](inventory.md#step-6--add-icons-then-the-ui).
- **Stats.** No health bar, no numbers, despite `PlayerStats` existing and
  `GameUI` being the obvious host. `PlayerStats.stats_changed` is declared and
  never emitted — emit it and this becomes easy.
- **Save/load.** The only real call site is the pause menu's Quit button, and the
  player force-loads slot 1 on spawn. There is one slot by design and no picker.
  See [Save & stats → One slot](save-and-stats.md#one-slot-by-design).
- **Settings.** Both menus print `"No Settings Yet"`.
- **Run progress.** No depth counter, no map, no minimap.
