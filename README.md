# NumbersGoUp

A 3D Godot prototype: player movement, enemy AI, NPC interaction, a procedural
room-generation run flow, and a menu shell around it all.

The app boots into a **main menu**, which launches a **`GameManager` world** that
hosts a *hub* arena and swaps procedurally chosen rooms underneath a
`LevelContainer`, with the player owned by the manager rather than by individual
rooms. A hub door starts a branching, dungeon-style run that descends through
combat / treasure / elite rooms toward a boss.

The actual "numbers go up" gameplay — combat that kills things, loot, equipment
stat bonuses, health, death, and a win condition — **is not implemented yet**.
What exists is the framework those systems will plug into. The equipment layer is
the closest: equipping a sword really does raise `PlayerStats.total_attack` from
`1.0` to `11.0`, but nothing can pick the sword up, nothing saves it, and there is
no screen to show it. See [Finishing the inventory system](docs/inventory.md).

> **Current state: the enemy has been removed from the run.** The AI was rewritten
> in `9bb0f8a` to use `NavigationAgent3D` pathing; `5659325` then took the `Slime`
> out of `01_combat_room` and `01bbb2b` took it out of the hub. **Every room now
> clears the instant you enter it**, because there is nothing in it. `devroom.tscn`
> is the only scene that still holds an enemy, and the only one with a navigation
> mesh. Separately, the Slime scene is a **grey box placeholder** — the model, its
> collision shape and all animation are gone. See
> [Enemies](docs/enemies.md) and
> [Known problems](docs/known-problems.md).

> ### Naming: three different names are in play
>
> | Where | Name |
> | --- | --- |
> | GitHub remote | `AverageKasper/skeleton-go-up` |
> | Folder / `config/name` | `numbers-go-up` / `NumbersGoUp` |
> | In-game title (`main_menu.tscn`, `pause_menu.tscn`) | `Skeleton Go UP!!!!` |
>
> `config/name` is baked into every `user://` save path, so changing it orphans
> existing saves. Pick one set of names before shipping.

---

## Quick start

1. Install **Godot 4.7+** (standard build; no C#). Developed against 4.7.2.
2. **Import** → select `project.godot`.
3. Let the import finish (the first import compiles the addons; it takes a minute).
4. Press **F5**. The main menu appears — click **Play Game**.

Do not commit `.godot/` — it is already gitignored. If the editor starts
complaining about missing resources, delete `.godot/` and re-import.

Before pushing anything, run the load checks in
[Verifying the project](docs/getting-started.md#verifying-the-project-still-loads).
They exit `0`, but several serious bugs live on the input path or in gameplay
state and will not be caught — including one that adds `+5` max health every time
you press `E`, one that makes the backpack's capacity unenforced, and one that
logs an error every physics frame whenever an enemy is on screen.

---

## Documentation

Full documentation lives in [`docs/`](docs/README.md). Start there.

| Document | What it covers |
| --- | --- |
| [`docs/getting-started.md`](docs/getting-started.md) | Install, controls, physics layers, verifying the project, editor plugins |
| [`docs/architecture.md`](docs/architecture.md) | Scene flow, `GameManager` world, run & room generation, autoloads, asset layout |
| [`docs/player.md`](docs/player.md) | Player controller, player state machine, dash, camera, how gameplay reads stats |
| [`docs/enemies.md`](docs/enemies.md) | The `NavigationAgent3D`-based enemy AI, navigation, the placeholder Slime scene |
| [`docs/ui.md`](docs/ui.md) | Main & pause menus, HUD, interaction/dialogue, debug console |
| [`docs/save-and-stats.md`](docs/save-and-stats.md) | `SaveGame` / `PlayerStats` / `GameData`, the save bridge, the one save slot, the version gate, adding a stat |
| [`docs/inventory.md`](docs/inventory.md) | **`ItemData` / `EquipmentData` / `EquipmentSlot` / `InventoryManager` — what works, what is broken, and the ordered plan to finish it** |
| [`docs/conventions.md`](docs/conventions.md) | Scene dependency cycles, pausing, duck typing, renaming shared properties, path casing |
| [`docs/known-problems.md`](docs/known-problems.md) | The full register of what is broken, what regressed, and what was fixed |

---

## Three things to know about saving

**There is one save slot.** `user://save_slot_1.tres`, hardcoded in both
`Player._ready()` (which loads it) and the pause menu's Quit button (which writes
it). Multiple saves are not implemented and are not planned right now. That is a
deliberate choice, not an oversight: the path template already takes a slot
index, and `save_game()` already snapshots into a fresh `SaveGame` so slots cannot
alias, so adding a picker later is a matter of adding a caller. There is also no
"new game" choice — every session loads before you touch an input.

**A version mismatch destroys the save.** `SaveGame.CURRENT_VERSION` is `4`. It
is written to the file (the `@export` default is deliberately a different value,
because Godot omits default-valued properties from `.tres` output) and checked
before anything is applied. On a mismatch the load is refused with a warning, the
player carries on on the scene's default stats, and **the next save overwrites the
file**. There is no migration path, so treat a version bump as a
content-incompatibility event rather than a routine field change.

**Stats round-trip.** `Player.populate_save_data()` copies the ten `base_*` fields
into the save object field by field; `load_from_save_data()` `duplicate()`s
rather than aliasing, then recomputes equipment bonuses. `GameManager` does the
same for `play_time` and the enemy-kill counters. What is *not* saved: equipment,
run progress, and `current_health`.

Details in [Save & stats](docs/save-and-stats.md).

---

## The debug console is a toggle

The debug log is **not always on screen**. `DebugUI` is a `CanvasLayer` and the
`` ` `` / `~` key flips its visibility:

```gdscript
func _input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_console"):
        toggle_visibility()
```

It **starts visible**, so on a fresh boot the log is on and `` ` `` hides it. That
starting state matters: `DebugUI.visible` is the guard on two debug behaviours
that ship in a normal build, and it evaluates to `true` on the first frame. Hiding
the log does not disable them.

- `E` permanently adds `+5` to `base_max_health` and writes it to the save file.
- `E` kills every enemy in the room, with no range check.

Both need the code deleted, not the console hidden. See
[UI → Debug console](docs/ui.md#debug-console) and
[P14](docs/known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).

---

## Status at a glance

**Working:** main menu with an animated 3D backdrop; pause menu, including a
working mid-run quit warning; WASD player controller with model rotation and
gravity; player Idle↔Move↔Dash state machine; isometric `PhantomCamera3D` follow
camera; interact prompt and typewriter dialogue with the shopkeeper; the
`DebugUI` log with its `` ` `` toggle; the procedural run flow (depth tracking,
weighted room selection, doors); the `GameManager` world with signal-driven room
swapping; the `PlayerStats` stat resource with a three-layer base/bonus/total
model; **equipment bonuses that actually reach the stat block**; a `SaveGame`
resource with a **working bridge** for both player and game-manager data, a
**version gate**, and a **fresh snapshot per save**; the `SaveManager` /
`SettingsManager` autoloads.

**Not working, in rough order of how badly it hurts:**

| Problem | One-line summary |
| --- | --- |
| [`add_item()` appends past the backpack](docs/known-problems.md#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing) | `storage.append()` ignores the padded slots, so `max_storage_slots` is unenforced |
| [Nothing can kill anything](docs/known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left) | No health, no damage, no death — and no room contains an enemy any more |
| [Equipment is not saved](docs/known-problems.md#p17--equipment-is-not-saved) | `PlayerStats.inventory` is the only carrier on the save path and nothing writes it |
| [`E` permanently raises max health](docs/known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler) | The `DebugUI.visible` guard does not gate it, and the pause menu saves |
| [`EnemyCombat` throws every physics frame](docs/known-problems.md#p38--enemycombat-throws-every-physics-frame-degenerate-look_at) | `look_at()` is called with the agent's own position; only visible in `devroom` |
| [The dash never changes speed](docs/known-problems.md#p5--the-dash-writes-to-a-read-only-getter) | It writes to a getter-only property, which is silently ignored |
| [No win condition](docs/known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever) | The boss room repeats forever, so `runs_beaten` can never be incremented |

The complete register — including resolved items and regressions — is in
[`docs/known-problems.md`](docs/known-problems.md).

---

## Repository state

- Branch **`Inventory`**, HEAD `01bbb2b` ("Implement versioned game save snapshots").
- The two commits before HEAD, `5659325` and `01bbb2b`, closed a large batch of
  documented problems: the save bridge, the version gate, the per-save snapshot,
  the equipment-to-stats wiring, room enemy counting, and the missing `Enemy.speed`.
  Two of them also changed the shape of the run: **no room has an enemy any more**,
  and there is now **one save slot** with a version gate that erases saves on a
  bump.
- `docs/fixing-saving.md` and `docs/equipment-bonuses.md` were **deleted** in this
  pass, because the work they described is done. Their content lives on in
  [Save & stats](docs/save-and-stats.md) and
  [Finishing the inventory](docs/inventory.md) as descriptions of what the code
  does rather than as recipes for changing it.
- The **enemy AI rewrite** in `9bb0f8a` deleted seven enemy scripts, added five,
  and removed the entire ability system. See
  [Resolved problems](docs/known-problems.md#resolved-problems).