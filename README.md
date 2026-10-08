# NumbersGoUp

A 3D Godot prototype: player movement, a hand-rolled combat layer, enemy AI,
NPC interaction, a procedural room-generation run flow, and a menu shell around
it all.

The app boots into a **main menu**, which launches a **`GameManager` world** that
hosts a *hub* arena and swaps procedurally chosen rooms underneath a
`LevelContainer`, with the player owned by the manager rather than by individual
rooms. A hub door starts a branching, dungeon-style run that descends through
combat / treasure / elite rooms toward a boss.

The "numbers go up" loop — killing things, loot, equipment stat bonuses, health,
death, and a win condition — **is not playable yet**. The framework those systems
plug into mostly exists and is worth reading: equipping the sword really does
raise `PlayerStats.total_attack` from `1.0` to `11.0`, the dash really does triple
your speed, and the save layer really does round-trip. What is missing is the
loop that connects them.

---

## Quick start

1. Install **Godot 4.7+** (standard build; no C#). Developed and verified against
   **4.7.2**.
2. **Import** → select `project.godot`.
3. Let the import finish (the first import compiles the addons; it takes a
   minute).
4. Press **F5**. The main menu appears — click **Play Game**.

`.godot/` is gitignored. If the editor complains about missing resources after a
move or rename, delete `.godot/` and re-import — stale UIDs are the usual cause.

Before pushing anything, run the load checks in
[Getting started → Verifying the project](docs/getting-started.md#verifying-the-project-still-loads).
They exit `0`, and they will not catch anything on the input path — including the
fact that **the attack key does not work at all** (see
[P52](docs/known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device)).

---

## Documentation

Full documentation lives in [`docs/`](docs/README.md). Start there.

| Document | What it covers |
| --- | --- |
| [`docs/getting-started.md`](docs/getting-started.md) | Install, controls, physics layers, editor plugins, verifying the project, assets |
| [`docs/architecture.md`](docs/architecture.md) | Autoloads, scene flow, the `GameManager` world, the hub, `devroom`, scene inventory |
| [`docs/run-generation.md`](docs/run-generation.md) | `RunManager`, `RoomData`, `BaseRoom`, `Door3D`, depth progression, every room scene, the generation bugs |
| [`docs/player.md`](docs/player.md) | Player controller, state machine, dash, camera, how gameplay reads stats |
| [`docs/combat.md`](docs/combat.md) | `HealthComponent`, `Weapon`, `Attack`, the damage flow, and the four things standing between it and a fight |
| [`docs/enemies.md`](docs/enemies.md) | The `NavigationAgent3D` enemy AI, navigation, the placeholder Slime scene |
| [`docs/ui.md`](docs/ui.md) | Main & pause menus, HUD, interaction/dialogue, debug console |
| [`docs/save-and-stats.md`](docs/save-and-stats.md) | `SaveGame` / `PlayerStats` / `GameData`, the save bridge, the one save slot, the version gate, adding a stat |
| [`docs/inventory.md`](docs/inventory.md) | `ItemData` / `EquipmentData` / `EquipmentSlot` / `InventoryManager` — current state, the id-registry save design, and what is left |
| [`docs/item-drops-and-inventory-ui.md`](docs/item-drops-and-inventory-ui.md) | Build order for pickups, room and enemy drops, the inventory screen, and a weapon in the player's hand |
| [`docs/conventions.md`](docs/conventions.md) | Scene dependency cycles, pausing, duck typing, renaming shared properties, path casing |
| [`docs/known-problems.md`](docs/known-problems.md) | The full register: open problems, resolved items, regressions |

---

## The four things that will bite you first

1. **The attack key does nothing.**
   `project.godot` binds the `attack` action to `device=16`. Real keyboard events
   arrive on device `0`, so `Input.is_action_just_pressed("attack")` is never
   true and the entire `Weapon` → `Attack` → `HealthComponent` chain is
   unreachable from input. The code underneath it works. Change the one number.
   → [P52](docs/known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device)

2. **Every room clears the instant you walk in.**
   No room scene contains an enemy any more, so `enemies_remaining` is `0` and the
   doors spawn immediately. `devroom.tscn` is the only scene that still holds an
   enemy, and the only one with a navigation mesh.
   → [P19](docs/known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die)

3. **`E` permanently corrupts your save.**
   Every `E` press adds `+5` to `base_max_health`, and the pause menu saves on
   quit. The guard is `if DebugUI.visible:`, and the debug overlay starts visible.
   The committed development save reads `base_max_health = 125.0` against a default
   of `10.0`.
   → [P14](docs/known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler)

4. **Run depth counts two per room.**
   Two doors spawn per room, and if the player triggers both in the same frame the
   depth increments twice and two rooms are instantiated in one frame — the first
   is destroyed before it is ever drawn.
   → [P48](docs/known-problems.md#p48--run-depth-increments-twice-per-room-entry)

---

## What works

| Area | State |
| --- | --- |
| Main menu with an animated 3D `SubViewport` backdrop | Working |
| Pause menu, including a real mid-run quit warning | Working |
| WASD controller with model rotation and gravity | Working (all directions are skewed 45° — [P54](docs/known-problems.md#p54--movement-is-rotated-45-degrees-from-the-world-axes)) |
| Idle ↔ Move ↔ Dash state machine | Working |
| Dash speed boost | **Working as of `bd0575e`** — it adds `bonus_move_speed`, a writable field |
| Isometric `PhantomCamera3D` follow camera | Working |
| Interact prompt + typewriter dialogue with the shopkeeper | Working |
| `DebugUI` log with its `` ` `` toggle | Working |
| Procedural run flow: depth tracking, weighted room selection, doors | Working, with the depth bug above |
| `GameManager` world with signal-driven room swapping | Working |
| `PlayerStats` base / bonus / total model | Working |
| Equipment bonuses reaching the stat block | Working — sword gives `total_attack = 11.0` |
| `InventoryManager` capacity, slot validation, displace-and-store | Working |
| `SaveGame` with a working bridge, version gate, fresh snapshot per save | Working |
| `HealthComponent` / `Weapon` / `Attack` | Code works, **unreachable from input** |

## What does not

| Area | State |
| --- | --- |
| Attacking | `attack` is bound to a nonexistent device — [P52](docs/known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device) |
| Enemies in the run | No room has one — [P19](docs/known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die) |
| Anything dying | `HealthComponent.take_damage` has an empty `if current_health <= 0: pass` — [P53](docs/known-problems.md#p53--healthcomponent-is-not-wired-to-playerstats-and-never-dies) |
| Damage scaling | `Attack.damage` is a hardcoded `1` — [P52](docs/known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device) |
| Enemies attacking | `EnemyAttack` stands still for 3 seconds — [P55](docs/known-problems.md#p55--enemyattack-never-deals-damage) |
| Win condition | The boss room repeats forever — [P20](docs/known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever) |
| Equipment persistence | Nothing writes `PlayerStats.inventory` — [P17](docs/known-problems.md#p17--equipment-is-not-saved) |
| Run persistence | `current_depth` is not in the save — [P18](docs/known-problems.md#p18--run-progress-is-not-part-of-the-save) |
| Inventory UI, item icons | Do not exist — [P31](docs/known-problems.md#p31--no-inventory-ui-and-no-item-icons) |
| Settings | `SettingsManager` is inert — [P6](docs/known-problems.md#p6--settingsmanager-is-entirely-inert) |

The complete register, including resolved items and regressions, is in
[`docs/known-problems.md`](docs/known-problems.md).

---

## Two decisions worth knowing about saving

**There is one save slot.** `user://save_slot_1.tres`, hardcoded in both
`Player._ready()` (which loads it) and the pause menu's Quit button (which writes
it). Multiple saves are not implemented and are not planned right now. That is a
deliberate choice, not an oversight: the path template already takes a slot index
and `save_game()` already snapshots into a fresh `SaveGame`, so slots cannot
alias. There is also no "new game" choice — every session loads before you touch
an input.

**A version mismatch destroys the save.** `SaveGame.CURRENT_VERSION` is `4`. It is
written to the file (the `@export` default is deliberately a different value,
because Godot omits default-valued properties from `.tres` output) and checked
before anything is applied. On a mismatch the load is refused with a warning, the
player carries on on the scene's default stats, and **the next save overwrites the
file**. There is no migration path, so treat a version bump as a
content-incompatibility event rather than a routine field change.

Details in [Save & stats](docs/save-and-stats.md).

---

## The debug console is a toggle, and it gates real behaviour

The debug log is **not always on screen**. `DebugUI` is a `CanvasLayer` and the
`` ` `` / `~` key flips its visibility:

```gdscript
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_console"):
		toggle_visibility()
```

It **starts visible**, so on a fresh boot the log is on and `` ` `` hides it.
That starting state matters: `DebugUI.visible` is the guard on two debug
behaviours that ship in a normal build, and it evaluates to `true` on the first
frame. Hiding the log does not disable them.

- `E` permanently adds `+5` to `base_max_health` and writes it to the save file.
- `E` kills every enemy in the room, with no range check.

Both need the code deleted, not the console hidden. See
[UI → Debug console](docs/ui.md#debug-console) and
[P14](docs/known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).

---

## Repository state

- Branch **`Inventory`**, HEAD `db7773e` ("Inventory improvements").
- **There is one uncommitted change** in the working tree:
  `Scripts/Managers/inventory_manager.gd` rewrites `equip_item()` to remove the
  incoming item from storage and to store the displaced item. It fixes a real
  duplication bug but introduces a new one — a failed swap now *destroys* the item
  you were equipping. See
  [P51](docs/known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item).
- The commits after `01bbb2b` added the entire combat layer
  (`HealthComponent`, `Weapon`, `Attack`, `attack` input), three more combat
  rooms, and the door activation delay.
- If you are following a tutorial that mentions `EnemyFollow`, `AbilityContainer`
  or `MeleeAttack`, it predates the enemy AI rewrite in `9bb0f8a`. See
  [Resolved problems](docs/known-problems.md#resolved-problems).

### Naming: three different names are in play

| Where | Name |
| --- | --- |
| GitHub remote | `AverageKasper/skeleton-go-up` |
| Folder / `config/name` | `numbers-go-up` / `NumbersGoUp` |
| In-game title (`main_menu.tscn`, `pause_menu.tscn`) | `Skeleton Go UP!!!!` |

`config/name` is baked into every `user://` save path, so changing it orphans
existing saves. Pick one set of names before shipping.
