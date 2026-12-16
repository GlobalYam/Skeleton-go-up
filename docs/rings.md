# Rings: the plan

Rings are the progression between runs. The player buys them in the hub with cash
from earlier runs, upgrades them as often as they can pay for, and wears up to five
at a time. A ring only changes stats, through the same strategies items use (see the
[stats plan](stats-plan.md)).

Agreed 2026-11-16. Sections 1–5 are built: the data/catalog/component/save and
the hub shop in chunks R2, and all the stat hooks in section 4 in R3 (the attack
speed half with chunk W1 of the character plan, the cash half with the coin
rewards on 2026-12-01). It replaces step 4 of the
[stats plan](stats-plan.md#steps) and its `RingCollection` sketch. Sections marked
**Later** are written down so the first version does not block them; they are
not built in the chunks below.

---

## 1. What a ring is

- A ring is **one id and a level**. It is not an `InventoryItem` and never goes in
  the bag. Two of the same ring do not exist: buying a ring again raises its level.
- Levels have **no cap**. Every level adds the ring's per-level effect once more.
- The look changes by **tier**: one tier per 10 levels (levels 1–10 are tier 1,
  11–20 tier 2, and so on). After the last tier the look stays the same, while the
  level and the effect keep growing.
- The price of the next level **grows with the level**, so upgrades stay possible
  forever but get expensive.
- Rings are **kept** between runs and saved. Owning a ring does nothing by itself:
  only a ring in one of the **five ring slots** applies.
- Rings are bought, upgraded, equipped and unequipped **only in the hub**, at the
  ring shop. The ring shop is the only caller of `upgrade`, `equip` and `unequip`,
  so its place in the hub is what enforces this. (`RunManager.is_run_active` is not
  used.)

---

## 2. Data

### `RingData` (`Scripts/Resources/ring_data.gd`)

One `.tres` per ring in `Resources/Rings/`. A plain `Resource`, not an `ItemData`,
so the item registry, loot tables and inventory never see it.

| Field | Meaning |
| --- | --- |
| `id` | Unique save key. Never rename it once rings are saved |
| `ring_name`, `description` | Shown in the ring shop |
| `strategies` | The effect of **one level**, for example one `StatBonusStrategy` with `strength` +1 |
| `tier_icons: Array[Texture2D]` | The UI sprite per tier; the last one is used for every tier after it. Only shown when the ring has no `model` |
| `model: PackedScene` | One scene from `Assets/3D/asset_scenes/rings/` holding every tier's 3D model: its children are the tiers in order, whichever are hidden. The shop shows a still render of the tier's child (`ItemRender`) |
| `levels_per_tier` | 10 |
| `base_price`, `price_growth` | Price of the next level: `round(base_price × price_growth ^ level)` |

```gdscript
## The tier a level shows, 0 for levels 1 to levels_per_tier
func get_tier(level: int) -> int
## The icon for a level, the last tier's icon once the tiers run out
func get_icon(level: int) -> Texture2D
## The price of going from level to level + 1
func get_price(level: int) -> int
```

### `RingCatalog` (`Resources/Rings/ring_catalog.tres`)

An explicit list of every `RingData`. The ring shop lists it and the save is
restored from it by id. A list, not a folder scan, so exports cannot lose rings to
the `.remap` problem (see the build notes in [Conventions](conventions.md)).
Adding a ring is: make its `.tres`, add it to the catalog.

### Save

Two fields on `PlayerStats`, the save record:

| Field | Type | Meaning |
| --- | --- | --- |
| `ring_levels` | `Dictionary[String, int]` | Ring id → level, for every ring owned |
| `equipped_rings` | `Array[String]` | Five entries, a ring id or `""` per slot |

Both are new fields with empty defaults, so older saves load unchanged with no
rings; the save version stays the same. `Player.populate_save_data` and
`load_from_save_data` copy them. An id missing from the catalog is dropped with a
warning, like an unknown item id.

---

## 3. `RingComponent` (`Scripts/Components/ring_component.gd`)

A node on the player next to `StatsComponent`. It owns the rings the player has and
which are worn. It lives outside `InventoryManager` on purpose:

- the unit differs: a ring is an id and a level, an inventory entry is an
  `InventoryItem` instance;
- the lifetime differs: rings are `META` strategies kept across runs, worn items
  are `RUN` strategies lost on death;
- the rules differ: no bag, no dropping, no replacing, changed only at the ring shop;
- the inventory is about to be reworked (run equipment rules, a new inventory UI),
  and rings must keep working through that.

Its interface is shaped like the inventory's, so UI can treat both alike:

```gdscript
signal changed

const SLOT_COUNT := 5

var levels: Dictionary[String, int]   # ring id → level
var slots: Array[String]              # SLOT_COUNT entries, ring id or ""

func get_level(ring: RingData) -> int
## The slot a ring is worn in, or -1
func get_slot(ring: RingData) -> int
## The worn rings in slot order, null for an empty slot
func get_slotted() -> Array[RingData]
## Raises the level by one; a ring owned for the first time goes in the first free slot
func upgrade(ring: RingData) -> bool
func equip(ring: RingData, slot: int) -> bool
func equip_to_free_slot(ring: RingData) -> bool
func unequip(slot: int) -> bool
## Puts the worn rings' strategies in the StatsComponent and rebuilds once
func apply() -> void
## Copies levels and slots from a save; unknown ids are dropped with a warning
func restore(saved_levels: Dictionary, saved_slots: Array[String]) -> void
```

After any change it updates the `StatsComponent`: each worn ring is one source in
`Group.META`, keyed by its id, holding its per-level strategies repeated `level`
times. It removes only its own ring sources first, so other `META` sources stay.
Then it calls `stats.rebuild()` once, the same explicit pattern the
inventory uses. A ring taken off keeps its level. Buying is not done here: the shop
spends the cash and then calls `upgrade()`.

The five slots are separate from `EquipmentSlot`. The inventory's `RING_1` and
`RING_2` slots are left as they are for now and stay empty, because no ring items
exist any more; they go when the inventory UI is replaced.

---

## 4. The five rings

Numbers are per level and live in each ring's `.tres`, to be tuned after playtesting.
Prices start at `base_price` 5 with `price_growth` 1.15 for every ring, except the
Ring of Greed: `base_price` 10, `price_growth` 1.5 (10, 15, 23, 34, 51, 76, ...).

| # | Ring | Effect per level | Code it needs |
| --- | --- | --- | --- |
| 1 | Ring of Strength | `strength` +1 (weapons scale it) | None |
| 2 | Ring of Vitality | `max_health` +1 | None (see [HUD health bar](#7-known-limits)) |
| 3 | Ring of Dexterity | `attack_speed` +5 (%) | The weapon cooldown reads it |
| 4 | Ring of Haste | `move_speed` +0.5 | None |
| 5 | Ring of Greed | `cash_gain` +1 (each point adds the kill reward once more) | `Player.get_kill_coins`, built |

### Stat hooks (chunk R3)

**Status:** built. The `attack_speed` hook, `min_cooldown`, the default of 0 and
the `PERCENT_KEYS` fix landed with chunk W1, on `WeaponData.recovery_time`
directly. There is no longer a separate forward-push export on `Weapon`; the
number lives in `WeaponData.attack_velocity`. `cash_gain` and the kill reward
are built too, as a flat bonus (below), so R3 is complete. All five rings in the
table above are implemented and sold by the ring shop.

- **`attack_speed`** becomes a percent bonus where 0 is normal speed: the
  `CharacterStats` default changes from 10 to 0. It shortens the weapon's
  cooldown:

  ```text
  cooldown = recovery_time / (1 + attack_speed / 100)    never below min_cooldown
  ```

  The cooldown is the weapon's **recovery time**, the pause after an attack before
  the next one, read from `WeaponData.recovery_time` since chunk W1 of the
  [character plan](character-plan.md#order). `min_cooldown` (0.1 s) is an export
  on `Weapon`.
  - Why not the player's `recovery_time` stat now: the save holds the player's
    whole base stat sheet and loading replaces the `.tres` values with it. Every
    existing save has `recovery_time = 0`, so reading the stat would give old saves
    no cooldown at all, and a value set in `average_skeleton.tres` would never reach
    them. On `WeaponData`, which is not saved, the problem does not exist.
  - Why a percent where 0 is normal: old saves keep the old default 10, which now
    only means 10% faster.
  - Enemies keep their own windup and recovery as they are. Whether attack speed
    also shortens an enemy's recovery is decided with the enemy buffs (step 6 of
    the [stats plan](stats-plan.md#steps)).
  - At high attack speed the swing animation can restart before it ends. Following
    "code owns timing", the swing should be sped up to fit the cooldown, which needs
    a TimeScale node in the player's AnimationTree (editor work). Still open.
- **The old `Weapon.attack_speed` export is gone.** It was the forward push
  given to the swing, not a rate; that number is now
  `WeaponData.attack_velocity`, and the stat is `CharacterStats.attack_speed`.
- **`cash_gain`** is a stat on `CharacterStats`, default 0 (added in R2 so
  the Ring of Greed has something to raise; not in `PERCENT_KEYS`, so it shows as
  "+1", not "+1%"). Enemy and prop deaths drop `Player.get_kill_coins(reward)` coins:
  `reward × (1 + cash_gain)`, rounded to whole coins (a multiplier since
  2026-12-16; it was `reward + cash_gain`). A bat worth 1 drops 6 with the ring at
  level 5, an elite worth 2 drops 12, the boss 10 × floor × 6. A reward of 0 drops nothing, so props that give no cash still
  give none. `add_cash` is what a collected coin and the shop call. (The first
  plan was a percent with random rounding; the user chose flat on 2026-11-20.)
- `attack_speed` joins `PERCENT_KEYS`; `move_speed`, which is metres per second,
  leaves it.

### Dash cooldown from move speed

Not part of the Ring of Haste itself, built with the dash rework (2026-11-30): the
dash cooldown scales with `stats.base.move_speed / stats.total.move_speed`, so
anything that makes the player faster also brings the dash back sooner. See
[Player](player.md#dash).

---

## 5. The hub shops

The hub has two shops:

| Shop | What | Visible |
| --- | --- | --- |
| Ring shop (new) | Every ring: buy, upgrade, equip, unequip | Always, at the ring stall in the hub |
| Wares shop | The existing `Shopkeeper` and `ShopPanel` with `hub_stock.tres` | Only while the debug menu is open; hidden by `DebugOnly` |

- **Wares shop:** it still uses the `Shopkeeper` and `ShopPanel`, but the hub
  sets `stock_every_item = true`, so it lists every registered item at
  `default_price` (or the price in `hub_stock.tres`) and does not roll item stats.
  A small `DebugOnly` node placed under the Shopkeeper in `hub.tscn` hides its
  parent and sets it to `PROCESS_MODE_DISABLED` while the debug menu is closed,
  which also takes its interaction area out of physics. `DebugOnly` can hide any
  other debug object.
- **Ring shop:** `Scenes/Characters/NPC/ring_shop.tscn`, a `Node3D` with an
  `InteractComponent` and a script with `get_interaction_prompt()` and
  `on_interact()`, the contract the Shopkeeper uses. It uses the Shopkeeper's
  skeleton model. Its `Animations` child (`ShopkeeperAnimations`) makes the keeper
  wave the player over with `Taunt2` a second after the hub loads, then with `Taunt1`
  and `Taunt2` in turn every 20-35 s while the player stays, and wave `Bye` when the
  shop closes. The model's `AnimationTree` state machine blends between them; the
  script only travels to a state, and invites only start from idle. The times and
  animation names are exports on the `Animations` node; the wares Shopkeeper has one too.
  A `HeadLookAt` child turns the keeper's head (`Shopkeeper_spine_006`) a little towards
  the player while they are within 10 m: a `LookAtModifier3D` added in code, at most 35°
  to the side and 15° up or down, 70% of the way, fading in and out over 0.6 s, on top of
  the animations. It can be added to any character with a skeleton; set its bone there.
- **`RingShopPanel`** (`Scenes/UI/ring_shop_panel.tscn`): a `RingSlotsRow` with the
  five worn rings at the top, then one row per catalog ring with its tier icon,
  name, `Lv 4 → 5`, price, a **Buy/Upgrade** button and an **Equip/Unequip**
  button. Buying spends cash, calls `RingComponent.upgrade()` and saves. Changing
  what is worn also saves. Opened through `GameUI.open_modal`, so the game pauses
  and Esc closes it.
- **`RingSlotsRow`** (`Scenes/UI/ring_slots_row.tscn`): five slots showing the worn
  rings' icons and levels. A scene of its own, so a future inventory or ring screen
  can reuse it.

The inventory panel does not show rings for now.

---

## 6. Later

### Ring of Discovery

Better loot finds. A `loot_rarity` percent stat; once items have rarities, the loot
roll (chests and pickups) shifts its rarity weights by it. Needs item rarities first.

### Ring of Challenge

Raises difficulty for a better reward. Not a player stat but a run modifier: at run
start `RunManager` reads the ring's level and raises enemy count or enemy strength
(through enemy strategies, step 6 of the stats plan), in return for more cash or
loot. The exact trade is to be designed.

### The ring shop screen

The final hub ring shop is one screen for everything about rings:

- every ring, including ones not owned yet (shown locked), with its current tier
  model or icon, level, effect at this level and the next, and the upgrade price;
- upgrading in place;
- equipping and unequipping into the five slots for the next run;
- possibly a display of the next tier's look.

It is built on `RingComponent` and `RingData` as they are; only the UI changes.
`RingShopPanel` is the plain first version of it.

### Open questions

- More rings than slots: which rings to wear becomes a real choice once there are
  more than five ring types.
- Soft caps or diminishing returns for uncapped stats, after playtesting.
- Whether the number of slots grows (bought or unlocked).

---

## 7. Known limits

- **HUD health bar.** The bar draws one segment per point of max health and has
  no width cap, so high Vitality can make it wider than the screen. See
  [NP-067](known-problems.md#np-067-the-health-bar-has-no-width-limit).
- **Uncapped move speed** eventually outruns physics and the camera. A cap or soft
  cap comes after playtesting.
- **Uncapped attack speed** is held at `min_cooldown` (0.1 s).

---

## 8. Chunks

| # | Chunk | State |
| --- | --- | --- |
| R1 | This document | Done |
| R2 | `RingData`, `RingCatalog`, `RingComponent`, the save fields, the five ring `.tres`, old Health and Attack rings deleted (and removed from `hub_stock.tres` and the treasure pool), the `cash_gain` stat, `DebugOnly`, ring shop scene, `RingShopPanel`, `RingSlotsRow`. Strength and Vitality work | Done |
| R3 | [Stat hooks](#stat-hooks-chunk-r3): attack speed shortens the weapon cooldown (with `min_cooldown`, `attack_speed` default 0, `PERCENT_KEYS` fixed), and `cash_gain` is read by kill rewards. The forward push moved to `WeaponData.attack_velocity` | Done |

After R2 the ring shop is placed in the hub and the wares Shopkeeper is hidden
unless the debug menu is open.

*China #1*
