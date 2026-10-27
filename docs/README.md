# NumbersGoUp documentation

This is the documentation index for **NumbersGoUp**, a Godot 4.7.2 isometric
dungeon prototype. Everything here was re-derived from the source on branch
`RoomGeneration` at commit `09a7711`. Runtime claims were checked by launching
the project headlessly with Godot 4.7.2. Documentation edits do not change the
game.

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
8. **[Save and stats](save-and-stats.md)** — the stat model, save format, version
   gate, load timing, and exactly what is not saved.
9. **[Inventory](inventory.md)** — item resources, slots, equipment bonuses,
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

These are task-oriented, step-by-step guides for the two most common content
changes. They deliberately use only the Godot editor and no project code.

- **[Adding a room](guides/adding-rooms.md)** — scene structure, markers,
  navigation, the `RoomData` resource, loot, and testing.
- **[Adding an item](guides/adding-items.md)** — item/equipment/weapon resources,
  IDs, icons, models, hub placement, loot tables, and save compatibility.

---

## Current state at a glance

| Area | State |
| --- | --- |
| Main menu, Play/Quit, animated backdrop | Working |
| Hub, shopkeeper dialogue, 12 static item pickups | Working |
| Player movement, fixed isometric camera, dash, attack | Working |
| Player and enemy health, damage, death, cash reward | Working for the placed bat |
| Run generation, weighted room choice, doors, depth | Working but content-incomplete |
| Room clearing and loot spawning | Working; only the treasure room has loot |
| Inventory screen, equipment, tooltips, auto-equip | Working; drag/drop only exchanges bag slots |
| Stats: max health, move speed, attack | Affect gameplay |
| Stats: defence, crit, i-frames, life steal, attack speed, attack size | Display/data only |
| Save/load of base stats and item IDs | Working, lossy |
| Run save/resume, cash persistence, kill statistics | Not implemented |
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
  player's is saved to disk.
- **Total stats** — `stats.total`, the base after every stat strategy ran; what
  gameplay reads. Rebuilt whenever the equipment changes, not saved.
- **Bonus** — `total` minus `base` for one stat, shown in the inventory sheet.
- **Dormant** — code or UI that exists but is not reached in normal play.

---

## Accuracy notes

- The repository was on branch `RoomGeneration`, HEAD `09a7711`, when this
  documentation was written. The only working-tree changes are documentation
  files.
- Older documentation claimed the project was on `Inventory` at `db7773e`, save
  version 4, and that attack/health/inventory did not work. Those claims are
  obsolete. See the corrections section in the [root README](../README.md).
- The docs intentionally do not present the [stats roadmap](stats-plan.md) as
  working behaviour. At the time of writing, item stat strategies work, attack
  strategies are not built, and `WeaponData` is not read by the `Weapon` component.
- Runtime observations quoted in the docs come from headless runs of the actual
  scenes. The issue register says which claims were reproduced and which are
  source-only.

*China #1*
