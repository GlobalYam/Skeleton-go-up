# Known problems

This is the current open-issue register. It was audited against the source in
December 2026. Solved entries have been removed rather than kept as historical
**Fixed** notes, so the `NP-###` sequence has gaps. Do not renumber or reuse a
removed ID; add new issues at the end.

The register covers defects, missing features, content gaps, misleading UI, dead
code, and constraints that will affect the next person adding content. Each entry
has a stable ID, severity, area, evidence, current effect, and a workaround or
next step.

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
| **Reproduced** | Confirmed by running the project |
| **Source** | Confirmed by reading the current script/scene/resource |
| **Source + resource** | Confirmed by both code and a `.tscn`/`.tres` inspection |

### Status

| Status | Meaning |
| --- | --- |
| **Open** | The issue is current |
| **Partially resolved** | A related problem was fixed, but part of the issue remains |
| **Dormant** | The code is unreachable in normal play but may matter if reused |

---

## Summary

| Area | Open IDs |
| --- | --- |
| Runs and progression | [NP-001](#np-001-no-run-save-or-resume), [NP-002](#np-002-no-terminal-win-state), [NP-040](#np-040-there-is-no-save-and-quit-or-direct-return-to-hub), [NP-053](#np-053-loading-runs-on-every-player-spawn-and-runs-have-no-checkpoint) |
| Rooms and doors | [NP-006](#np-006-combat-room-05-has-only-one-door), [NP-036](#np-036-doors-activated-on-the-player-do-not-trigger-until-re-entered), [NP-038](#np-038-room-pool-is-runtime-scanned-and-includes-the-hub), [NP-048](#np-048-room-pool-order-is-filesystem-dependent), [NP-050](#np-050-runmanager-keeps-unused-state) |
| Combat and stats | [NP-011](#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames), [NP-015](#np-015-defense-i-frames-and-life-steal-are-still-unused), [NP-020](#np-020-death-and-effect-timers-expire-while-paused), [NP-024](#np-024-enemy-windup-can-spam-look-at-errors), [NP-031](#np-031-changing-max-health-does-not-heal), [NP-041](#np-041-healthcomponent-assumes-a-direct-child-layout), [NP-051](#np-051-there-is-no-mouse-aim-indicator), [NP-062](#np-062-a-character-with-stance-0-is-staggered-by-every-hit), [NP-063](#np-063-move-speed-0-breaks-the-player-model), [NP-066](#np-066-the-wizard-attacks-from-beyond-its-outer-range), [NP-067](#np-067-the-health-bar-has-no-width-limit), [NP-068](#np-068-the-graphics-device-was-lost-during-combat), [NP-073](#np-073-attack-size-grows-too-fast), [NP-074](#np-074-crit-multiplier-does-nothing-on-most-items), [NP-079](#np-079-the-grunge-pants-stop-the-player-from-dashing) |
| Enemies and content | [NP-039](#np-039-boss-and-elite-rooms-lack-unique-encounters), [NP-042](#np-042-enemies-added-after-room-ready-are-not-counted), [NP-044](#np-044-legacy-hitboxhurtbox-damage-path-is-broken), [NP-071](#np-071-the-big-boss-is-too-easy-to-kite), [NP-072](#np-072-3d-sounds-are-heard-from-the-camera-not-the-player) |
| Items and inventory | [NP-017](#np-017-save-omits-storage-and-volatile-state), [NP-025](#np-025-there-is-no-run-shop-room-or-selling), [NP-032](#np-032-inventory-failure-feedback-is-hidden), [NP-033](#np-033-item-registry-drops-duplicate-ids-and-external-items), [NP-034](#np-034-some-stats-are-missing-or-misformatted-in-the-ui), [NP-059](#np-059-the-shop-does-not-roll-item-stats) |
| UI and input | [NP-023](#np-023-debug-console-cheats-ship-enabled), [NP-026](#np-026-pixel-filter-setting-is-a-no-op), [NP-051](#np-051-there-is-no-mouse-aim-indicator), [NP-067](#np-067-the-health-bar-has-no-width-limit), [NP-069](#np-069-drawing-a-rings-picture-logs-material-is-null) |
| Save and data | [NP-001](#np-001-no-run-save-or-resume), [NP-017](#np-017-save-omits-storage-and-volatile-state), [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option), [NP-028](#np-028-a-version-mismatch-discards-the-save), [NP-030](#np-030-kill-and-run-statistics-never-update), [NP-031](#np-031-changing-max-health-does-not-heal), [NP-052](#np-052-save-errors-have-no-user-facing-feedback), [NP-053](#np-053-loading-runs-on-every-player-spawn-and-runs-have-no-checkpoint), [NP-057](#np-057-stats-names-four-different-things) |
| Repository hygiene | [NP-046](#np-046-main-menu-prints-a-hardcoded-developer-save-path), [NP-047](#np-047-tracked-editor-temp-files-remain), [NP-075](#np-075-the-items-worktree-still-holds-the-item-text-rework) |

---

**Runs and progression**

## NP-001: No run save or resume

| | |
| --- | --- |
| Severity | **Critical** |
| Area | Progression / save |
| Evidence | **Source + reproduced** (death reloads the last save) |
| Status | Open |

`SaveManager` writes base stats, cash, equipped item IDs and rolls, ring levels
and slots, unlocked weapon IDs, play time, and statistics. It does not write
current health, run depth, the current room, or whether a run is active.

Death clears the run inventory before `RunManager.end_run()` saves, so the
end-of-run snapshot preserves cash, rings, unlocked weapons, and a weapon taken
from the hub rack, but not items picked up during the run. `Player._ready()`
always loads save slot 1.

There is no checkpoint, autosave, suspend, or resume path. A run is a single
session.

**Impact:** A run cannot be resumed after death, a crash, or closing the game.
Progress since the last save is lost.

**Workaround:** Treat each run as disposable. Save from the pause menu in the hub
before starting a run.

**Related:** [NP-017](#np-017-save-omits-storage-and-volatile-state),
[NP-040](#np-040-there-is-no-save-and-quit-or-direct-return-to-hub),
[NP-053](#np-053-loading-runs-on-every-player-spawn-and-runs-have-no-checkpoint),
[Save and stats](save-and-stats.md).

---

<a id="np-002-boss-repeats-forever-and-there-is-no-win-state"></a>

## NP-002: No terminal win state

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / content |
| Evidence | **Source** |
| Status | Open |

`RunManager` schedules the boss at `rooms_per_floor` (default 10), then one or
more post-boss treasure rooms, then the next floor. There is no victory check,
win screen, or run summary, so the cycle repeats indefinitely.

`GameData.runs_beaten` exists but is never written. `RunManager.max_depth` is an
unused export; the current floor transition is `DoorPortal.is_floor_exit`.

**Impact:** The player has no completion state or final goal.

**Workaround:** Treat a boss/floor cycle as a milestone.

**Related:** [NP-039](#np-039-boss-and-elite-rooms-lack-unique-encounters),
[NP-040](#np-040-there-is-no-save-and-quit-or-direct-return-to-hub).

---

## NP-040: There is no save-and-quit or direct return to hub

| | |
| --- | --- |
| Severity | **High** |
| Area | Runs / UX |
| Evidence | **Source** |
| Status | Partially resolved |

The pause menu now warns before quitting a run and calls
`RunManager.abandon_run()`, which ends the run without saving and returns to the
main menu. Play then opens the hub again.

There is still no save-and-quit, direct return-to-hub, or way to leave a run
without discarding unsaved progress.

**Impact:** Players cannot take a break, change equipment in the hub, or leave a
bad run without losing progress made during it.

**Workaround:** Finish the session or accept the loss.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-053](#np-053-loading-runs-on-every-player-spawn-and-runs-have-no-checkpoint).

---

## NP-053: Loading runs on every player spawn and runs have no checkpoint

| | |
| --- | --- |
| Severity | **High** |
| Area | Save / runs |
| Evidence | **Source** |
| Status | Open |

`Player._ready()` loads save slot 1 every time a player is created: on game
start and on the reload after death. `RunManager.end_run()` saves before
reloading, and the hub quit path saves, but no run state or checkpoint is saved.

The death path clears run items before saving. The end-of-run snapshot therefore
keeps cash, rings, unlocked weapons, and a hub-rack weapon, but not the run
inventory or room position.

**Impact:** "Lost on death" and "kept between runs" depend on when the player
last saved, not on a clear run-reward rule.

**Workaround:** Quit from the hub after changing anything that should be kept.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-017](#np-017-save-omits-storage-and-volatile-state),
[NP-040](#np-040-there-is-no-save-and-quit-or-direct-return-to-hub).

---

**Rooms and doors**

## NP-006: Combat room 05 has only one door

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Room content |
| Evidence | **Source + resource** |
| Status | Open |

`05_combat_room.tscn` has only `Doors/Door1`. `BaseRoom.on_room_cleared()` gives
one choice per existing door, so the second normal room choice is dropped.

**Impact:** The room silently removes player choice.

**Workaround:** Add a second door scene under `Doors` in the editor.

**Related:** [Run generation](run-generation.md).

---

<a id="np-036-doors-spawned-on-the-player-do-not-activate-until-re-entered"></a>

## NP-036: Doors activated on the player do not trigger until re-entered

| | |
| --- | --- |
| Severity | **Low** |
| Area | Doors |
| Evidence | **Source** |
| Status | Open |

`DoorPortal` starts inactive. `setup_door()` activates it when the room clears,
but `_on_body_entered()` is the only entry check. If the player is already inside
the trigger when it becomes active, nothing re-checks the overlapping body.

**Impact:** A door can appear stuck until the player steps out and back in.

**Workaround:** Walk out of the door and re-enter it.

**Related:** [Run generation](run-generation.md).

---

<a id="np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub"></a>

## NP-038: Room pool is runtime-scanned and includes the hub

| | |
| --- | --- |
| Severity | **Low** |
| Area | Run generation |
| Evidence | **Source + resource** |
| Status | Open |

`Scenes/Managers/run_manager.tscn` serializes no `room_pool` entries.
`RunManager._ready()` clears the array and rescans `Resources/Rooms/`, so
inspector edits have no runtime effect. The 18-room pool also includes
`Hub.tres` (HUB) and `Debug/EnemyGallery.tres` (DEBUG), neither of which is ever
selected for a run.

**Impact:** Adding rooms in the inspector appears to work but does nothing, and
the pool contains dead weight.

**Workaround:** Add or remove `.tres` files under `Resources/Rooms/`; do not edit
the exported array.

**Related:** [NP-050](#np-050-runmanager-keeps-unused-state),
[Run generation](run-generation.md).

---

<a id="np-048-room-and-item-registry-order-is-filesystem-dependent"></a>

## NP-048: Room pool order is filesystem-dependent

| | |
| --- | --- |
| Severity | **Low** |
| Area | Resources |
| Evidence | **Source** |
| Status | Partially resolved |

The item registry now sorts paths and loads both `.tres` and `.res`, so item
order is deterministic. `RunManager._recursive_scan()` still appends rooms in
`DirAccess` order, which is not guaranteed across platforms or filesystems.

**Impact:** Room-pool order and startup logs can differ between machines. Room
selection is random, so normal play is mostly unaffected.

**Workaround:** Keep room IDs and filenames unique; compare startup logs on the
machine where an ordering problem appears.

**Related:** [NP-033](#np-033-item-registry-drops-duplicate-ids-and-external-items).

---

## NP-050: RunManager keeps unused state

| | |
| --- | --- |
| Severity | **Low** |
| Area | Run generation |
| Evidence | **Source** |
| Status | Partially resolved |

`RunManager.previous_room` is assigned and reset but never read. The
`max_depth` export is also unused. The old weighted-depth guard and the dead hub
light check are gone.

**Impact:** Dead state suggests behavior that does not exist and makes the run
code harder to reason about.

**Workaround:** Treat `previous_room` and `max_depth` as non-functional.

**Related:** [NP-038](#np-038-room-pool-is-runtime-scanned-and-includes-the-hub).

---

**Combat and stats**

## NP-011: Player hurt stun is zero and there are no i-frames

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Player combat |
| Evidence | **Reproduced** |
| Status | Partly fixed (2026-12-10): the player has 0.5 s of i-frames, `HealthComponent.invincibility_time`; the hurt stun is unchanged |

`PlayerHurt.stun` has no initializer, and the intended `stun = 0.12` is
commented out in `enter()`. The hurt state exits after roughly one frame. It also
never resets `stun`, so later hurts can exit even faster.

Dash, hurt, and death turn off the player's collision layer; idle and move turn
it back on. Because hurt lasts one frame, this gives almost no protection after a
hit. The `iframes` stat is not read.

**Impact:** The player has no meaningful hit-reaction window or post-hit
invulnerability. Rapid hits can chain hurt states or kill almost instantly.

**Workaround:** Avoid contact; use the dash's collision window defensively.

**Related:** [NP-015](#np-015-defense-i-frames-and-life-steal-are-still-unused),
[Player](player.md).

---

<a id="np-015-only-four-player-stats-affect-gameplay"></a>

## NP-015: Defense, i-frames, and life steal are still unused

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Stats |
| Evidence | **Source** |
| Status | Partially resolved |

`CharacterStats` declares 18 stats. Gameplay reads max health, move speed, the
item-only `attack` bonus, strength, damage percent, attack speed, attack
velocity, attack size, crit chance, crit multiplier, cash gain, body size, and
stance. Crit chance affects every weapon; crit multiplier is used by
`FixedDamageStrategy` for the Broken Sword; stance is read by `HealthComponent`.

Defense (`defence`), i-frames, and life steal are saved and displayed but still
ignored by combat. `windup_time` and `recovery_time` are read by enemy AI only.

**Impact:** Several item stats still mislead the player.

**Workaround:** Judge items by stats that gameplay actually reads.

**Related:** [NP-034](#np-034-some-stats-are-missing-or-misformatted-in-the-ui),
[Stats roadmap](stats-plan.md).

---

<a id="np-020-attack-and-despawn-timers-expire-while-paused"></a>

## NP-020: Death and effect timers expire while paused

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat / pausing |
| Evidence | **Source** |
| Status | Partially resolved |

Attack lifetime and weapon cooldown now use paused-aware processing, so they stop
while the game is paused.

Several cleanup paths still call `create_timer()` with its default
`process_always = true`:

- `EnemyDeath` despawn delay;
- `PropDeath` despawn delay;
- fireball cleanup;
- attack trail cleanup;
- particle emitter cleanup.

**Impact:** Dead bodies and effects can disappear while the game is frozen. Some
effect cleanup can finish during pause.

**Workaround:** Avoid pausing immediately after a kill or effect burst.

**Related:** [UI](ui.md).

---

<a id="np-024-enemy-chase-can-spam-look-at-errors"></a>

## NP-024: Enemy windup can spam look-at errors

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Enemies |
| Evidence | **Reproduced** |
| Status | Partially resolved |

The chase path now uses the guarded `Enemy.face_point()`. `EnemyWindup` still
calls `look_at()` unguarded every physics frame.

When the windup target and the enemy have the same horizontal position,
`look_at()` logs:

```text
ERROR: Node origin and target are in the same position, look_at() failed.
```

**Impact:** Console spam and an enemy that cannot face its target.

**Workaround:** Keep enemies and their target from occupying the exact same
horizontal point.

**Related:** [Enemies](enemies.md).

---

## NP-031: Changing max health does not heal

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Stats / UI |
| Evidence | **Source** |
| Status | Open |

`HealthComponent._on_stats_changed()` clamps current health to the new maximum
after a rebuild, but equipping a max-health item does not heal.

Equipping `+2` max health at full health leaves the player two points below the
new maximum. The HUD rebuilds its segment count but does not adjust current
health.

**Impact:** Health items feel like they damage the player on equip.

**Workaround:** Unequip health items while already missing health, or accept the
missing segments.

**Related:** [NP-015](#np-015-defense-i-frames-and-life-steal-are-still-unused),
[Save and stats](save-and-stats.md).

---

## NP-041: HealthComponent assumes a direct-child layout

| | |
| --- | --- |
| Severity | **Low** |
| Area | Combat components |
| Evidence | **Source** |
| Status | Open |

`HealthComponent` finds its `StatsComponent` with
`StatsComponent.find_on(get_parent())` and uses it without checking that one was
found. `find_on()` searches only direct children of the damaged body.

**Impact:** A nested health component, or a body with health but no stats, errors
at runtime.

**Workaround:** Keep `HealthComponent` and `StatsComponent` as direct children of
the character, matching current scenes.

**Related:** [NP-044](#np-044-legacy-hitboxhurtbox-damage-path-is-broken),
[Combat](combat.md).

---

## NP-051: There is no mouse aim indicator

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI / UX |
| Evidence | **Source** |
| Status | Partially resolved |

The controller now has a crosshair, and interaction areas show contextual text
such as "Pick up Sword" or "Open treasure chest".

Mouse aiming still has no reticle, aim arrow, attack arc, or range indicator. The
source still has a `TODO: aim arrow`. Overlapping interactables show only the
chosen target, not the alternatives.

**Impact:** Mouse aim is judged from the swing sprite alone, and overlapping
interactables can hide lower-priority choices.

**Workaround:** Use the contextual prompt and watch the swing sprite.

**Related:** [Player](player.md), [UI](ui.md).

---

## NP-062: A character with stance 0 is staggered by every hit

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat |
| Evidence | **Reproduced** |
| Status | Open; since 2026-12-10 a hit that adds no stance (stance multiplier and bonus 0, such as self-damage) no longer staggers ([NP-079](#np-079-the-grunge-pants-stop-the-player-from-dashing)) |

`HealthComponent` staggers when `_stance_damage >= stance`, so `0 >= 0` is true.
A hit with a stance multiplier of 0, such as a bleed tick or pulse, still
staggers a target with stance 0.

The player's base sheet has stance 0. Pots also default to 0. Nothing bleeds the
player yet, but a new enemy made without setting stance has the same problem.

**Impact:** Future damage-over-time effects can stagger on every tick.

**Workaround:** Give characters a stance of at least 1 until the check is fixed.

**Related:** [Combat](combat.md), [Conditions](conditions.md).

---

## NP-063: Move speed 0 breaks the player model

| | |
| --- | --- |
| Severity | **Low** |
| Area | Player animation |
| Evidence | **Reproduced** |
| Status | Open |

`PlayerAnimation` divides velocity by `total.move_speed`. At exactly 0 the walk
blend becomes NaN, the pose breaks, and the log floods.

**Impact:** Move-speed stacking could reach 0 and corrupt the player animation.

**Workaround:** Avoid effects that reduce move speed to 0.

**Related:** [Player](player.md).

---

## NP-066: The wizard attacks from beyond its outer range

| | |
| --- | --- |
| Severity | **Low** |
| Area | Enemies |
| Evidence | **Reproduced** |
| Status | Open |

The wizard's unarmed attack has `attack_lifetime` 1.0, speed 18 and a 1.5 m
attack size, giving about 20 m reach. Its `position_outer_range` is 18 m.
Attacks are checked before distance, so beyond 18 m the wizard stands and shoots
instead of approaching. It retreats toward 60–90% of that reach, just outside the
18 m outer range.

**Impact:** The wizard can attack from a couple of metres outside its intended
range and retreat slightly beyond it.

**Workaround:** Approach the wizard from cover; close distance quickly.

**Related:** [Enemies](enemies.md).

---

## NP-067: The health bar has no width limit

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI |
| Evidence | **Reproduced** |
| Status | Fixed 2026-12-10: a bar wider than the screen is squeezed sideways to fit (`HUD._fit_health_bar()`) |

The HUD creates one health segment node per point of max health with no width
cap. The segment scene is a 64×64 NinePatch, so high-health builds can make the
bar wider than the screen.

**Impact:** The HUD can overflow at high max health.

**Workaround:** Keep max health within a range that fits the HUD.

**Related:** [UI](ui.md#health-bar), [Rings](rings.md).

---

**Enemies and content**

<a id="np-039-boss-elite-and-shop-rooms-have-no-encounters"></a>

## NP-039: Boss and elite rooms lack unique encounters

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Content |
| Evidence | **Source + resource** |
| Status | Partially resolved |

Elite rooms spawn at least one enemy from `elite_extra_enemies`, and boss rooms
use distinct spawn tuning: half the regular count plus
`boss_elites_per_floor × floor` extra elites. The boss scene also has authored
gargoyles. Every fifth floor's boss adds a big boss, but it is still a normal
enemy with stat multipliers, not a unique character (see
[NP-071](#np-071-the-big-boss-is-too-easy-to-kite)).

There is still no unique boss character or bespoke elite encounter.

**Impact:** Boss and elite rooms use stronger normal enemies rather than a
distinct encounter.

**Workaround:** Treat them as harder combat rooms.

**Related:** [NP-002](#np-002-no-terminal-win-state),
[NP-025](#np-025-there-is-no-run-shop-room-or-selling).

---

## NP-042: Enemies added after room ready are not counted

| | |
| --- | --- |
| Severity | **Low** |
| Area | Room clearing |
| Evidence | **Source** |
| Status | Open |

`BaseRoom._ready()` spawns the room's enemies, then counts eligible enemies once
and connects their `killed` signals. An enemy spawned later by a summon, wave, or
delayed activation is not counted and its death does not affect
`enemies_remaining`. A room with no enemies at ready clears immediately.

**Impact:** Wave spawning, summons, and delayed encounters require changing the
room-clear logic.

**Workaround:** Place all enemies in the scene before it loads.

**Related:** [Adding a room](guides/adding-rooms.md).

---

## NP-044: Legacy hitbox/hurtbox damage path is broken

| | |
| --- | --- |
| Severity | **Low** |
| Area | Combat components |
| Evidence | **Source** |
| Status | Dormant |

`HurtboxComponent.take_damage(attack)` calls `health_component.damage(attack)`,
but `HealthComponent` only defines `take_damage(amount)`. `HitboxComponent`
builds an `Attack` for that broken path. Neither component is used by live
characters; the live path is `Attack` → `HealthComponent`.

**Impact:** Re-enabling the old component path errors or fails to deal damage.

**Workaround:** Use the `Attack` area path, not `HitboxComponent`/`HurtboxComponent`.

**Related:** [Combat](combat.md).

---

**Items and inventory**

<a id="np-017-save-omits-volatile-state-and-stack-data"></a>

## NP-017: Save omits storage and volatile state

| | |
| --- | --- |
| Severity | **High** |
| Area | Save / inventory |
| Evidence | **Source** |
| Status | Partially resolved |

The save stores base stats, cash, equipped IDs and rolls, ring levels/slots,
unlocked weapon IDs, play time, and some statistics. It omits:

- current health;
- run state, depth, and current room;
- storage/bag contents and their rolls;
- item quantities;
- extra worn hats (only the bottom one is saved);
- per-item `bonus_stats` and affixes;
- cooldowns;
- kill and run statistics.

With `backpack_enabled = false`, storage is neither exposed in the live UI nor
restored.

**Impact:** Equipped items and their rolls survive a reload; stored items do not.
Reloading always heals to full and loses run progress.

**Workaround:** Keep important items equipped and save from the hub.

**Related:** [NP-001](#np-001-no-run-save-or-resume),
[NP-030](#np-030-kill-and-run-statistics-never-update),
[Save and stats](save-and-stats.md).

---

<a id="np-025-there-is-no-shop"></a>

## NP-025: There is no run shop room or selling

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Content / economy |
| Evidence | **Source + resource** |
| Status | Partially resolved |

The hub item shop, ring shop with upgrades, and weapon rack all work and save.
There is still no generated `SHOP` room resource or scene, no selling, and no
upgrade path for non-ring items.

**Impact:** Shops exist only in the hub, and players cannot convert unwanted
items back into cash.

**Workaround:** Buy and upgrade in the hub; discard unwanted items only if a
future drop/build path allows it.

**Related:** [NP-039](#np-039-boss-and-elite-rooms-lack-unique-encounters),
[Inventory](inventory.md).

---

<a id="np-032-inventory-feedback-is-hidden-in-the-debug-console"></a>

## NP-032: Inventory failure feedback is hidden

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Inventory UI |
| Evidence | **Source** |
| Status | Open |

`InventoryManager` emits `inventory_rejected`, but nothing connects it. Pickup
and inventory-full messages go only to `DebugUI`. `GameUI.inventory_full()` still
has no callers.

**Impact:** A rejected pickup or unsupported action appears to do nothing. With
`backpack_enabled = false`, the full-bag path is mostly unreachable, but other
rejections remain silent.

**Workaround:** Open the debug console and read the log.

**Related:** [UI](ui.md).

---

<a id="np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id"></a>

## NP-033: Item registry drops duplicate IDs and external items

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / registry |
| Evidence | **Source** |
| Status | Partially resolved |

`ItemRegistery` now sorts paths, scans both `.tres` and `.res`, and loads a
deterministic order. It still keeps the first item for a duplicate ID, warns, and
silently drops the others. Items outside `Resources/Items/` are not registered at
all.

**Impact:** A renamed or duplicated item can disappear from saves. An item
referenced directly by a pickup works, but restore-by-ID cannot find it.

**Workaround:** Use unique IDs, keep items under `Resources/Items/`, and check
startup warnings.

**Related:** [NP-048](#np-048-room-pool-order-is-filesystem-dependent),
[Inventory](inventory.md).

---

<a id="np-034-stat-sheet-and-tooltip-labels-are-misleading"></a>

## NP-034: Some stats are missing or misformatted in the UI

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI / stats |
| Evidence | **Source** |
| Status | Partially resolved |

Move speed is no longer formatted as a percentage; `PERCENT_KEYS` now contains
attack speed, crit chance, and damage percent.

The live `PlayerStatsPanel` still omits defense, damage percent, crit multiplier,
i-frames, life steal, stance, body size, windup, and recovery. The equipment panel
also formats every item effect flat, so crit chance lacks its `%`.

**Impact:** Some stats cannot be read from the live sheet, and at least one item
effect is formatted inconsistently.

**Workaround:** Read the raw item resource in the editor for exact values.

**Related:** [NP-015](#np-015-defense-i-frames-and-life-steal-are-still-unused),
[UI](ui.md).

---

## NP-059: The shop does not roll item stats

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Items / shop |
| Evidence | **Source** |
| Status | Open |

`ShopPanel` uses plain `InventoryItem.new(entry.item)` instances for capacity
checks, preview, and purchase. Items with `stat_rolls` therefore have no rolled
stats when bought, and the preview is not the instance that is purchased.

Chest and pickup paths use `ItemFactory.create()`. Save v8 restores equipped
rolls.

**Impact:** Shop items ignore random stat rolls, and the preview can differ from
the purchased item.

**Workaround:** Test random stats through chests or pickups, not the shop.

**Next step:** Create one `ItemFactory.create(entry.item)` per offer and use it
for both preview and purchase.

**Related:** [Inventory](inventory.md#hub-shop),
[Adding an item](guides/adding-items.md).

---

**UI and input**

## NP-023: Debug console cheats ship enabled

| | |
| --- | --- |
| Severity | **High** |
| Area | Debug / input |
| Evidence | **Source + reproduced** |
| Status | Open |

`DebugUI` starts hidden, but its cheats are compiled into normal builds. It is
toggled by physical key `0` (`toggle_console`) or gamepad button 4, not the
section key.

While visible:

- `E` kills every loaded enemy;
- `R` kills the player;
- `C` grants 9999 cash;
- `P` deletes the save;
- `N` skips the room;
- `L` opens the debug room picker.

`E` is also the interact key, so a visible console changes interaction behavior.
There is no developer-build flag, password, or release check.

**Impact:** A player who finds the console can skip rooms, kill enemies, grant
cash, or delete the save.

**Workaround:** Keep the console hidden; do not press cheat keys accidentally.

**Related:** [UI](ui.md), [Getting started](getting-started.md).

---

<a id="np-026-settings-are-inert"></a>

## NP-026: Pixel filter setting is a no-op

| | |
| --- | --- |
| Severity | **Low** |
| Area | Settings / UI |
| Evidence | **Source** |
| Status | Partially resolved |

The settings panel now opens and applies volume, fullscreen, vsync, render scale,
and outlines, saving them through `SettingsManager`.

The pixel-filter setting still calls a no-op `_apply_pixel_filter()`; the
pixelation compositor is always on. Input rebinding is still absent, but that is
tracked as an intentional gap below.

**Impact:** One settings control appears to work but has no effect.

**Workaround:** Ignore the pixel-filter option.

**Related:** [UI](ui.md), [Save and stats](save-and-stats.md#settings).

---

**Save and data**

## NP-027: One hardcoded save slot and no load option

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Save / UX |
| Evidence | **Source** |
| Status | Open |

Every normal save and load path targets slot 1, either explicitly or through the
default argument. The main menu always loads the same file. There is no slot
picker, load button, new-game option, or player-facing delete path. A debug menu
can delete the save, but that is not a normal-game feature.

**Impact:** Only one character can exist. Players cannot recover an older save
without manipulating the filesystem.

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
| Status | Partially resolved |

`SaveManager.load_game()` compares the file version against
`SaveGame.CURRENT_VERSION` (currently 8). A newer file is discarded with a
warning, and the player stays on scene defaults. An older file goes through
`SaveMigration.migrate()`:

- v6 → v7 maps the equipped array to slot-keyed IDs; most stored items become
  `recovery_pickup_ids`, and extra hats or rings can be dropped;
- v7 → v8 leaves `item_rolls` empty, so old items keep authored stats.

There is no backup and no user prompt. The next save overwrites the old file.

**Impact:** A newer save is lost on an older build. Older saves load, but stored
items and volatile state may be lost.

**Workaround:** Copy `user://save_slot_1.tres` before changing
`CURRENT_VERSION` or opening a different build.

**Related:** [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option),
[Save and stats](save-and-stats.md#version-gate).

---

## NP-030: Kill and run statistics never update

| | |
| --- | --- |
| Severity | **Low** |
| Area | Statistics |
| Evidence | **Source** |
| Status | Open |

`GameManager.enemies_killed()` has no callers. `GameData.runs_beaten` has no
writer. Save/load copies `enemies_killed_amount` and `enemies_killed_dict` but
not `runs_beaten`, so the values remain 0 or empty.

**Impact:** Lifetime statistics are placeholders and cannot drive unlocks,
records, or UI.

**Workaround:** None.

**Related:** [NP-017](#np-017-save-omits-storage-and-volatile-state),
[Save and stats](save-and-stats.md).

---

## NP-052: Save errors have no user-facing feedback

| | |
| --- | --- |
| Severity | **Low** |
| Area | Save / UX |
| Evidence | **Source** |
| Status | Open |

`SaveManager.save_game()` returns a boolean, but every call site ignores it.
`load_game()` prints a warning and returns false. A failed save, missing save, or
read-only `user://` directory produces no UI.

**Impact:** A player can believe progress was saved when it was not. A
version-mismatched or missing save looks like a fresh character.

**Workaround:** Inspect the engine output and verify the save file exists.

**Related:** [NP-027](#np-027-one-hardcoded-save-slot-and-no-load-option),
[NP-028](#np-028-a-version-mismatch-discards-the-save).

---

## NP-057: "Stats" names four different things

| | |
| --- | --- |
| Severity | **Low** |
| Area | Save / stats naming |
| Evidence | **Source + resource** |
| Status | Open |

The word "stats" is used for four different things:

| Name now | What it really is |
| --- | --- |
| `player.stats` (`StatsComponent`) | The node that holds stat sheets and applies items |
| `CharacterStats` | One sheet of stat numbers |
| `PlayerStats` / `SaveGame.player_stats` | The player's save record: a stat sheet, cash, and item IDs |
| `average_skeleton.tres` | The player's starting sheet, under an unrelated name |

`PlayerStats` extends `CharacterStats`, so the save record also carries empty
item-ID fields. The HUD's `player_stats` field holds the `StatsComponent`.

**Impact:** No gameplay effect, but developers can look for the player's numbers
in the wrong file.

**Fix:** Keep "stats" for the component and its sheets only. Rename the save
record to `PlayerSaveData`, rename the starting sheet to a plain
`CharacterStats` resource, and rename the HUD field to `stats`. Step 1 changes
the save layout, so bump `SaveGame.CURRENT_VERSION`.

**Related:** [Save and stats](save-and-stats.md).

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
appears on every boot.

**Impact:** Confusing output for other developers and machine-specific bug
reports.

**Workaround:** Ignore the line; use the real `user://` path from Godot.

**Related:** [Getting started](getting-started.md).

---

<a id="np-047-a-committed-editor-temp-file-remains"></a>

## NP-047: Tracked editor temp files remain

| | |
| --- | --- |
| Severity | **Low** |
| Area | Repository hygiene |
| Evidence | **Source** |
| Status | Open |

Two Godot editor temporary files are tracked:

- `Scenes/Characters/Enemies/Slime.tscn1858409884.tmp`;
- `Scenes/Characters/Enemies/bat_enemy.tscn30637931781.tmp`.

Neither has a `.uid`, and neither is referenced by a live scene.

**Impact:** Repository noise; readers may think these are usable enemy scenes.

**Workaround:** Ignore them. Delete them in a cleanup commit if non-documentation
changes are allowed.

**Related:** [Conventions](conventions.md).

---

## NP-068: The graphics device was lost during combat

| | |
| --- | --- |
| Severity | **High** |
| Area | Rendering |
| Evidence | **Reported once, not reproduced** |
| Status | Open |

On 2026-12-01 a teammate's game froze as they hit a wizard (Windows, D3D12, editor `4.7.stable`).
The debugger filled with `error 0x887a0005`, `DXGI_ERROR_DEVICE_REMOVED`: the GPU device was lost.
Every later rendering error follows from that. **The cause is not known.**

- Suspected, not proven: the sparkles of `4cb6154`. The first buffers that failed (256, then 1280 and
  800 bytes) fit new materials and 10-particle systems, such as `coin_pickup_ring.tscn`. Torches and
  chests also have 10 particles and a hit flash makes a material too. The calls that fail are only
  the first to notice a device already lost.
- A one-coin kill makes 4 particle systems since `4cb6154` (1 before), more with crits and Greed. Each
  `ParticleEmitter` copies its process material.
- Not known: whether they had pulled `4cb6154`, their GPU and driver, whether it happened before.
- 71 kills in 8 combat rooms on Linux (Vulkan, RTX 3060 Ti) gave no crash, rendering error or leak.
  D3D12 was not tested, and no Vulkan validation layers appear to be installed there.

To narrow it down, in order: commit, GPU and driver; Godot 4.7.2 (the project's version) and a new
driver; run with `--rendering-driver vulkan`; on D3D12, clear `sparkle`, `drop_burst` and
`pickup_ring` on `coin_drop.tscn`; Event Viewer, System, for `Display` 4101 or `nvlddmkm` /
`amdkmdag` errors at that time.

**Second report (2026-12-10):** another teammate's game froze while the sound kept playing. Audio
runs on its own thread, so a hang in the main or render thread looks exactly like this; a lost
GPU device is the likeliest cause, but no log was kept. Since then `RunManager.breadcrumb()` logs
run start and end, every room change, new floor and boss spawn, and any frame over 1 s (outside
the loading screen), with time, floor, depth and room. After the next freeze, ask for
`%APPDATA%\Godot\app_userdata\Skeleton Go UP\logs\godot.log` (exported builds: the game's own
user folder) and Event Viewer, System, at that time; in Task Manager, "Not responding" means the
main thread is stuck, a GPU at 0 % with the window drawn means a lost device.

**Fix:** Unknown. Fewer GPU allocations in combat are worth having either way, but may not stop it: one
pickup ring that stays on the player and is replayed, and tuned materials shared between emitters
with the same settings.

**Related:** [Effects](effects.md).

---

## NP-069: Drawing a ring's picture logs `material is null`

| | |
| --- | --- |
| Severity | **Low** |
| Area | UI |
| Evidence | **Reproduced** |
| Status | Open |

`ItemRender._keep_child()` frees the ring tiers it does not show. The renderer then logs
`Parameter "material" is null` when the ring shop draws its pictures. The pictures are right.

**Fix:** Hide the other tiers instead of freeing them, and leave hidden meshes out of the bounds that frame
the picture.

**Related:** [Rings](rings.md).

---

## NP-071: The big boss is too easy to kite

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Enemies |
| Evidence | **Reproduced** (playtest, 2026-12-04) |
| Status | Open |

The big boss placeholder (every 5th floor's boss room, see [Run generation](run-generation.md))
is far too easy to kite: the player can keep walking away from it and hit it safely. It is a
normal lil guy with bigger numbers (health, size, attack size, speed), so it has none of the
pressure a boss needs, and its damage swings with the weapon it rolls (a halberd roll hit for
42 on floor 5). Committed as is so it can be playtested.

**Next step:** Give it boss behaviour rather than more stats: for example gap closers (a dash
or leap), ranged or area attacks that punish distance, or adds it summons. Tune the
`big_boss_*` exports on `BaseRoom` meanwhile.

**Related:** [Run generation](run-generation.md), [Enemies](enemies.md).

---

## NP-079: The grunge pants stop the player from dashing

| | |
| --- | --- |
| Severity | **Critical** |
| Area | Items, player dash |
| Evidence | **Reproduced** by the user (2026-12-10) |
| Status | Fixed (2026-12-10), not yet checked in game |

Wearing the grunge pants (`Resources/Items/Armor/Legs/item_grunge_pants.tres`,
`item_grunge_pants_blue.tres`) stops the player from dashing. It comes from an earlier fix for a
bug where the player became immortal when the pants' effect killed them during a dash.

**Cause:** the pants' On-dash `DamageHolderEffect` deals 1 damage with `stance_multiplier` 0, but
the player's stance is 0, so `HealthComponent` staggered on it anyway (0 ≥ 0). Since the earlier fix
(`StateMachine.change_to()` sets the state before `enter()`, so a death from the pants during a dash
wins), that stagger also won and cut every dash short.

**Fix:** a hit that adds no stance (`amount × stance_multiplier + stance_bonus` is 0) never staggers.
A killing hit still goes to the death state first, so a pants death during a dash still kills.

**Related:** [Player](player.md), [Conditions](conditions.md).

---

## NP-075: The items worktree still holds the item text rework

| | |
| --- | --- |
| Severity | **Low** |
| Area | Repository |
| Evidence | **Source** (2026-12-10) |
| Status | Open |

The item text rework was made in the `feat/items` worktree (`~/skeleton-go-up-wt/items`) and left
staged there; it was copied to `main` and committed in "Item overhaul", with a fix for a crash on
death in `EquipmentPanel._fit_text()`. The staged copy in the worktree lacks that fix.

**Next step:** discard the staged changes in that worktree (or remove the worktree) before more
work there, so the rework is not committed and merged a second time.

**Related:** [Docs index](README.md).

---

## NP-074: Crit multiplier does nothing on most items

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat, item balance |
| Evidence | **Source** (2026-12-09) |
| Status | Fixed 2026-12-10: no item rolls `crit_multi` any more |

A critical hit always doubles damage; the `crit_multi` stat is not read by the crit roll. Only
the Broken Sword's `FixedDamageStrategy` uses it. Items that add or roll `crit_multi` (such as
the Plain Shirt and the sandals) therefore do nothing with it.

**To decide (user, 2026-12-09):** either every attack's crit uses `crit_multi`, or the stat is
reworked or removed from items.

**Decided (2026-12-10):** the items roll crit chance instead: Sandals +5–15 %, Plain Shirt
+5–10 % (steps of 0.5). `crit_multi` stays a stat, read only by the Broken Sword.

---

## NP-073: Attack size grows too fast

| | |
| --- | --- |
| Severity | **Medium** |
| Area | Combat, item balance |
| Evidence | **Source** + playtest note (2026-12-09) |
| Status | Open; to be decided |

`attack_size` multiplies both the width and the length of every attack
(`data.attack_size × stats.total.attack_size`, see [Combat](combat.md)), so the area it
covers grows with the square of the stat: +1 size (×2) is four times the area, +2 (×3) nine
times. Hats such as the Tophat (+3 to +5) and Newsboy hat stack without limit, so the
scaling gets out of hand quickly.

**Planned (user, 2026-12-09):** make the stat scale the *area* instead, perhaps: the
width and length each grow by the square root of the multiplier, so ×2 size is twice the
area. Item numbers that add `attack_size` would need a second look afterwards.

---

## NP-072: 3D sounds are heard from the camera, not the player

| | |
| --- | --- |
| Severity | **Low** |
| Area | Audio |
| Evidence | **Reproduced** (playtest, 2026-12-07) |
| Status | Fix switched on 2026-12-10, retuned numbers need a listen; tune by ear |

There is no `AudioListener3D` in play, so Godot hears 3D sounds from the camera, about 36 m
above and behind the player. Zooming the camera in makes every sound louder at once (about
+6 dB at half the distance), and sounds near the camera are louder than sounds near the
player: the boss room's pillar gargoyles sound louder than the fight.

**The fix, switched on:** `Scripts/Audio/player_listener.gd` on the `AudioListener` node in
`Scenes/Characters/Player/skellington.tscn` moves the ear to the player (1 m up, turned like
the camera, so left and right still match the screen).

**Retuning:** the camera sits 36 m from the player (`follow_offset` (16, 28, 16)), so today a sound
near the action has gain `unit_size / 36` = 10 / 36 (about -11 dB). With the ear on the player, a
sound 10 m away gets the same level at `unit_size` 3 (3 / 10). So the default `unit_size_3d` in
`Scripts/Audio/sound_effect_settings.gd` is 3 (was 10), and `max_db_3d` 0 (was +6) so sounds right
next to the player are at most the sound's own volume, about 11 dB louder than before, not 17.
The two direct `AudioStreamPlayer3D`s (`spawn_attack_effect.gd`, `speech_component.gd`) use the same
values. The hub's own placed player (`unit_size` 100 in `hub.tscn`) was not changed.

**Next step:** listen and tune by ear: the SFX bus, `unit_size_3d` and `max_db_3d`, or single sounds.

**Related:** [Enemies](enemies.md).

---

## Behaviors that are missing but intentional

These gaps are not current defects. They are listed so the register does not
imply that unfinished features are broken:

- no complete music/audio coverage (the audio manager and several effects exist);
- no input rebinding or glyph editor (device switching, aiming, and UI navigation
  work);
- no localization;
- no accessibility options;
- no minimap or objective UI;
- no generated shop room or selling ([NP-025](#np-025-there-is-no-run-shop-room-or-selling));
- no dedicated boss character or bespoke elite encounter
  ([NP-039](#np-039-boss-and-elite-rooms-lack-unique-encounters));
- no terminal victory state ([NP-002](#np-002-no-terminal-win-state));
- no run save/resume ([NP-001](#np-001-no-run-save-or-resume));
- no upgrades for non-ring items ([NP-025](#np-025-there-is-no-run-shop-room-or-selling));
- no general faction system beyond the current player/enemy/prop checks.

Some meta-progression now exists through persistent rings and unlocked weapons.

---


## Compatibility anchors for removed entries

These anchors are not issues. They exist only so links in older notes land on
this page instead of a missing heading. The entries themselves were fixed or are
no longer live.

<a id="np-003-most-run-rooms-are-empty"></a>
<a id="np-004-quit-to-menu-during-a-run-leaves-runmanager-active"></a>
<a id="np-005-pause-and-inventory-overlays-can-desynchronise"></a>
<a id="np-007-room-choice-can-return-fewer-than-two-options"></a>
<a id="np-010-enemies-use-the-world-layer"></a>
<a id="np-016-attacks-can-damage-unintended-characters"></a>
<a id="np-019-rings-are-unobtainable"></a>
<a id="np-021-inventory-drag-and-drop-is-incomplete"></a>
<a id="np-022-a-restore-can-create-invisible-bag-slots"></a>
<a id="np-035-equipment-has-no-visible-model"></a>
<a id="np-035-chestplate-and-leather-armor-are-unrigged"></a>
<a id="np-045-inventory-sort-loadout-and-cooldown-ui-are-dead-code"></a>
<a id="np-049-navigation-is-baked-only-in-the-three-bat-rooms"></a>
<a id="np-065-combat-08s-halberd-uses-a-deleted-material"></a>
<a id="np-070-the-hub-chests-saved-flag-is-never-read"></a>

## Reporting a new issue

1. Reproduce it in the full game, not only in an isolated scene.
2. Note the branch and commit (`git rev-parse --short HEAD`).
3. State whether it is source-only or reproduced.
4. Give it the next free `NP-###` (currently the next is `NP-080`; NP-076 to NP-078 were used in
   earlier notes) and a heading of the form `## NP-080: Short title`.
5. Add it to the appropriate group in the summary.
6. Link the affected guide or system page.
7. Do not reuse removed IDs or renumber existing entries.
