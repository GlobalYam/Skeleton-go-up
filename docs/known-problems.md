# Known problems

This is the issue register for the current project. It includes findings from
older audits, so use each entry's status and the current source rather than
assuming every historical issue is still open. The present project is on Godot
4.7.2; a headless boot loads 17 room resources and 12 item resources.

The register is intentionally broader than a bug tracker. It includes missing
features, content gaps, misleading UI, dead code, and constraints that will bite
the next person who adds content. Each entry has:

- a stable `NP-###` ID and anchor;
- a severity;
- the area it belongs to;
- whether it was reproduced at runtime or found by reading the source;
- the effect on a player or developer;
- a workaround or next step.

---

## How to read this register

### Severity

| Severity | Meaning |
| --- | --- |
| **Critical** | Prevents the core loop from being a complete game |
| **High** | Loses progress, blocks a major system, or makes a headline feature misleading |
| **Medium** | Visible defect, missing content, or a trap for new content |
| **Low** | Cosmetic, dormant, or developer-experience issue |

### Evidence

| Label | Meaning |
| --- | --- |
| **Reproduced** | Confirmed by running the project, usually headless with the real scenes |
| **Source** | Confirmed by reading the current script/scene/resource; not separately run |
| **Source + resource** | Confirmed by both code and a `.tscn`/`.tres` inspection |

Severity is about impact, not effort. A one-line fix can still be High if it
loses a run.

### Status

Entries may be **Open**, **Partially resolved**, **Fixed**, or **Dormant**.
Dormant means the code is currently unreachable in normal play, but may matter
if the path is enabled. Fixed entries remain for link continuity.

### IDs

Do not renumber existing entries. Add a new `NP-###` at the end and update the
summary. Anchors are generated from the heading text; keep the heading text
stable when linking to it.

---

## Summary

| Area | IDs |
| --- | --- |
| Runs and progression | [NP-001](#np-001-no-run-save-or-resume), [NP-002](#np-002-boss-repeats-forever-and-there-is-no-win-state), [NP-003](#np-003-most-run-rooms-are-empty), [NP-004](#np-004-quit-to-menu-during-a-run-leaves-runmanager-active), [NP-039](#np-039-boss-elite-and-shop-rooms-have-no-encounters), [NP-040](#np-040-there-is-no-safe-way-to-leave-a-run), [NP-053](#np-053-loading-runs-on-every-player-spawn-and-saving-has-no-run-checkpoint) |
| Rooms and doors | [NP-006](#np-006-combat-room-05-has-only-one-door-marker), [NP-007](#np-007-room-choice-can-return-fewer-than-two-options), [NP-008](#np-008-combat-room-07-is-unreachable), [NP-009](#np-009-treasure-table-has-eleven-items-but-the-room-spawns-one), [NP-036](#np-036-doors-spawned-on-the-player-do-not-activate-until-re-entered), [NP-037](#np-037-hub-door-target-data-is-ignored), [NP-038](#np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub), [NP-048](#np-048-room-and-item-registry-order-is-filesystem-dependent), [NP-049](#np-049-navigation-is-baked-only-in-the-three-bat-rooms), [NP-050](#np-050-runmanager-contains-dead-state-and-a-dead-hub-check), [NP-060](#np-060-explicit-room-loot-selection-is-biased), [NP-061](#np-061-rooms-without-loot-warn-on-every-clear), [NP-065](#np-065-combat-08s-halberd-uses-a-deleted-material) |
| Combat and stats | [NP-010](#np-010-enemies-use-the-world-layer), [NP-011](#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames), [NP-012](#np-012-dash-lasts-about-02-seconds), [NP-013](#np-013-player-animation-playback-is-absent), [NP-014](#np-014-weapondata-is-unused), [NP-015](#np-015-only-four-player-stats-affect-gameplay), [NP-016](#np-016-attacks-can-damage-unintended-characters), [NP-020](#np-020-attack-and-despawn-timers-expire-while-paused), [NP-024](#np-024-enemy-chase-can-spam-look-at-errors), [NP-031](#np-031-changing-max-health-does-not-heal), [NP-041](#np-041-healthcomponent-assumes-stats-and-a-direct-child-layout), [NP-051](#np-051-there-is-no-aim-indicator-or-interaction-text), [NP-062](#np-062-a-character-with-stance-0-is-staggered-by-every-hit), [NP-063](#np-063-move-speed-0-breaks-the-player-model) |
| Enemies and content | [NP-003](#np-003-most-run-rooms-are-empty), [NP-019](#np-019-rings-are-unobtainable), [NP-025](#np-025-there-is-no-shop), [NP-039](#np-039-boss-elite-and-shop-rooms-have-no-encounters), [NP-042](#np-042-enemies-added-after-room-ready-are-not-counted), [NP-049](#np-049-navigation-is-baked-only-in-the-three-bat-rooms), [NP-066](#np-066-the-wizard-attacks-from-beyond-its-outer-range) |
| Items and inventory | [NP-009](#np-009-treasure-table-has-eleven-items-but-the-room-spawns-one), [NP-017](#np-017-save-omits-volatile-state-and-stack-data), [NP-018](#np-018-hub-pickups-respawn-and-duplicate-items-can-be-farmed), [NP-019](#np-019-rings-are-unobtainable), [NP-021](#np-021-inventory-drag-and-drop-is-incomplete), [NP-022](#np-022-a-restore-can-create-invisible-bag-slots), [NP-032](#np-032-inventory-feedback-is-hidden-in-the-debug-console), [NP-033](#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id), [NP-034](#np-034-stat-sheet-and-tooltip-labels-are-misleading), [NP-035](#np-035-equipment-has-no-visible-model), [NP-043](#np-043-item-effects-are-declared-but-never-executed), [NP-044](#np-044-legacy-hitboxhurtbox-damage-path-is-broken), [NP-045](#np-045-inventory-sort-loadout-and-cooldown-ui-are-dead-code), [NP-054](#np-054-saved-equipment-is-stored-by-slot-enum-number), [NP-056](#np-056-the-item-registry-holds-separate-copies-of-every-item), [NP-058](#np-058-tag-loot-pools-are-scaffolded-but-not-implemented), [NP-059](#np-059-the-shop-does-not-roll-item-stats) |
| UI and input | [NP-005](#np-005-pause-and-inventory-overlays-can-desynchronise), [NP-023](#np-023-debug-console-cheats-ship-enabled), [NP-026](#np-026-settings-are-inert), [NP-032](#np-032-inventory-feedback-is-hidden-in-the-debug-console), [NP-034](#np-034-stat-sheet-and-tooltip-labels-are-misleading), [NP-036](#np-036-doors-spawned-on-the-player-do-not-activate-until-re-entered), [NP-041](#np-041-healthcomponent-assumes-stats-and-a-direct-child-layout), [NP-045](#np-045-inventory-sort-loadout-and-cooldown-ui-are-dead-code), [NP-051](#np-051-there-is-no-aim-indicator-or-interaction-text), [NP-064](#np-064-the-players-visual-centre-is-at-the-feet), [NP-067](#np-067-the-health-bar-has-no-width-limit-and-its-documentation-is-out-of-date) |
| Save and data | [NP-001](#np-001-no-run-save-or-resume), [NP-004](#np-004-quit-to-menu-during-a-run-leaves-runmanager-active), [NP-017](#np-017-save-omits-volatile-state-and-stack-data), [NP-022](#np-022-a-restore-can-create-invisible-bag-slots), [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option), [NP-028](#np-028-a-version-mismatch-discards-the-save), [NP-029](#np-029-cash-ownership-is-split-and-breaks-startup), [NP-030](#np-030-kill-and-run-statistics-never-update), [NP-031](#np-031-changing-max-health-does-not-heal), [NP-033](#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id), [NP-052](#np-052-save-errors-have-no-user-facing-feedback), [NP-053](#np-053-loading-runs-on-every-player-spawn-and-saving-has-no-run-checkpoint), [NP-054](#np-054-saved-equipment-is-stored-by-slot-enum-number), [NP-055](#np-055-loading-used-to-replace-the-players-stats-object), [NP-056](#np-056-the-item-registry-holds-separate-copies-of-every-item), [NP-057](#np-057-stats-names-four-different-things) |
| Repository hygiene | [NP-046](#np-046-main-menu-prints-a-hardcoded-developer-save-path), [NP-047](#np-047-a-committed-editor-temp-file-remains), [NP-048](#np-048-room-and-item-registry-order-is-filesystem-dependent) |

Several earlier findings have since been resolved: room population (NP-003),
Combat 07 registration (NP-008), treasure chest rewards (NP-009), enemy
collision layers (NP-010), player animation playback (NP-013), ring
obtainability (NP-019), cash ownership (NP-029), and navigation-region coverage
(NP-049). Their IDs remain for link continuity; their entries are marked
**Fixed** below. A dedicated boss encounter, generated shop room, terminal win
state, and run checkpoint are still missing; the hub shop is implemented.

---

**Runs and progression**

## NP-001: No run save or resume

| | |
| --- | --- |
| Severity | **Critical** |
| Area | Progression / save |
| Evidence | **Source + reproduced** (death reloads the last save) |
| Status | Open |

`SaveManager` writes base player stats, equipped/stored item IDs, cash, play time,
and game statistics. It does not
write current health, run depth, current room, enemy kills, or the fact that a
run is active. `PlayerStats.cash` is the cash source of truth and is included in
the save. `RunManager.end_run()` saves, resets the run, and reloads the game
scene; `Player._ready()` then loads the last save.

There is no checkpoint, autosave, suspend, or resume path. A run is a single
session. Death reloads the last saved player data and does not resume the run.

**Impact:** The core loop cannot be completed or resumed. Death loses the run
(though `end_run()` saves the current inventory/cash snapshot), and a crash or
window close erases progress since the last save.

**Workaround:** Save from the pause menu in the hub before starting, and treat
each run as disposable. A death reload preserves the snapshot written by
`end_run()`, not the run position.

**Related:** [NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[NP-040](#np-040-there-is-no-safe-way-to-leave-a-run),
[Save and stats](save-and-stats.md).

---

## NP-002: Boss repeats forever and there is no win state

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / content |
| Evidence | **Reproduced** (depth 10–12 sequence) |
| Status | Open |

`RunManager` uses `RunGenerationConfig.rooms_per_floor` (default 10) to schedule
a boss, followed by post-boss treasure and the next floor. The legacy
`max_depth` export and `Door3D.is_final_door` are not the current control path.
There is no terminal victory check, win screen, or run summary.

The boss room is populated by enemy spawns and authored gargoyles, but has no
dedicated boss character. See
[NP-039](#np-039-boss-elite-and-shop-rooms-have-no-encounters).

**Impact:** The floor schedule repeats indefinitely; the player has no victory
state or final completion screen.

**Workaround:** None in normal play. Treat a boss/floor cycle as a milestone.

**Related:** [NP-003](#np-003-most-run-rooms-are-empty),
[NP-040](#np-040-there-is-no-safe-way-to-leave-a-run).

---

## NP-003: Most run rooms are empty

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / content |
| Evidence | **Reproduced** (run sequence; room scene inspection) |
| Status | **Fixed** |

The current pool loads 17 room resources. Combat, elite, and boss scenes have
`EnemySpawnArea` nodes, so `BaseRoom` spawns enemies from the current floor and
depth. Some rooms also contain authored gargoyles. The treasure room is
intentionally enemy-free. The earlier claim that most run rooms were empty is
obsolete.

**Resolution:** Encounter spawning now covers the populated run-room types. A
dedicated boss and terminal win state remain separate issues.

**Related:** [NP-002](#np-002-boss-repeats-forever-and-there-is-no-win-state),
[NP-039](#np-039-boss-elite-and-shop-rooms-have-no-encounters),
[Run generation](run-generation.md).

---

## NP-004: Quit to menu during a run leaves RunManager active

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / pause menu |
| Evidence | **Source** |
| Status | **Fixed** (2026-12-02): the warning's Quit calls `RunManager.abandon_run()`, which ends the run without saving. The warning had been commented out since `e62c26c`, so Quit saved mid-run; it is back, as a workaround next to the kept old code |

The pause menu's warning path calls:

```text
get_tree().paused = false
get_tree().change_scene_to_file("res://Scenes/UI/main_menu.tscn")
```

It does **not** call `RunManager.end_run()`, clear `is_run_active`, reset
`current_depth`, or save. Those are autoload values, so they survive the scene
change.

The next game session starts in the hub with `is_run_active == true`. The pause
menu's Quit button then shows the run-loss warning and refuses to save, even
though no run is active. This can continue until the player dies (which calls
`end_run()`) or restarts the process.

**Impact:** The hub's only save path can be blocked by a previous quit. Progress
made after that point is silently unsavable through the UI.

**Workaround:** After quitting a run, start a new game and die once (press `R`)
to run `end_run()`, then quit from the hub. Or restart the process before
saving.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option).

---

## NP-039: Boss, elite, and shop rooms have no encounters

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Content |
| Evidence | **Source + resource** |
| Status | **Partially resolved** |

Boss and elite rooms now have normal dynamic enemy spawns, and selected rooms
contain authored gargoyles. Elite rooms can spawn ghosts at qualifying depths.
There is still no unique boss character or bespoke elite encounter, and no
`SHOP` room resource or scene. The hub has a working stock-backed shop.

**Impact:** The rooms contain combat, but dedicated boss/elite systems and a
generated shop room are still absent.

**Next step:** Add distinct boss/elite content and register a shop room if those
features are in scope.

**Related:** [NP-002](#np-002-boss-repeats-forever-and-there-is-no-win-state),
[NP-003](#np-003-most-run-rooms-are-empty),
[NP-025](#np-025-there-is-no-shop).

---

## NP-040: There is no safe way to leave a run

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / UX |
| Evidence | **Source** |
| Status | Open |

A run can only end by:

- dying (loses the run, reloads the last save);
- pausing and quitting to the menu (warns, then loses the run and does not
  save).

There is no "abandon run", "return to hub", or "save and quit" option. The hub
is only reachable through death/reload or a process restart. Since the run state
is not saved, leaving always discards it.

**Impact:** Players cannot take a break, change equipment in the hub, or leave a
bad run without losing everything.

**Workaround:** Finish the session or accept the loss.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-004](#np-004-quit-to-menu-during-a-run-leaves-runmanager-active).

---

**Rooms and doors**

## NP-006: Combat room 05 has only one door

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Room content |
| Evidence | **Source + resource** |
| Status | Open |

`05_combat_room.tscn` has only `Doors/Door1`. `BaseRoom` gives each door one
choice, capped by the number of choices, so this room can only ever
show one of the two choices. `RunManager` still rolls two.

**Impact:** A room silently removes player choice. It is easy to mistake for the
"fewer than two choices" bug.

**Workaround:** Add a second `door_3d.tscn` instance under `Doors` in the editor.

**Related:** [NP-007](#np-007-room-choice-can-return-fewer-than-two-options),
[Run generation](run-generation.md).

---

## NP-007: Room choice can return fewer than two options

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Run generation |
| Evidence | **Source** |
| Status | Open |

`get_next_choices(count = 2)` rolls a room type, collects all rooms of that
type, and retries up to 20 times. Duplicates are discarded. If the rolled type
has only one room and it is rolled twice, the second roll is thrown away and the
loop can return one choice. Treasure has exactly one room, so two treasure rolls
in a row (about 6.25% of two-choice pairs) produce one door. There is no fallback
to another type.

**Impact:** Some rooms offer only one door even though two choices are intended.
Combined with room 05's single marker, choice is unreliable.

**Workaround:** None in normal play.

**Related:** [NP-006](#np-006-combat-room-05-has-only-one-door-marker).

---

## NP-008: Combat room 07 is unreachable

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Room content |
| Evidence | **Source + resource** |
| Status | **Fixed** |

`Resources/Rooms/Combat/07Combat.tres` now registers
`Scenes/Levels/Rooms/Combat/07_combat_room.tscn` in the room pool.

**Resolution:** Combat 07 is available through normal room generation.

**Related:** [NP-038](#np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub),
[Adding a room](guides/adding-rooms.md).

---

## NP-009: Treasure table has eleven items but the room spawns one

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Loot / content |
| Evidence | **Source + resource** |
| Status | **Fixed** |

`01Treasure.tres` uses `loot_mode = CHEST` and includes all 12 item resources.
`BaseRoom` creates a `LootChest` at the room's marker; by default it offers
three distinct choices, and the player selects one. Each offer is created
through `ItemFactory.create()`, so an item with `stat_rolls` rolls its own
per-instance values. `loot_count` applies to pickup-mode rooms, not this
chest-mode room. No item currently defines `stat_rolls`.

**Resolution:** The treasure room presents a selectable chest reward with
per-instance stats when the item defines ranges. The offer count is configured
by `loot_choice_count`.

**Related:** [NP-018](#np-018-hub-pickups-respawn-and-duplicate-items-can-be-farmed),
[NP-019](#np-019-rings-are-unobtainable),
[Inventory](inventory.md).

---

## NP-036: Doors activated on the player do not trigger until re-entered

| | |
| --- | --- |
| Severity | **Low** |
| Area | Doors |
| Evidence | **Source** |
| Status | Open |

`Door3D` starts with `is_active = false`; `setup_door()` activates it when the
room is cleared. If the player is already standing in the door's trigger at that
moment, `body_entered` fired earlier while it was inactive and was ignored, and
nothing re-checks the bodies already inside. The player must leave the area and
enter again.

**Impact:** A door can appear stuck or non-interactive until the player steps
away and back.

**Workaround:** Walk out of the door and back in.

**Related:** [Run generation](run-generation.md).

---

## NP-037: Hub door target data is ignored

| | |
| --- | --- |
| Severity | **Low** |
| Area | Run generation / UX |
| Evidence | **Source** |
| Status | **Fixed** (2026-11-03): the door icon and `starting_room_data` were removed; the hub door is a plain `is_hub_door` trigger |

The earlier hub door exposed `starting_room_data` and an icon even though
`RunManager.start_new_run()` chooses a random `COMBAT` room. Those misleading
properties have since been removed. The first room is still random among the
combat resources, all of which now have enemy spawn areas.

**Resolution:** The unused target data and icon were removed; random starting
combat room selection is the documented behavior.

**Related:** [NP-003](#np-003-most-run-rooms-are-empty).

---

## NP-038: Room pool has an inspector scan mismatch and includes the hub

| | |
| --- | --- |
| Severity | **Low** |
| Area | Run generation |
| Evidence | **Source + resource** |
| Status | Open |

`Scenes/Managers/run_manager.tscn` serializes 11 `RoomData` entries in the
exported `room_pool` array. `RunManager._ready()` clears that array and rescans
`Resources/Rooms/`, so inspector edits have no runtime effect. The scan also
includes `Hub.tres`; its `HUB` room type is never returned by the weighted roll,
so it is dead weight in the pool.

**Impact:** Editing the wrong list appears to work in the editor but does
nothing in game. The pool count includes a room that cannot be selected.

**Workaround:** Add/remove `.tres` files under `Resources/Rooms/`; do not edit
the array.

**Related:** [Run generation](run-generation.md),
[NP-050](#np-050-runmanager-contains-dead-state-and-a-dead-hub-check).

---

## NP-048: Room and item registry order is filesystem-dependent

| | |
| --- | --- |
| Severity | **Low** |
| Area | Resources |
| Evidence | **Source** |
| Status | Open |

`RunManager._recursive_scan()` and `ItemRegistery._scan()` use `DirAccess` and
append/register in directory order. That order is not guaranteed across
platforms or filesystems. Rooms are chosen randomly, so play is mostly
unaffected, but:

- duplicate item IDs keep whichever file is scanned first;
- debug logs and pool listings can change order between machines;
- a duplicate room resource would produce an unstable pool.

**Impact:** Reproducing a duplicate-ID problem is machine-dependent.

**Workaround:** Keep IDs unique and inspect the startup log on the machine where
the problem occurs.

**Related:** [NP-033](#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

---

## NP-049: Navigation is baked only in the three bat rooms

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Enemies / rooms |
| Evidence | **Source + resource** |
| Status | **Fixed** |

Current combat, elite, and boss room scenes with enemy spawn areas include a
`NavigationRegion3D`. Stationary gargoyles retain a `NavigationAgent3D` for the
shared `Enemy` base but do not request paths.

**Resolution:** The earlier three-room limitation is obsolete. New rooms still
need a baked region if they contain chasing enemies.

**Related:** [NP-024](#np-024-enemy-chase-can-spam-look-at-errors),
[Adding a room](guides/adding-rooms.md).

---

## NP-050: RunManager contains dead state and a dead hub check

| | |
| --- | --- |
| Severity | **Low** |
| Area | Run generation |
| Evidence | **Source** |
| Status | Open |

Several `RunManager`/`GameManager` paths are unreachable or misleading:

- `previous_room` is declared but never read, so there is no immediate-repeat
  filter.
- `_roll_weighted_type(depth)` has a `depth < 1` branch; depth starts at 1 and
  the function is called with `current_depth + 1`, so it cannot trigger.
- `GameManager._on_room_change_requested()` checks `data.room_name == "hub"` to
  hide the directional light, but `Hub.tres` is named `Hub` (capital H). The
  check cannot match; it is dormant because the hub is loaded directly rather
  than through a room change.

**Impact:** Dead branches suggest behaviour that does not exist and make the
run code harder to reason about.

**Workaround:** Treat `previous_room`, the depth guard, and the hub light check
as non-functional.

**Related:** [NP-038](#np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub).

---

**Combat and stats**

## NP-010: Enemies use the World layer

| | |
| --- | --- |
| Severity | **High** |
| Area | Physics / enemies |
| Evidence | **Source + reproduced** (collision asymmetry) |
| Status | **Fixed** |

Bat, ghost, and gargoyle scenes set `collision_layer = 4` (Enemy) and
`collision_mask = 5` (World + Enemy). Fireballs use layer `0`, mask `3` (World
+ Player). The player's mask includes Enemy.

**Resolution:** Enemy bodies now use the named Enemy layer consistently. Their
body mask does not include Player, so body collision remains one-sided; attacks
use independent area masks.

**Related:** [NP-016](#np-016-attacks-can-damage-unintended-characters),
[Enemies](enemies.md).

---

## NP-011: Player hurt stun is zero and there are no i-frames

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Player combat |
| Evidence | **Reproduced** |
| Status | Open |

`PlayerHurt.stun` is a typed float with no initializer. The intended
`stun = 0.12` is commented out in `enter()`. On the next physics frame, `stun`
is `0.0`, the condition `stun >= 0` is true for one frame, and then it goes
negative and the state transitions to idle. The hurt state is effectively one
frame.

**Partly changed since the PlayerModel merge:** dash, hurt and death turn off the
player's collision layer 2 and idle and move turn it back on, so the player cannot
be hit while dashing or hurt. Because hurt lasts one frame, this gives almost no
protection after a hit. The `iframes` stat is not read.

**Impact:** The player has no visible hit reaction window or invulnerability.
Rapid enemy hits can chain hurt states or kill almost instantly.

**Workaround:** None; avoid contact.

**Related:** [NP-012](#np-012-dash-lasts-about-02-seconds),
[Player](player.md).

---

## NP-012: Dash lasts about 0.2 seconds

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Player movement |
| Evidence | **Reproduced** |
| Status | **Fixed** (2026-11-30): the dash has a fixed distance (`dash_distance`) instead of a timer |

`PlayerDash.dash_time` is 2, but the timer advances by `10 * delta`:

```text
dash_timer += 10 * delta
if dash_timer >= dash_time: end
```

At 60 physics ticks, the dash ends after about 0.2 seconds. The dash speed is
`total.move_speed + 20` (30 by default), so it is a short burst, not the
two-second dash the constant suggests.

**Impact:** The intended movement tool is 10× shorter than configured. The
constant is misleading when tuning.

**Workaround:** Treat the dash as a 0.2 s burst. Change the multiplier or the
constant in the state if the intended duration is different.

**Related:** [NP-011](#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames),
[Player](player.md).

---

## NP-013: Player animation playback is absent

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Player presentation |
| Evidence | **Source + reproduced** |
| Status | **Fixed** |

The player now has a `PlayerAnimation` controller and an active animation tree
for locomotion and attack playback. This earlier finding no longer describes
the current scene.

**Resolution:** Player animation playback is implemented. Individual animation
coverage and tuning may still need iteration.

**Related:** [Player](player.md), [Enemies](enemies.md#animation).

---

## NP-014: WeaponData is unused

| | |
| --- | --- |
| Severity | **High** |
| Area | Items / combat |
| Evidence | **Source + reproduced** (equipping only changes damage) |
| Status | **Fixed** (chunk W1) |

**Resolution:** every `Weapon` reads a `WeaponData` (`Resources/Weapons/`), which
holds damage, size, reach, timing and look. See [Combat](combat.md#weapons).
Main-hand weapons are `WeaponItemData` resources (Sword and Mace) that point at
their `WeaponData`. The Hand slot is no longer an open point.

Original finding (historical): `WeaponData` declared weapon scene, damage, size,
lifetime, distance, forward speed, cooldown, swing texture, and tint; no `.tres`
used it at the time, and the old Sword/Axe were plain `EquipmentData`.

**Impact:** Weapons are cosmetic stat sticks. Reach, cooldown, swing, and visual
identity do not change. Tuning a `WeaponData` resource has no effect.

**Workaround:** Use `WeaponComponent` values on the character for the current,
shared swing. Do not create `WeaponData` resources expecting them to work.

**Related:** [NP-015](#np-015-only-four-player-stats-affect-gameplay),
[Combat](combat.md), [Stats roadmap](stats-plan.md).

---

## NP-015: Only four player stats affect gameplay

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Stats |
| Evidence | **Source** |
| Status | **Partially resolved** |

`CharacterStats` declares thirteen stats. Gameplay reads:

- `total.max_health` for initial health and the HUD;
- `total.move_speed` for walking and dash speed;
- `total.attack` as a bonus to weapon damage;
- `total.attack_speed` to shorten the weapon cooldown;
- `total.attack_velocity` as flat attack travel speed;
- `total.attack_size` as a multiplier on the weapon's attack size;
- `total.stance` as the `HealthComponent` stagger threshold.

Defence, crit chance, crit multiplier, i-frames, and life steal are saved,
displayed, and ignored by combat. `windup_time` and `recovery_time` are read by
enemy AI; player weapon timing comes from `WeaponData`. Enemy stats have the same
unused fields.

**Impact:** Several equipment stats now work, but defence, crit, i-frames, and
life steal still fool the player.

**Workaround:** Judge items by max health, move speed, attack, attack speed,
attack velocity, attack size, and stance.

**Related:** [NP-014](#np-014-weapondata-is-unused),
[NP-043](#np-043-item-effects-are-declared-but-never-executed),
[Stats roadmap](stats-plan.md).

---

## NP-016: Attacks can damage unintended characters

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat / layers |
| Evidence | **Source** |
| Status | Open |

`Attack.tscn` uses `collision_mask = 31` (layers 1–5). `Attack._on_body_entered()`
skips only the attack's `source` and bodies already in `hit_bodies`. It does not
filter by faction, group, or a dedicated hurtbox.

Consequences:

- an enemy's swing can damage another enemy;
- a player's swing can damage any other character body in front of it;
- the shopkeeper is overlapped but has no `HealthComponent`, so it survives;
- attacks can hit multiple different bodies in one swing;
- an enemy's swing can break a pot. This one is intended, and the player still gets
  the pot's cash.

**Impact:** Faction rules and friendly fire are undefined. A future NPC or second
enemy type can be hit by accident.

**Workaround:** Keep enemies apart; do not place friendly characters in swing
range.

**Related:** [NP-010](#np-010-enemies-use-the-world-layer),
[Combat](combat.md).

---

## NP-020: Attack and despawn timers expire while paused

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat / pausing |
| Evidence | **Source + reproduced** (original pause bug) |
| Status | Open |

**Update (W1):** the attack lifetime and the weapon cooldown are now counted in
`_process`/`_physics_process` and stop while paused. The despawn delay below is
still open.

Originally `Attack._ready()` used `get_tree().create_timer(lifetime)` and `Weapon.attack()`
used `get_tree().create_timer(cooldown)`. `SceneTree.create_timer()` defaults to
`process_always = true`, so these timers continue while `SceneTree.paused` is
true. `EnemyDeath` uses the same default for its despawn delay.

**Impact:** An attack spawned just before pausing can be freed while the game is
frozen; its sprite disappears when the player unpauses. The cooldown can finish
during pause, allowing an immediate attack on resume. Dead bodies can despawn
while paused.

This is the bug the original notes called "Pause Destroyal".

**Workaround:** Do not pause mid-swing; do not rely on cooldowns being frozen.

**Related:** [NP-005](#np-005-pause-and-inventory-overlays-can-desynchronise),
[UI](ui.md).

---

## NP-024: Enemy chase can spam look-at errors

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Enemies |
| Evidence | **Reproduced** |
| Status | Open |

`EnemyCombat.physics_update()` calls:

```text
enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
```

When the navigation target and the enemy have the same horizontal position,
`look_at()` cannot build a basis and logs:

```text
ERROR: Node origin and target are in the same position, look_at() failed.
```

The error can repeat every physics frame. It is most likely when the navigation
path has no useful next point, the agent is already at the target, or navigation
is missing. `EnemyWindup` has a similar `look_at` toward the player.

**Impact:** Log spam, console noise, and an enemy that cannot face its target.
This is the first error most new enemy rooms will produce.

**Workaround:** Ensure the room has a baked navigation mesh and the agent is not
standing on its target point. Guard the direction before calling `look_at` in a
future fix.

**Related:** [NP-049](#np-049-navigation-is-baked-only-in-the-three-bat-rooms),
[Enemies](enemies.md#navigation).

---

## NP-031: Changing max health does not heal

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Stats / UI |
| Evidence | **Source** |
| Status | Open |

`HealthComponent._on_stats_changed()` clamps current health to the new maximum
after every stat rebuild, so unequipping no longer leaves health above the
maximum. Equipping still does not heal.

- Equipping +2 max health while at full health leaves current health unchanged,
  so the HUD immediately shows two missing segments.
- The HUD rebuilds its segment count but does not adjust health.

**Impact:** Health items feel like they damage the player on equip. Health can be
at a lower value than the new maximum.

**Workaround:** Unequip health items only when already missing health, or accept
the missing segments.

**Related:** [NP-015](#np-015-only-four-player-stats-affect-gameplay),
[Save and stats](save-and-stats.md).

---

## NP-041: HealthComponent assumes stats and a direct-child layout

| | |
| --- | --- |
| Severity | **Low** |
| Area | Combat components |
| Evidence | **Source** |
| Status | Open |

`HealthComponent` looks for a `StatsComponent` among its parent's children and
uses it without checking that one was found. `HealthComponent.find_on()` only
searches direct children of the damaged body. A character with a nested health
component, or a body with a health component but no stats, errors at runtime.

**Impact:** The component only works with both components as direct children, as in
the player, enemy and prop scenes. A nested rig will fail.

**Workaround:** Keep the `HealthComponent` and a `StatsComponent` as direct
children of the character, matching the player and enemy scenes.

**Related:** [NP-044](#np-044-legacy-hitboxhurtbox-damage-path-is-broken),
[Combat](combat.md).

---

## NP-051: There is no aim indicator or interaction text

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI / UX |
| Evidence | **Source + reproduced** |
| Status | **Partially resolved** |

The player aims with the mouse and the camera math, but there is no cursor
reticle, aim arrow, attack arc, or range indicator. The source has a `TODO: aim
arrow`.

Interaction now shows contextual text such as "Pick up Sword", "Open treasure
chest", or "Browse wares". When areas overlap, the system chooses by priority
and then distance, but it does not show the alternate targets.

**Impact:** Aiming still lacks an indicator; overlapping interactables can still
hide lower-priority choices.

**Workaround:** Use the contextual prompt and watch the swing sprite to judge
aim direction.

**Related:** [Player](player.md), [UI](ui.md#interaction).

---

**Enemies and content**

## NP-019: Rings are unobtainable

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / content |
| Evidence | **Source + resource** |
| Status | **Fixed** |

The Health Ring (`id = 4`) and Attack Ring (`id = 5`) are stackable
`EquipmentData` resources and are now included in the treasure chest's 14-item
loot table. The chest UI presents their icons even though the rings have no 3D
pickup model.

**Resolution:** Both rings can be selected from a treasure chest. They still
have no 3D model for a hand-placed pickup or equipped appearance.

**Update 2026-11-16:** both ring items were deleted. Rings are now `RingData`
sold in the hub's ring shop, with levels and five ring slots; see
[Rings](rings.md).

**Related:** [NP-009](#np-009-treasure-table-has-eleven-items-but-the-room-spawns-one),
[Inventory](inventory.md).

---

## NP-025: There is no shop

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Content / economy |
| Evidence | **Source + resource** |
| Status | **Partially resolved** |

The hub now has a stock-backed `ShopPanel`: the shopkeeper opens it, the player
can buy configured items with saved cash, and successful purchases save. There
is still no shop room resource or scene, and the weighted room roll never
returns `SHOP`. Selling and item upgrades are also absent.

**Impact:** The hub shop can convert cash into its configured items, but the
generated shop-room type and broader economy are unfinished.

**Next step:** Add a `SHOP` `RoomData` and scene, and include the type in the
weighted room schedule if a run-based shop is desired.

**Related:** [NP-029](#np-029-cash-ownership-is-split-and-breaks-startup),
[NP-039](#np-039-boss-elite-and-shop-rooms-have-no-encounters).

---

## NP-042: Enemies added after room ready are not counted

| | |
| --- | --- |
| Severity | **Low** |
| Area | Room clearing |
| Evidence | **Source** |
| Status | Open |

`BaseRoom._ready()` counts descendants of class `Enemy` once and connects their
`killed` signals. An enemy spawned later (summon, wave, delayed activation) is
not counted and its death does not affect `enemies_remaining`. A room with no
enemies at ready clears immediately, even if an enemy is added a moment later.

**Impact:** Wave spawning, summons, and delayed encounters require changing the
room-clear logic.

**Workaround:** Place all enemies in the scene before it loads.

**Related:** [NP-003](#np-003-most-run-rooms-are-empty),
[Adding a room](guides/adding-rooms.md).

---

**NP-049** (navigation meshes) is listed once under
[Rooms and doors](#np-049-navigation-is-baked-only-in-the-three-bat-rooms)
because it affects both content and enemy behaviour.

---

**Items and inventory**

## NP-017: Save omits volatile state and stack data

| | |
| --- | --- |
| Severity | **High** |
| Area | Save / inventory |
| Evidence | **Source** |
| Status | **Partially resolved** |

The save stores base stats, cash on `PlayerStats.cash`, equipped item IDs and
their per-instance rolls (`item_rolls`), ring levels/slots, and play time. It
still omits:

- current health;
- run active flag, depth, and current room;
- bag contents and bag item rolls (storage is not saved);
- item quantities (restored items become quantity 1);
- per-item `bonus_stats` and affixes;
- cooldowns;
- kill and run statistics (the fields exist but are never populated).

**Impact:** Equipped items and their rolled stats survive a reload; bag items do
not. Reloading always heals the player to full, and run progress is lost.

**Workaround:** Keep rolled items equipped or in the room, and save only after
arranging equipment. Do not rely on bag persistence or stack quantities. See
[Save and stats](save-and-stats.md).

**Related:** [NP-022](#np-022-a-restore-can-create-invisible-bag-slots),
[NP-029](#np-029-cash-ownership-is-split-and-breaks-startup),
[NP-030](#np-030-kill-and-run-statistics-never-update).

---

## NP-018: Hub pickups respawn and duplicate items can be farmed

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / hub |
| Evidence | **Source** |
| Status | **Fixed**: the new hub has no item pickups |

The old hub scene contained 12 static `ItemPickup` nodes. The hub is recreated from
the scene after death and on every game-scene load, so the pickups return even if
the inventory already contains those items. There is no per-item taken flag and
no save record of hub pickups.

Because duplicate non-stackable items fill the 16-slot bag, repeated farming has
limited value, but it is still possible. Rings, if added to the hub, would stack
up to 9999.

**Impact:** Item scarcity is not enforced. The hub is a free item dispenser on
every reload.

**Workaround:** None; ignore extra pickups.

**Related:** [NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[NP-019](#np-019-rings-are-unobtainable).

---

## NP-021: Inventory drag and drop is incomplete

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Inventory UI |
| Evidence | **Source** |
| Status | Open |

`SlotWidget` supports drag payloads and drop previews, but `InventoryPanel._collect_slots()`
connects `dropped_on` and `secondary_pressed` only for **bag** slots. Gear slots
connect only primary click, hover, and unhover.

Actual behaviour:

- bag ↔ bag drag exchanges items;
- bag → gear drag does nothing;
- gear → bag drag does nothing;
- gear → gear drag does nothing;
- right-click on a gear slot does nothing;
- left-click equip/unequip works.

The tooltip still says `Drag Move` for bag items and does not mention right-click
dropping.

**Impact:** The UI advertises drag-and-drop but only supports a narrow case. A
player can easily think an item is stuck.

**Workaround:** Use left click to equip/unequip and right-click only on bag
items to drop.

**Related:** [NP-032](#np-032-inventory-feedback-is-hidden-in-the-debug-console),
[UI](ui.md#inventory-panel).

---

## NP-022: A restore can create invisible bag slots

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Save / inventory |
| Evidence | **Source** |
| Status | Open |

`InventoryManager.restore_from_ids()` resizes storage to
`max(16, stored.size())`. The inventory panel always renders exactly 16 bag
slots. If a save contains more than 16 stored IDs (hand-edited, migrated, or
produced by a future larger bag), the extra items exist in storage indices 16+
with no widget. They cannot be selected, equipped, or dropped through the UI.

The reverse also matters: items restored at indices 16+ are counted by
`_is_storage_full()` and can block new pickups invisibly.

**Impact:** Silent item limbo. The bag appears to have space but behaves as full,
or contains items the player cannot see.

**Workaround:** Keep stored IDs at 16 or fewer. Regenerate the save if it has
more.

**Related:** [NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[NP-021](#np-021-inventory-drag-and-drop-is-incomplete).

---

## NP-032: Inventory feedback is hidden in the debug console

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Inventory UI |
| Evidence | **Source** |
| Status | Open |

`InventoryManager` emits `inventory_rejected(reason)` for invalid slots and a
full bag. `InventoryPanel` connects it to `_on_rejected()`, which calls
`DebugUI.print()`. `ItemPickup` also reports a full bag only through `DebugUI`.
`GameUI.inventory_full()` is a print-only method with no caller.

The debug console starts hidden. A player who fails to pick up an item or equip
into a full bag gets no visible feedback.

**Impact:** Items appear to be ignored, and the player cannot tell whether the
bag is full, the slot is wrong, or the pickup is broken.

**Workaround:** Open the debug console (Section key) and read the log.

**Related:** [NP-021](#np-021-inventory-drag-and-drop-is-incomplete),
[UI](ui.md#debug-console).

---

## NP-033: Item registry ignores .res and keeps the first duplicate ID

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / registry |
| Evidence | **Source + reproduced** (startup count 12) |
| Status | Open |

`ItemRegistery` recursively scans `Resources/Items/` and loads only files whose
extension is `.tres`. `.res` items are ignored. `register()` rejects empty IDs
and duplicate IDs, but for duplicates it pushes a warning and keeps the first
one encountered. Directory order is not stable.

An item outside `Resources/Items/` is also invisible to the registry, even if a
pickup references it directly. Pickups work because they hold the resource
directly, but a save restore by ID will not find it.

**Impact:** A renamed/re-exported item can disappear from saves; a duplicate ID
can load the wrong item depending on filesystem order.

**Workaround:** Use unique IDs, `.tres`, and keep all items under
`Resources/Items/`. Check the startup count and warnings.

**Related:** [NP-048](#np-048-room-and-item-registry-order-is-filesystem-dependent),
[Inventory](inventory.md#the-item-registry).

---

## NP-034: Stat sheet and tooltip labels are misleading

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI / stats |
| Evidence | **Source** |
| Status | Open |

`CharacterStats.PERCENT_KEYS` includes `move_speed` and `crit_chance`, so both
are formatted with `%+0.1f%%`. Move speed is a flat value (10 base, +2 from
Shoes), not a percentage. The stat sheet and tooltips therefore show `+10.0%`
for a speed of 10.

The sheet also has `Iframes` and `Lifesteal` rows with `visible = false`, so
those bonuses never appear in the sheet, even though item tooltips can show life
steal. `stance`, `windup_time`, and `recovery_time` now exist in
`CharacterStats.stat_names()` but have no sheet row. The `Loadout` label is
never written.

**Impact:** Players cannot trust the numbers. A flat speed bonus looks like a
percentage, and five stats have no visible row.

**Workaround:** Read the raw item resource in the editor for exact values.

**Related:** [NP-015](#np-015-only-four-player-stats-affect-gameplay),
[UI](ui.md#inventory-panel).

---

## NP-035: Equipment has no visible model

| | |
| --- | --- |
| Severity | **Low** |
| Area | Items / presentation |
| Evidence | **Source** |
| Status | **Partially resolved** |

`EquipmentVisuals` attaches `ItemData.model` by slot (see
[How worn items are shown](guides/adding-items.md#how-worn-items-are-shown)). Rigged chest,
legs and shoes bend with the skeleton; hats sit where they were modelled (since 2026-12-02); held items use their visual
profile. Still open: the chestplate, leather armor and belt have no rig yet, so they are
fixed to one bone and do not bend; only one hat is shown (no stacking yet).

**Impact:** Unrigged worn items look stiff while the player moves.

**Workaround:** None needed; they get rigs from the art side.

**Related:** [NP-014](#np-014-weapondata-is-unused),
[Inventory](inventory.md).

---

## NP-043: Item effects are declared but never executed

| | |
| --- | --- |
| Severity | **High** |
| Area | Items / combat |
| Evidence | **Source** |
| Status | Open |

**Partly fixed on `StrategySystem`.** `ItemEffect` is gone. Items carry
`strategies: Array[Strategy]`; `StatBonusStrategy` is run by the player's
`StatsComponent`, and `AttackStrategy`/`AttackTrailStrategy` run on spawned
attacks. Per-instance random stat rolls are applied by
`InventoryItem.get_strategies()`. On-hit effect strategies are not built, and
`InventoryItem.bonus_stats` (affixes) is still merged only for tooltips.

**Impact:** Fixed and rolled stat changes work. On-hit effects do not.

**Workaround:** Use `StatBonusStrategy` for the stats gameplay reads; use
`AttackStrategy` for attack appearance or per-hit damage changes.

**Planned fix:** attack strategies in the [stats plan](stats-plan.md), kept in the
same `StatsComponent`.

**Related:** [NP-014](#np-014-weapondata-is-unused),
[NP-015](#np-015-only-four-player-stats-affect-gameplay),
[Stats roadmap](stats-plan.md).

---

## NP-044: Legacy hitbox/hurtbox damage path is broken

| | |
| --- | --- |
| Severity | **Low** |
| Area | Combat components |
| Evidence | **Source** |
| Status | **Dormant** |

`HurtboxComponent.take_damage(attack)` calls
`health_component.damage(attack)`, but `HealthComponent` has no `damage()`
method; it has `take_damage(amount)`. `HitboxComponent` creates an `Attack` and
passes it to that broken path. The current characters do not use these
components for damage; the live path is `Attack` → `HealthComponent`.

**Impact:** Any scene that re-enables the old hitbox/hurtbox path will error or
fail to deal damage. The scenes remain in the project and can mislead content
authors.

**Workaround:** Use the `Attack` area path, not `HitboxComponent`/`HurtboxComponent`.

**Related:** [Combat](combat.md).

---

## NP-045: Inventory sort, loadout, and cooldown UI are dead code

| | |
| --- | --- |
| Severity | **Low** |
| Area | Inventory UI |
| Evidence | **Source** |
| Status | **Open** |

- The **Sort** button has `visible = false` and no connection.
  `InventoryManager.sort_in_place()` exists but is never called.
- The **Loadout** label is collected but never assigned.
- Slot cooldown overlays are implemented, but no item calls
  `InventoryItem.start_cooldown()`, and `_cooldown_total` is a fixed 1.0 s
  unrelated to any item.
- `GameUI.inventory_full()` is never called.

**Impact:** UI code and manager methods imply features that are not reachable.
The "sort button traps the inventory" bug from the old notes is no longer
reproducible because the button is hidden.

**Workaround:** None; the features are unavailable.

**Related:** [UI](ui.md#inventory-panel),
[Inventory](inventory.md#inventorymanager).

---

**UI and input**

## NP-005: Pause and inventory overlays can desynchronise

| | |
| --- | --- |
| Severity | **High** |
| Area | UI / pausing |
| Evidence | **Source** |
| Status | Open |

`PauseMenu.toggle_pause()` flips `visible` and `SceneTree.paused` together.
`GameUI.show_inventory_panel()` / `hide_inventory_panel()` also set `paused`
directly. Neither checks the other overlay.

Reproducible sequences from the code:

1. Open inventory (`paused = true`).
2. Press `Esc`: pause menu becomes visible, `paused` flips to `false`.
   The game runs with both overlays open.
3. Press `Tab`: inventory hides, `paused` is set to `false` (already false).
   The pause menu stays visible over a running game.
4. Press `Esc`: pause menu hides, `paused` flips to `true`.
   The game is frozen with no menu visible.

Similar sequences work in the opposite order.

**Impact:** The game can be left frozen without a visible menu, or running behind
a pause menu. The player may need to restart.

**Workaround:** Use only one overlay at a time. Close the inventory before
pressing `Esc`. If trapped, press `Esc`/`Tab` until the state recovers or reload
the scene.

**Related:** [NP-020](#np-020-attack-and-despawn-timers-expire-while-paused),
[UI](ui.md#pause-menu).

---

## NP-023: Debug console cheats ship enabled

| | |
| --- | --- |
| Severity | **High** |
| Area | Debug / input |
| Evidence | **Source + reproduced** |
| Status | Open |

`DebugUI` starts hidden, but the cheats are compiled into normal builds:

- `Player._unhandled_input()`: when `DebugUI.visible`, `E` adds `+1` to
  `max_health` and prints the total.
- `Enemy._physics_process()`: when `DebugUI.visible`, `E` emits `killed` and
  `queue_free()` for every loaded enemy, bypassing death state, cash, and
  animation.

`E` is also the normal interact key, so a visible console changes interaction
behaviour. The console toggle is physical keycode 167 (`KEY_SECTION`, `§`), not
the backtick key many players will try.

There is no developer build flag, password, or disabled-in-release check.

**Impact:** A player who finds the console can kill rooms and permanently raise
max health for the session (and save it).

**Workaround:** Keep the console hidden; do not press `E` while it is visible.

**Related:** [UI](ui.md#debug-console),
[getting started](getting-started.md#debug-behaviours-that-ship-with-the-build).

---

## NP-026: Settings are inert

| | |
| --- | --- |
| Severity | **Low** |
| Area | Settings / UI |
| Evidence | **Source** |
| Status | Open |

Both Settings buttons call `DebugUI.print("No Settings Yet")` and open nothing.
`SettingsManager` writes `user://settings.cfg` with hardcoded
`master_volume = 0.8` and `fullscreen = true`, reads them back, and does nothing
with the values. There is no audio bus, display, or input rebinding UI.

**Impact:** The menu promises settings that do not exist. The config file can
mislead users into thinking a change was applied.

**Workaround:** None.

**Related:** [UI](ui.md#main-menu),
[Save and stats](save-and-stats.md#settings).

---

**NP-036** (doors spawned on the player) is listed once under
[Rooms and doors](#np-036-doors-spawned-on-the-player-do-not-activate-until-re-entered).

---

**Save and data**

## NP-027: One hardcoded save slot and no load option

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Save / UX |
| Evidence | **Source** |
| Status | Open |

`Player._ready()` calls `SaveManager.load_game(1)`. The pause menu calls
`SaveManager.save_game(1)`. `SaveManager` accepts a slot argument, but both call
sites hardcode `1`. There is no slot picker, no load button, no new-game option,
and no "continue" distinction.

The main menu's Play button always loads the same file. Deleting the file starts
a fresh character; there is no in-game way to do that.

**Impact:** Only one character can exist. Players cannot keep multiple runs or
recover an older save without manipulating the filesystem.

**Workaround:** Back up `user://save_slot_1.tres` manually before experimenting.

**Related:** [NP-028](#np-028-a-version-mismatch-discards-the-save),
[NP-052](#np-052-save-errors-have-no-user-facing-feedback).

---

## NP-028: A version mismatch discards the save

| | |
| --- | --- |
| Severity | **High** |
| Area | Save |
| Evidence | **Source** |
| Status | **Partially resolved** |

`SaveManager.load_game()` compares the file's `version` against
`SaveGame.CURRENT_VERSION` (currently **8**). A **newer** file is discarded with
a warning and the player stays on scene defaults. An **older** file goes through
`SaveMigration.migrate()`:

- v6 → v7 converts the old equipped/storage arrays to slot-keyed IDs;
- v7 → v8 is a no-op that leaves `item_rolls` empty, so old items keep their
  authored stats instead of being rerolled.

There is no backup and no user prompt. The next save overwrites the old file.

**Impact:** Updating to a build with a newer save schema discards the save unless
the player backs it up. Older v6/v7 saves load, but bag contents and volatile
state are still lost.

**Workaround:** Copy `user://save_slot_1.tres` before changing
`CURRENT_VERSION` or opening a build with a different version.

**Related:** [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option),
[Save and stats](save-and-stats.md#version-gate).

---

## NP-029: Cash ownership is split and breaks startup

| | |
| --- | --- |
| Severity | **High** |
| Area | Save / economy |
| Evidence | **Source + reproduced** (headless startup) |
| Status | **Fixed** |

Cash is stored on `PlayerStats.cash`. `Player.get_cash()`, `add_cash()`,
`spend_cash()`, and the save hooks use that saved base sheet; there is no
duplicate `Player.cash` field or `StatsComponent.cash` access. The current
headless project boot succeeds.

**Resolution:** The single-source cash migration is complete. A full shop
purchase flow remains a separate missing feature.

**Related:** [NP-025](#np-025-there-is-no-shop),
[NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[Save and stats](save-and-stats.md).

---

## NP-030: Kill and run statistics never update

| | |
| --- | --- |
| Severity | **Low** |
| Area | Statistics |
| Evidence | **Source** |
| Status | Open |

`GameManager` has `enemies_killed_amount`, `enemies_killed_dict`, and an
`enemies_killed()` method. Nothing calls `enemies_killed()`. `GameData` has
`runs_beaten`, but nothing writes it. Save/load copies these fields, so they are
always 0/empty.

**Impact:** Lifetime statistics are placeholders and cannot be used for unlocks,
records, or UI.

**Workaround:** None.

**Related:** [NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[Save and stats](save-and-stats.md).

---

## NP-052: Save errors have no user-facing feedback

| | |
| --- | --- |
| Severity | **Low** |
| Area | Save / UX |
| Evidence | **Source** |
| Status | Open |

`SaveManager.save_game()` returns a boolean, but `PauseMenu._on_quit_button_pressed()`
ignores it. `load_game()` prints a warning and returns `false`; the player
silently keeps defaults. A failed `ResourceSaver.save()` or a read-only
`user://` directory produces no UI.

**Impact:** A player can believe progress was saved when it was not. A
version-mismatched or missing save looks like a fresh character.

**Workaround:** Check the debug/engine output; verify the file exists after
quitting.

**Related:** [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option),
[NP-028](#np-028-a-version-mismatch-discards-the-save).

---

## NP-053: Loading runs on every player spawn and saving has no run checkpoint

| | |
| --- | --- |
| Severity | **High** |
| Area | Save / runs |
| Evidence | **Source** |
| Status | Open |

`Player._ready()` calls `SaveManager.load_game(1)`, so the save is loaded every
time a player is created: on game start, and on the scene reload after death.
`RunManager.end_run()` now calls `SaveManager.save_game()` before
`reload_current_scene()`; the pause menu also saves when quitting from the hub
with no run active. There is still no checkpoint or run-state save.

What survives a death is the last save made at `end_run()` or a hub quit. The
run itself is lost, and items picked up during the run are saved only by that
end-of-run snapshot. Anything changed after the last save is lost. Cash travels
with the snapshot as `PlayerStats.cash`.

**Impact:** "Lost on death" and "kept between runs" are decided by when the
player last quit, not by a rule. The run-item and ring plans in
[stats-plan.md](stats-plan.md) need a deliberate save point and run end.

**Workaround:** Quit to the menu from the hub after changing anything that should
be kept.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-017](#np-017-save-omits-volatile-state-and-stack-data),
[NP-040](#np-040-there-is-no-safe-way-to-leave-a-run).

---

## NP-054: Saved equipment is stored by slot enum number

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Save / inventory |
| Evidence | **Source** |
| Status | **Fixed** |

Current saves store equipped items in `PlayerStats.single_equipment_ids`, keyed by
the slot enum *name* (`HAND`, `HEAD`, `CHEST`, ...), not by array index. The
loader maps those keys with `_slot_from_key()` and validates the slot. Reordering
`EquipmentSlot.Type` no longer moves items between slots. Legacy v6 arrays are
converted by `SaveMigration`.

**Resolution:** Slot keys replaced positional arrays in v6→v7 migration and the
current v8 save format.

**Related:** [NP-028](#np-028-a-version-mismatch-discards-the-save).

---

## NP-055: Loading used to replace the player's stats object

| | |
| --- | --- |
| Severity | **Low** |
| Area | Save / UI |
| Evidence | **Source** |
| Status | **Fixed in the current worktree** |

`Player.load_from_save_data()` no longer replaces the `StatsComponent`. It
replaces only `stats.base` with the saved `PlayerStats`, restores item IDs, and
rebuilds. The HUD and inventory panel hold the long-lived `StatsComponent`, so
they see the rebuilt `stats.total` through `changed`.

The old implementation replaced `Player.stats` with a new `PlayerStats` object,
which would leave any later load showing stale numbers. That is no longer the
code path.

**Impact:** None in current play, provided loading continues to swap
`stats.base` rather than the component.

**Workaround:** Keep the component alive; load data into `base` and rebuild.

**Related:** [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option),
[Save and stats](save-and-stats.md).

---

## NP-056: The item registry holds separate copies of every item

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / save |
| Evidence | **Reproduced** (headless, branch `StrategySystem`, `e5e7fe2`) |
| Status | Open |

`ItemRegistery._scan()` loads each item with `ResourceLoader.CACHE_MODE_IGNORE`,
so the registry's `ItemData` objects are not the ones every other `load()` and
loot table returns. Items restored from a save come from the registry; items
picked up in a room come from the loot table.

Checked headless: the registry's Hat and the Hat loaded from its `.tres` are
different objects, and `InventoryItem.can_stack_with()` returns `false` for them.

**Impact:** Any check that compares `ItemData` by reference fails between a
saved item and the same item picked up later. Stacking is affected today; future
checks such as counting hats of one kind would be too.

**Workaround:** Compare items by `id`, not by reference.

**Related:** [NP-033](#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

---

## NP-057: "Stats" names four different things

| | |
| --- | --- |
| Severity | **Low** |
| Area | Save / stats naming |
| Evidence | **Source + resource** (branch `StrategySystem`, after C1) |
| Status | Open |

The word "stats" is used for four different things, which makes it hard to tell
what the player actually uses:

| Name now | What it really is |
| --- | --- |
| `player.stats` (`StatsComponent`) | The node that holds the stat sheets and applies items |
| `CharacterStats` | One sheet of stat numbers |
| `PlayerStats` / `SaveGame.player_stats` | The player's save record: a stat sheet, cash, and item ids |
| `average_skeleton.tres` | The player's starting sheet, under an unrelated name |

The player's `StatsComponent` points its `base` at `average_skeleton.tres`. That
file is a `PlayerStats`, so the starting sheet carries empty item-id fields that
only the save uses. The HUD's `player_stats` variable holds the `StatsComponent`.

**Impact:** No gameplay effect. Developers mix up the save record, the starting
sheet and the component, and look for the player's numbers in the wrong file.

**Fix:** Keep "stats" for the component and its sheets only:

1. Rename `PlayerStats` to `PlayerSaveData` (`player_save_data.gd`) and
   `SaveGame.player_stats` to `SaveGame.player`. It holds a `stats: CharacterStats`
   field plus the item ids instead of extending `CharacterStats`.
2. Rename `average_skeleton.tres` to `Resources/Characters/Player/player_stats.tres`
   and make it a plain `CharacterStats`, like `bat_stats.tres`.
3. Rename the HUD's `player_stats` variable to `stats`.

The rule is then: `X_stats.tres` is a character's starting sheet, `.stats` on a
character is its `StatsComponent`, and anything saved is `...SaveData`. Step 1
changes the save layout and touches `save_game.gd` and `SaveManager`, so agree
it with the save system's owner and bump `SaveGame.CURRENT_VERSION`.

**Related:** [Save and stats](save-and-stats.md),
[NP-055](#np-055-loading-used-to-replace-the-players-stats-object).

---

**Repository hygiene**

## NP-046: Main menu prints a hardcoded developer save path

| | |
| --- | --- |
| Severity | **Low** |
| Area | Debug output |
| Evidence | **Source** |
| Status | Open |

`main_menu.gd._ready()` prints:

```text
Save file location for kasper: /home/kasper/.local/share/godot/app_userdata/NumbersGoUp/
```

This is developer-specific, not derived from `OS.get_user_data_dir()`, and
appears on every boot and in headless logs.

**Impact:** Confusing output for anyone else; makes bug reports look
machine-specific.

**Workaround:** Ignore the line; use the real `user://` path from Godot.

**Related:** [getting started](getting-started.md#headless-boot).

---

## NP-047: A committed editor temp file remains

| | |
| --- | --- |
| Severity | **Low** |
| Area | Repository hygiene |
| Evidence | **Source** |
| Status | Open |

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is tracked. It is a Godot
editor temporary file, not a usable scene. It has no `.uid`, is not referenced,
and is easy to mistake for a deleted enemy scene.

**Impact:** Repository noise; a reader may think a Slime enemy exists or was
removed.

**Workaround:** Ignore it. Delete it in a cleanup commit if you are allowed to
change non-documentation files.

**Related:** [Conventions](conventions.md#repository-hygiene).

---

**NP-048** (filesystem-dependent registry order) is listed once under
[Rooms and doors](#np-048-room-and-item-registry-order-is-filesystem-dependent).

---

## NP-058: Tag loot pools are scaffolded but not implemented

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / loot |
| Evidence | **Source** |
| Status | Open |

`ItemData` exports `loot_tags`/`loot_weight`, `RoomData` exports
`loot_tags`/`loot_tags_match_all`/`loot_exclude_ids`, and
`ItemFactory.pick_room_items()` already branches on room tags. The registry side
is missing:

- `ItemRegistery.get_pool(aa, aas)` is a stub (`pass`) and returns `null`;
- `ItemRegistery.pick_weighted()` does not exist;
- there is no tag index;
- the registry still scans only `.tres`, in filesystem order.

Setting `loot_tags` on a room currently errors when the room clears.

**Workaround:** Use explicit `RoomData.loot_table` entries. Do not put
`loot_tags` on a room.

**Next step:** Implement the registry pool (sorted `.tres`/`.res` scan, tag
index, weighted selection) before authoring tags.

**Related:** [Inventory](inventory.md#automatic-loot-tags-scaffolded),
[Adding an item](guides/adding-items.md#b-tag-based-room-pools-scaffolded-not-usable).

---

## NP-059: The shop does not roll item stats

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / shop |
| Evidence | **Source** |
| Status | Open |

`ShopPanel` creates plain `InventoryItem.new(entry.item)` instances for the
tooltip preview and the purchase. Items with `stat_rolls` therefore have empty
`rolled_stats` when bought, and the preview is not the instance that is
purchased.

Chest and pickup paths already use `ItemFactory.create()`; save v8 restores
equipped rolls.

**Workaround:** Test random stats through chests or pickups, not the shop.

**Next step:** Cache one `ItemFactory.create(entry.item)` per offer and use that
instance for both `show_preview()` and `acquire_item()`.

**Related:** [Inventory](inventory.md#hub-shop),
[Adding an item](guides/adding-items.md#c-shop).

---

## NP-060: Explicit room loot selection is biased

| | |
| --- | --- |
| Severity | **Low** |
| Area | Loot / rooms |
| Evidence | **Source** |
| Status | Open |

`ItemFactory.pick_room_items()` shuffles an explicit `loot_table` with:

```gdscript
var j := roll_rng.randi_range(0, 1)
```

This is a Fisher–Yates shuffle, but `j` must be in `[0, i]`. With the current
code most entries never move and chest/pickup offers are biased toward the first
authored entries.

**Fix:** Use `roll_rng.randi_range(0, i)`.

**Related:** [Adding a room](guides/adding-rooms.md#7-loot-optional),
[Inventory](inventory.md#itemfactory).

---

## NP-061: Rooms without loot warn on every clear

| | |
| --- | --- |
| Severity | **Low** |
| Area | Loot / rooms |
| Evidence | **Source** |
| Status | Open |

`BaseRoom._spawn_room_loot()` calls `ItemFactory.pick_room_items()` for every
room. Combat, elite, and boss rooms normally have an empty `loot_table` and no
`loot_tags`, so the result is empty and the room calls
`push_warning("Loot table is empty!")` on every clear.

**Fix:** Return early when both `loot_table` and `loot_tags` are empty; only warn
when loot was configured but the selection returned nothing.

**Related:** [Run generation](run-generation.md#loot-and-item-rolls),
[Adding a room](guides/adding-rooms.md#7-loot-optional).

---

## NP-062: A character with stance 0 is staggered by every hit

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat |
| Evidence | **Reproduced** |
| Status | Open |

`HealthComponent` staggers when `_stance_damage >= stance`, and `0 >= 0` is true, so a
hit with a stance multiplier of 0 (a bleed tick, a pulse) still staggers. Every enemy
and the training dummy have at least 1 for this reason, but the `CharacterStats`
default is 0 and the player has 0: a bleed on the player staggers on every tick
(4 of 4 in a test). Nothing bleeds the player yet. A new enemy made without setting
`stance` has the same problem.

**Fix:** Only check for a stagger when `stance_multiplier > 0`, or give the player 1.

**Related:** [Combat](combat.md#stance), [Conditions](conditions.md).

---

## NP-063: Move speed 0 breaks the player model

| | |
| --- | --- |
| Severity | **Low** |
| Area | Player animation |
| Evidence | **Reproduced** |
| Status | Open |

`PlayerAnimation` divides the velocity by `total.move_speed`. At exactly 0 the walk blend
becomes NaN, the pose breaks and the log floods. No item can do it alone.

**Fix:** Divide by `maxf(total.move_speed, ...)`.

**Related:** [Player](player.md#animation).

---

## NP-064: The player's visual centre is at the feet

| | |
| --- | --- |
| Severity | **Low** |
| Area | Effects |
| Evidence | **Reproduced** |
| Status | Open |

`Character.get_visual_center()` returns the player's feet (0 m up), so anything placed with
it, such as a bleed (`visual_fits_body`) or a crit crackle, would appear on the floor.
Enemies and the dummy are right.

**Fix:** Measure the collision shape, or override it for the player.

**Related:** [Effects](effects.md).

---

## NP-065: Combat 08's halberd uses a deleted material

| | |
| --- | --- |
| Severity | **Low** |
| Area | Rooms |
| Evidence | **Reproduced** |
| Status | Open |

`Assets/Materials/spear.tres` was deleted in `5dc627a`, but the old
`Assets/3D/asset_scenes/halberd.tscn` still references it and combat room 08 has that scene
placed. It loads with an error, without its material. The Halberd item uses another
scene (`weapons/halberd.tscn`) and is fine.

**Fix:** Point the room at `weapons/halberd.tscn`.

**Related:** [Adding a room](guides/adding-rooms.md).

---

## NP-066: The wizard attacks from beyond its outer range

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Enemies |
| Evidence | **Reproduced** |
| Status | Open |

With `attack_lifetime` 1.5 the wizard reaches 28.9 m, more than its 18 m
`position_outer_range`. Attacks are checked before distance, so beyond 18 m it stands and
shoots instead of coming closer, and it retreats to 17-26 m, possibly off-screen.

**Fix:** An `attack_lifetime` of at most 0.85 (17.2 m), if the long shots are not wanted.

**Related:** [Enemies](enemies.md#retreat).

---

## NP-067: The health bar has no width limit and its documentation is out of date

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI |
| Evidence | **Reproduced** |
| Status | Open |

The HUD bar grows with max health without a limit: 30 health is 928 px of cells.
[UI](ui.md) and [Rings](rings.md) describe an earlier version that stopped at half the
screen, and name a scene, a script and functions that no longer exist.

**Fix:** Shrink the cells past a width, and rewrite the two sections.

**Related:** [UI](ui.md#health-bar).

---

## Behaviours that are missing but intentional

Some gaps are not defects; they are simply not built yet. They are listed here
so the register does not imply the code is broken:

- no complete music/audio coverage (the audio manager and some sound effects exist);
- no controller rebinding or glyph editor (device switching, aiming, and UI navigation work);
- no localization;
- no accessibility options;
- no pause-time settings menu;
- no minimap or objective UI;
- no generated shop room, selling, item upgrades, or meta-progression (the hub shop works);
- no dedicated boss character or bespoke elite encounter (gargoyle ranged enemies exist);
- no victory state;
- no run save/resume.

These are tracked by the relevant feature entries above, not as separate bugs.

---

## Older documentation claims that are obsolete

The previous docs described a different build. These claims are **not** current:

| Old claim | Current source |
| --- | --- |
| Attack is bound to a nonexistent device and cannot fire | Left mouse button, `device = -1`, works |
| `HealthComponent` does not apply damage and nothing can die | Damage and death work for player and bat |
| There is no inventory UI | Inventory, equipment, tooltips, and equip/unequip work |
| The debug console is visible by default | Hidden (`visible = false`) |
| Save version is 4 | Save version is **8**; v6/v7 saves migrate, newer saves are discarded |
| Project is on `Inventory` at `db7773e` | Current branch/commit are read from Git; this register avoids pinning to a snapshot |
| Enemies were removed from every room | Combat, elite, and boss rooms have dynamic spawn areas; selected rooms also contain gargoyles |
| Combat rooms use `SpawnPosition` and spawn the player at the origin | All current rooms use `SpawnPoint` |
| There is no loot | Treasure room spawns a chest with three choices by default; hub has no free pickups |
| The run reaches a boss and ends | Ten-room floor cycle, boss, post-boss treasure, then next floor; no terminal win state |

Where the source and a document disagree, the source wins. Update the document
or add a new `NP-###`; do not silently change the code to match stale prose.

---

## Reporting a new issue

1. Reproduce it in the full game, not only in an isolated scene.
2. Note branch and commit (`git rev-parse --short HEAD`).
3. State whether it is source-only or reproduced.
4. Give it the next free `NP-###` and a heading of the form
   `## NP-053: Short title`.
5. Add it to the appropriate group in the summary.
6. Link the affected guide or system page.
7. Do not renumber existing entries; links depend on the headings.

For diagnostics and a guided report, see the `report` skill if it is available
in the working environment.

*China #1*
