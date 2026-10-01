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
What exists is the framework those systems will plug into.

> **Current state: the enemy is under active rework.** The AI was rewritten in
> `9bb0f8a` to use `NavigationAgent3D` pathing, and the Slime scene is currently
> a **grey box placeholder** — the model, its collision shape, and all animation
> are gone. Three blockers came with the rewrite: the enemy reads a `speed` that
> does not exist, no run room has a navigation mesh, and the state machine has no
> transition back to combat. See [Enemies](docs/enemies.md).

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
state and will not be caught — including two that make the run unfinishable, and
one that spams two script errors per physics frame as soon as you enter a room
with an enemy.

---

## Documentation

Full documentation lives in [`docs/`](docs/README.md). Start there.

| Document | What it covers |
| --- | --- |
| [`docs/getting-started.md`](docs/getting-started.md) | Install, controls, physics layers, verifying the project, editor plugins |
| [`docs/architecture.md`](docs/architecture.md) | Scene flow, `GameManager` world, run & room generation, autoloads, asset layout |
| [`docs/player.md`](docs/player.md) | Player controller, player state machine, dash, camera, how gameplay reads stats |
| [`docs/enemies.md`](docs/enemies.md) | The rewritten `NavigationAgent3D`-based enemy AI, navigation, the placeholder Slime scene |
| [`docs/ui.md`](docs/ui.md) | Main & pause menus, HUD, interaction/dialogue, debug console |
| [`docs/save-and-stats.md`](docs/save-and-stats.md) | `SaveGame` / `PlayerStats` / `GameData`, the save bridge, settings, adding a stat |
| [`docs/fixing-saving.md`](docs/fixing-saving.md) | **Step-by-step recipe for making the save system work** — restore the bridge, recompute bonuses, version gate, slot isolation, verification |
| [`docs/inventory.md`](docs/inventory.md) | `ItemData` / `EquipmentData` / `EquipmentSlot` / `InventoryManager` — **what exists, and a plan to finish it** |
| [`docs/equipment-bonuses.md`](docs/equipment-bonuses.md) | **How to wire `PlayerStats.update_equipment_bonuses()` to `InventoryManager`** — the specific missing link |
| [`docs/conventions.md`](docs/conventions.md) | Scene dependency cycles, pausing, duck typing, renaming shared properties, path casing |
| [`docs/known-problems.md`](docs/known-problems.md) | The full register of what is broken, what regressed, and what was fixed |

---

## Status at a glance

**Working:** main menu with an animated 3D backdrop; pause menu, including a
working mid-run quit warning; WASD player controller with model rotation and
gravity; player Idle↔Move state machine; isometric `PhantomCamera3D` follow
camera; interact prompt and typewriter dialogue with the shopkeeper; on-screen
debug log; the procedural run flow (depth tracking, weighted room selection,
doors); the `GameManager` world with signal-driven room swapping; the
`PlayerStats` stat resource; a `SaveGame` resource and the `SaveManager` /
`SettingsManager` autoloads.

**Not working, in rough order of how badly it hurts:**

| # | Problem | One-line summary |
| --- | --- | --- |
| P38 | [`EnemyCombat` throws twice per physics frame](docs/known-problems.md#p38--enemycombat-throws-twice-per-frame-missing-speed-and-a-degenerate-look_at) | Reads a `speed` that does not exist, and calls `look_at()` on its own position — the enemy never moves |
| P1 | [`01_combat_room` is an inescapable dead end](docs/known-problems.md#p1--01_combat_room-is-a-dead-end) | The room holds an enemy, nothing decrements the count, so no doors ever spawn |
| P2 | [Room-enemy counting races the previous room](docs/known-problems.md#p2--room-enemy-counting-counts-the-room-being-freed) | An empty room can inherit the last room's enemy count and also never spawn doors |
| P3 | [Player stats are never written to a save](docs/known-problems.md#p3--the-save-system-never-writes-player-stats) | The save bridge is commented out on both sides; a fresh install saves an empty stat block |
| P4 | [Equipment does nothing](docs/known-problems.md#p4--equipping-an-item-changes-no-stats) | `equip_item()` emits `stats_changed` and nobody recomputes the bonuses |
| P39 | [No run room has a navigation mesh](docs/known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere) | Enemies cannot path even once P38 is fixed |
| P5 | [The dash never changes speed](docs/known-problems.md#p5--the-dash-writes-to-a-read-only-getter) | It writes to a getter-only property, which is silently ignored |

A step-by-step fix for P3 is in
[**Fixing the save system**](docs/fixing-saving.md).

The complete register — 41 entries, including the enemy AI rewrite, resolved
items, and four regressions — is in
[`docs/known-problems.md`](docs/known-problems.md).

---

## Repository state

- Branch **`Inventory`**, HEAD `4a71fd0` ("Quit warning if mid run added"),
  pushed and merged into `main`.
- The **enemy AI was rewritten** in `9bb0f8a`: seven enemy scripts deleted, five
  added, and the entire ability system removed. Three new blockers came with it
  (P38, P39, P40) and the Slime scene is now a grey box placeholder (P41).
- Earlier docs passes corrected several claims that were accurate for `e123347`
  but no longer are: the dash no longer softlocks the player,
  `update_equipment_bonuses()` no longer throws, and the `enemy` group is
  populated. See [Resolved problems](docs/known-problems.md#resolved-problems).
