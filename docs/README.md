# NumbersGoUp documentation

This is the documentation index for **NumbersGoUp**, a Godot 4.7.2 isometric
dungeon prototype. Everything here was re-derived from the current `Chest`
worktree (`HEAD` `0c6134b`) after the `CharacterStats` / `StatsComponent`
migration. Runtime claims were checked by launching the project headlessly with
Godot 4.7.2. Documentation edits do not change the game.

The worktree is mid-migration: the new stat system is present, but the player
still has a duplicate cash field and invalid `stats.cash` accesses. Treat
“currently broken” notes as part of the checkpoint, not as a finished feature.

The project is a prototype, not a finished game. The documentation separates
three things everywhere:

- **Implemented** — the source does this today.
- **Partially implemented / dormant** — the code exists but is unused, hidden,
  or only works in a narrow case.
- **Planned** — a design that is written down but not built. The main example is
  the [stats roadmap](stats-plan.md).

If the source and a document disagree, the source wins. Record the disagreement
in the [issue register](known-problems.md) rather than silently "fixing" the
document.

---

## Read in this order

1. **[Getting started](getting-started.md)** — install, run, controls, project
   settings, autoloads, layers, and a smoke test.
2. **[Architecture](architecture.md)** — scene flow, ownership, autoloads, and a
   map of every significant scene.
3. **[Run generation](run-generation.md)** — how a run starts, how rooms are
   chosen, and how doors, enemies, and loot are wired.
4. **[Player](player.md)** — movement, camera, state machine, attack, death, and
   the save/inventory bridges.
5. **[Combat](combat.md)** — health, weapons, attacks, hit detection, damage,
   death, and hit stop.
6. **[Enemies](enemies.md)** — bat and ghost scenes, AI states, navigation,
   animation, rewards, and enemy-layer problems.
7. **[UI](ui.md)** — menu, HUD, inventory screen, tooltips, pause, interaction,
   shopkeeper, and the debug console.
8. **[Save and stats](save-and-stats.md)** — the stat model, cash ownership,
   save format, version gate, load timing, and exactly what is not saved.
9. **[Inventory](inventory.md)** — item resources, slots, stat strategies,
   stacking, drag/drop, the registry, and the full item catalogue.
10. **[Conventions](conventions.md)** — naming, scene ownership, resource
    identity, layers, pausing, testing, and documentation rules.
11. **[Known problems](known-problems.md)** — the current issue register, with
    stable IDs, severity, evidence, and workarounds.
12. **[Stats roadmap](stats-plan.md)** — the intended item-strategy and weapon
    model. This is a plan, not a description of current behaviour. Its companion,
    the **[Character plan](character-plan.md)**, covers how players, enemies and
    props share stats, health, attacks and the state machine.
13. **[Developer notes](kaspers-notes.md)** — the original working notes,
    preserved and checked against the current tree.

## Editor guides

These are task-oriented, step-by-step guides for common content and
implementation work. The room and item guides use only the Godot editor; the
chest/shop runbook proposes code changes.

- **[Adding a room](guides/adding-rooms.md)** — scene structure, markers,
  navigation, the `RoomData` resource, loot, and testing.
- **[Adding an item](guides/adding-items.md)** — item/equipment/weapon resources,
  IDs, icons, models, hub placement, loot tables, and save compatibility.
- **[Chest-first inventory and shop runbook](guides/shop-inventory-and-chest-loot.md)** —
  the proposed chest, ground pickup, equipment-only inventory, and hub shop
  implementation, including the cash single-source fix.

---

## Current state at a glance

| Area | State |
| --- | --- |
| Main menu, Play/Quit, animated backdrop | Working |
| Hub, shopkeeper dialogue, 12 static item pickups | Working |
| Player movement, fixed isometric camera, dash, attack | Working |
| Player and enemy health, damage, death, cash reward | Source present; player startup is blocked by the cash regression |
| Run generation, weighted room choice, doors, depth | Working but content-incomplete |
| Room clearing and loot spawning | Working; only the treasure room has loot |
| Inventory screen, equipment, tooltips, auto-equip | Working; drag/drop only exchanges bag slots |
| Stats: max health, move speed, attack, stance | Affect gameplay |
| Stats: windup and recovery time | Enemy AI reads them; player values are 0 |
| Stats: defence, crit, i-frames, life steal, attack speed, attack size | Display/data only |
| Save/load of base stats, cash, and item IDs | Source path exists; blocked by the cash startup error |
| Cash ownership | Target: `PlayerStats.cash` only; duplicate `Player.cash` must be removed |
| Run save/resume, kill statistics | Not implemented |
| Boss, win condition, shop | Not implemented |
| Settings | Placeholder buttons only |

The run pool contains 11 `RoomData` resources, but only combat rooms 04, 05, and
06 contain an enemy (one bat each). Empty rooms clear immediately and offer
doors. The boss room is empty and the boss is chosen again after every boss
room, forever. There is no win screen.

---

## Documentation map

| Document | Answers |
| --- | --- |
| [Getting started](getting-started.md) | How do I open and verify the project? |
| [Architecture](architecture.md) | Which scene owns what, and how does a run flow? |
| [Run generation](run-generation.md) | Why did this room and these doors appear? |
| [Player](player.md) | Why does the player move, dash, attack, or die like that? |
| [Combat](combat.md) | Where does damage come from and what is ignored? |
| [Enemies](enemies.md) | How does the bat/ghost AI work and why is it placed there? |
| [UI](ui.md) | Which panel handles which input, and what is a placeholder? |
| [Save and stats](save-and-stats.md) | What is in the save file and when is it written? |
| [Inventory](inventory.md) | How do items, slots, bonuses, and IDs work? |
| [Conventions](conventions.md) | What rules should new content follow? |
| [Known problems](known-problems.md) | What is broken, missing, or misleading? |
| [Stats roadmap](stats-plan.md) | What is the intended item/weapon design? |
| [Character plan](character-plan.md) | How will players, enemies and props share stats, health and weapons? |
| [Developer notes](kaspers-notes.md) | What did the original author observe? |
| [Adding a room](guides/adding-rooms.md) | How do I add a complete new room? |
| [Adding an item](guides/adding-items.md) | How do I add an item and make it obtainable? |
| [Chest and shop runbook](guides/shop-inventory-and-chest-loot.md) | How do I implement chests, pickups, equipment-only inventory, and the shop? |

---

## Terms used in these docs

- **Run** — the sequence of rooms started by walking into the hub door.
- **Depth** — `RunManager.current_depth`; starts at 1 and increments when a run
  door is entered.
- **Room pool** — every `RoomData` resource found by recursively scanning
  `res://Resources/Rooms/` at startup.
- **Clear** — `BaseRoom.on_room_cleared()`; called when the room has no enemies
  left, including immediately on entry for an empty room.
- **Choice** — a `RoomData` returned by `RunManager.get_next_choices()` and
  attached to a spawned door.
- **Base stats** — `stats.base`, the starting `CharacterStats` sheet; the
  player's is a `PlayerStats` and is saved to disk.
- **Total stats** — `stats.total`, the base after every stat strategy ran; what
  gameplay reads. Rebuilt whenever the equipment changes, not saved.
- **Bonus** — `total` minus `base` for one stat, shown in the inventory sheet.
- **Cash** — `PlayerStats.cash`, a save-only field on the player's base sheet,
  not a `CharacterStats` stat. Read it through `Player.get_cash()`.
- **Dormant** — code or UI that exists but is not reached in normal play.

---

## Accuracy notes

- This pass was written against the `Chest` worktree (`HEAD` `0c6134b`). The
  worktree includes in-progress item strategy migrations and player/inventory
  edits; the docs describe that state and the proposed completion in the
  [chest/shop runbook](guides/shop-inventory-and-chest-loot.md).
- Older documentation claimed the project was on `Inventory` at `db7773e`, save
  version 4, and that attack/health/inventory did not work. Those claims are
  obsolete. See the corrections section in the [root README](../README.md).
- The docs intentionally do not present the [stats roadmap](stats-plan.md) as
  working behaviour. Item stat strategies work, attack strategies are not built,
  and `WeaponData` is not read by the `Weapon` component.
- Cash is deliberately documented as a `PlayerStats` field, not a
  `CharacterStats` stat: it must not appear in `stat_names()`, item strategy
  dropdowns, or stat previews.
- Runtime observations quoted in the docs come from headless runs of the actual
  scenes. The issue register says which claims were reproduced and which are
  source-only.

*China #1*
