# Adding an item

> Not a programmer? Use [Adding items in the Godot editor](adding-items-in-the-editor.md)
> instead: the same work as step-by-step clicks, with every strategy explained.

This is the editor workflow for adding an item resource and making it
obtainable. It covers the current per-instance random-stat system: an item can
declare stat ranges, and chest/pickup instances roll their own values.

> **Scope:** this guide changes `.tres` resources and existing scenes through the
> Godot editor. It does not add new scripts unless the item needs a new strategy.
> Random stats (save v8), the tag-based loot pool, treasure chests, the hub reward
> chest, the hub shop and the weapon rack are implemented. The shop does **not**
> roll stats. The hub shop is debug-only; the ring shop and weapon rack are normal
> hub content.

---

## 1. Pick the item class

| Class | Use it for | Current state |
| --- | --- | --- |
| `ItemData` | A non-equippable collectible/quest item | Not obtainable in normal play: the equipment-only inventory rejects items with no slot. The manager still has storage code, but the live inventory UI has no bag panel |
| `EquipmentData` | Anything that occupies an equipment slot | The standard class for armor and held items |
| `WeaponItemData` | A main-hand weapon item | Extends `EquipmentData`, adds `weapon: WeaponData` |
| `RingData` | A ring | Bought and upgraded in the hub ring shop; not an `InventoryItem` |
| `WeaponData` | A weapon's attack numbers | Read by the `Weapon` component; not an inventory item |

For a **main-hand weapon**, create two files:

- `Resources/Items/Weapons/<name>_item.tres` — a `WeaponItemData` in `HAND`,
  with its `weapon` pointing at the second file;
- `Resources/Weapons/<name>_weapon.tres` — the `WeaponData` with damage, strength
  scaling, size, timing, strategies, and look.

For a held item that is not a weapon, use `EquipmentData` with
`equipment_slot_type = OFF_HAND` (value `8`). The Bottle and Can are examples.

For a ring, use `RingData` in `Resources/Rings/` and add it to
`Resources/Rings/ring_catalog.tres`. Do not use an `EquipmentData` ring: the
`RING_1`/`RING_2` slots are obsolete for items.

The registry currently finds **55 items** and 8 loot tags at boot.

---

## 2. Choose a unique ID

`id` is the permanent save key. It is a string, not an integer. Current IDs are
a mix of numbers and descriptive strings.

Rules:

- never reuse an ID, even after deleting an item; old saves reference it. IDs
  `1` and `2` were retired and later reused by Duck floatie and Cowboy Belt, so
  old saves can misread them — do not repeat that mistake;
- never leave `id` empty; the registry rejects it;
- keep IDs unique; the registry keeps the first duplicate it scans in sorted path
  order and warns. On a break, rename the newcomer;
- save the item as `.tres` for readable diffs. The registry now also loads `.res`;
- keep the resource under `Resources/Items/`; a save restore cannot find it
  elsewhere.

Current numeric IDs are `1–3`, `8–41`, `45`, `66`, `123`, `212`, `322`, `345`,
`424`, `555`, `2122`, `3223`, and `430589`. Descriptive IDs currently in use are
`ghetto_bludgeon`, `hard_hat_blue`, `knight_hat_purple`, `knight_hat_red`,
`knight_hat_teal`, `knight_hat_yellow`, `blade_dark_rites`, and from 2026-12-10 `backpack_brown`,
`backpack_blue`, `backpack_green`, `backpack_4`, `jacket_brown`, `jacket_camo`, `sleeveless_brown`,
`sleeveless_camo`, `bikini_top`, `high_vis_vest`, `impaling_blades`, `grunge_pants`, `utility_belt`,
`scarlet_tome`, `enchanted_tome`, `screwdriver`, `spiky_shield`, `dark_tome`, `luminous_tome`, `wrench`,
`love_potion`, `grunge_pants_blue`, `reverberation_blade`, `spear` and `staff`. `stinky_shirt_cloud` was removed on 2026-12-09:
do not reuse it.

Use any string not in that list. For a numeric ID, `67` is the next unused
number above the current low range. A descriptive ID such as `item_lantern`
avoids collisions entirely. Check the boot log's item list before committing.

See [NP-033](../known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id)
and [NP-048](../known-problems.md#np-048-room-and-item-registry-order-is-filesystem-dependent).

---

## 3. Create the resource

### Recommended: duplicate a template

1. In the FileSystem dock, duplicate the closest existing resource:
   - main-hand weapon: `Resources/Items/Weapons/sword_item.tres` (Dagger is the
     simplest);
   - head armor: `Resources/Items/Armor/Head/item_fedora.tres`;
   - chest/legs/shoes: the matching armor resource;
   - held item: `Resources/Items/Held/item_bottle.tres`.
2. Name it `item_<name>.tres` (lowercase, `_` between words), for example
   `Resources/Items/Armor/Head/item_crown.tres`. Weapons use
   `<name>_item.tres`.
3. Open it and change every field in step 4, especially `id`.
4. Save with **Ctrl+S**.

Duplicating keeps the correct script class and a known-good field layout.

### From scratch

1. Right-click the target folder under `Resources/Items/`.
2. Choose **Create New → Resource…**.
3. Search for **EquipmentData**, **WeaponItemData**, or **ItemData**. Rings are
   `RingData` under `Resources/Rings/`.
4. Save as `item_<name>.tres`.
5. Fill in the fields below.

Do not save the resource outside `Resources/Items/` (or `Resources/Rings/` for a
ring).

---

## 4. Fill in the fields

### All items

| Field | Required | Notes |
| --- | --- | --- |
| `id` | Yes | Unique, permanent, non-empty. See step 2 |
| `item_name` | Yes | Shown in pickups, tooltips, and logs |
| `description` | Yes | Vanity/flavor text shown below the item's effects. BBCode is supported |
| `effects` | No | What the item does, written separately from the vanity text. BBCode is supported |
| `icon` | Recommended | `Texture2D` fallback when the item has no `model`, and in headless runs |
| `model` | Recommended | Scene from `Assets/3D/asset_scenes/`. Shown on the ground, on reward cards, in the shop/rack and on the player |
| `is_stackable` | No | Leave `false` for rolled items. Stacking is a placeholder |
| `max_stack_size` | No | Leave `1` unless you intentionally use unrolled stacks |
| `strategies` | No | What the item does while worn |
| `loot_tags` | No | Tags used by the working automatic loot pool |
| `loot_weight` | No | Pool weight; `0` removes it from tag pools |
| `enemy_allowed` | No | Default `true`. Wild-card enemies may wear/hold this. Turn off for items that break on an enemy (Fedora), would disguise one (wizard hats, knight helmets) or are far too big for a lil guy (Spear, Staff, Halberd) |
| `stat_rolls` | No | Per-instance stat ranges. This is the random-stat feature |
| `quality_names` | No | Optional labels, worst to best; not displayed yet |

Write `effects` in the shared format: one red trigger per line (`[color=red]On-hit[/color]: ...`),
named conditions in quotes. Don't define them in the item: the UI adds each condition's definition
from its file in `Resources/Conditions/` (its `description`). See
[Conditions](../conditions.md#how-item-text-describes-them) and [Item text style](item-text-style.md).

`description` and `effects` are rendered in `RichTextLabel`s (item tooltip,
reward cards, weapon rack), so tags such as
`[color=red]On-hit[/color]: burns the target` work. Keep gameplay text in
`effects`; keep jokes and lore in `description`. The tooltip shows `description`;
reward cards and the weapon rack show `effects`.

A pickup with no `model` and no `icon` is invisible but still has an interaction
area. A pickup's model is drawn at the size it has on the player
(`EquipmentVisuals.drawn_scale()`: 1.7 for worn items, the placement's scale for
held ones), so it does not change size when picked up. It is lifted so its lowest
point rests on the pickup's origin, so dropped items and room loot sit on the
floor instead of sinking into it. Spawn markers should therefore be placed at
floor height. On the floor the item turns slowly and floats up and down a little
(`ItemPickup`'s Idle motion exports), with white sparkles round it (a `Shine`
instance of the sparkle preset, fitted to the model's size).

### How worn items are shown

`EquipmentVisuals` (on the player model's `Skeleton3D`) attaches the item's
`model` by slot. Every wearable is modelled on a copy of Skelly at Blender
scale, so nothing is tuned per item:

| Slot | How it is attached |
| --- | --- |
| Chest, Legs, Shoes | Rigged: skinned meshes move onto the player's skeleton and bend with it. Most current scenes are rigged, including the belt, chestplate and leather armor. Check a new model for a skin; a rigid mesh falls back to the slot's bone |
| Head | Fixed to `SocketHead` where it was modelled on Skelly. Hats **stack**: the bottom hat sits where it was modelled, and each hat above it stands upright with its `Bottom` on the lower hat's `Top` |
| Main hand, Off-hand | The placement in the item's `visual_profile`, tuned per item (see [Hand placements](#hand-placements)). `SocketHandRight` and `SocketHandLeft` both follow the hand bones (`Skelly_hand_R`/`_L`) |

`EquipmentData.visual_profile` is optional. Its `visual_scene` overrides
`model`; its `placements` are used for hand/off-hand items and hold
`equipment_slot`, `socket_name`, `local_transform`, `visual_scale`,
`auto_center`, and `world_offset`. `auto_center` should stay off for held items
whose origin is the grip.

Asset scene names start with the slot: `hat_`, `chest_`, `legs_`, `shoes_`,
`hand_`. The directories are `Assets/3D/asset_scenes/armor/Hats`,
`armor/Chest`, `armor/Legs`, `armor/Shoes`, `Off-hand`, and `weapons`.
To move how a worn item sits, edit its asset scene, not the item. Held items are
the exception: they use the hand placement on the item. Pickups and reward
cards centre worn items on their mesh, since they are modelled at body height.

### Hand placements

Every held item starts from one of two grips, and only moves the model inside it:

- **Main hand:** the Sword's `local_transform` (tuned by hand, `visual_scale`
  1). Other weapons keep its rotation and change only the origin, so the hand
  slides along the handle. The Halberd, Spear and Staff are held about a third
  up the shaft; the others use the Sword's numbers as they are (the Ghetto
  Bludgeon has its own origin). Enemies put the same placement on their
  `WeaponPoint`, so a weapon tuned this way also fits them.
- **Off-hand:** the Sword's grip mirrored to the left hand, rotation only
  (the Bottle's rotation). Each item moves its grip point into the hand: the
  middle of the Bottle, Can and Love-potion, the spine of a book, the handle of
  a tool. Books, the Screwdriver and the Wrench are also turned a quarter turn
  so their long side runs through the hand. The Spiky shield sits on the back of
  the hand, face out. The two off-hand blades keep the Sword's size in the
  basis. The Reverberation-blade uses the Sword's model size, so its
  `visual_scale` is 1 (it had the default 58.8 and was drawn about 60 times too
  big). The Blade of Dark-Rites model is tiny, so it keeps the default on top.
- **Size:** `visual_scale` is 100 for the Bottle, Can and books, 70 for the
  Love-potion, Screwdriver and Wrench, and the default 58.8 for the shield.

Both hands are closed fists in game: the `hand closed` blend in `player_model.tscn` filters the
finger bones of both hands (the left ones since 2026-12-10; before, off-hand items rested in an
open palm). The grips are made for that fist, like the Sword's. The left socket
(`SocketHandLeft` on `Skelly_hand_L`) is an exact mirror of the right one.

To tune a new held item: copy the grip of a similar item, then move the origin
until the hand holds the right part, looking from the front and the side at
idle and mid-swing. Edit the `.tres` as text; saving it from a running game
strips its `uid`s.

### Item pictures

The UI never needs a hand-made icon for an item with a `model`.
`ItemRender.icon_for(data)` renders the model once (3/4 view, see-through
background, 128×128) and caches the picture; equipment slots, the tooltip, the
shop and the equipment list use it. The chest's reward cards and the
weapon rack show the model turning slowly instead (`ItemSpinView`, and the card's
own view). Headless runs do not render, so they show `icon`.

### EquipmentData only

| Field | Notes |
| --- | --- |
| `equipment_slot_type` | See the enum table below |
| `visual_profile` | Optional scene override and hand placements |

| Value | Slot |
| --- | --- |
| `0` | `NONE` (cannot equip) |
| `1` | `HAND`, main hand; use `WeaponItemData` |
| `2` | `HEAD`; hats stack |
| `3` | `CHEST` |
| `4` | `LEGS` |
| `5` | `SHOES` |
| `6` | `RING_1` (obsolete; rings use `RingData`) |
| `7` | `RING_2` (obsolete) |
| `8` | `OFF_HAND`: held items that are not weapons |

### Fixed stat bonuses

Add one **`StatBonusStrategy`** to `strategies` and set every stat the item
changes; leave the rest at 0. The strategy is saved inside the item's `.tres`.

| `stat` | Effect |
| --- | --- |
| `max_health` | Adds to the player's max health |
| `move_speed` | Adds to move speed. The player's base is 10 |
| `attack` | Added to weapon damage, the same for every weapon (so it is worth most to fast ones) |
| `strength` | Added to weapon damage times the weapon's `strength_scaling`. Prefer it over `attack` for damage items |
| `damage_percent` | Percent more damage after weapon damage, attack and strength are added |
| `attack_speed` | Percent more attacks; shortens the weapon cooldown |
| `attack_velocity` | Flat m/s added to attack travel speed |
| `attack_size` | Multiplies the weapon's attack size |
| `crit_chance` | Percent chance a hit crits. A crit always does double damage; `crit_multi` is not read |
| `cash_gain` | Extra cash per enemy kill, flat |
| `stance` | Damage shrugged off before a hit staggers |
| `body_size` | Multiplies an enemy's model and collision. Meant for bosses |
| `defence`, `crit_multi`, `iframes`, `life_steal` | Displayed only; not read by combat |
| `windup_time`, `recovery_time` | Enemy-only timing; the player's timing comes from `WeaponData` |

### Random stat ranges

Add elements to **Random Stats → `stat_rolls`**. Each element is a
`StatRollRange`:

| Field | Meaning |
| --- | --- |
| `stat` | A stat name from `CharacterStats.stat_names()` |
| `min_value`, `max_value` | Inclusive range; order is normalized |
| `step` | `1` for whole numbers, `0.5` for halves; never 0 |
| `distribution` | Optional `Curve` sampled 0–1; null is uniform |

**The roll replaces the authored value for that stat.** It does not add to it.
This lets the Chestplate keep its authored `max_health = 15` as the fallback for
old saves while new instances roll 15–25.

Worked example — Chestplate 15–25 max health (the current resource):

1. Open `Resources/Items/Armor/Chest/item_chestplate.tres`.
2. Under **Random Stats**, the existing `StatRollRange` has:
   - `stat` = `max_health`
   - `min_value` = `15.0`
   - `max_value` = `25.0`
   - `step` = `1.0`
3. Save.
4. Keep the existing `max_health = 15` in the base `StatBonusStrategy`.

The editor writes a sub-resource similar to:

```text
[sub_resource type="Resource" id="StatRollRange_chest_health"]
script = ExtResource("stat_roll_range")
stat = &"max_health"
min_value = 15.0
max_value = 25.0
step = 1.0
```

and on the item:

```text
stat_rolls = Array[ExtResource("stat_roll_range")]([SubResource("StatRollRange_chest_health")])
```

What happens:

- a new chest or pickup instance rolls 15–25 max health;
- the tooltip and equipment panel show the rolled value;
- the range line (`Rolled: Max Health 19 (Max Health 15..25)`) exists in
  `item_tooltip.gd` but is currently commented out, so only the final value is
  visible;
- the item saves `item_rolls["CHEST"]` with the value and seed;
- an old save without rolls keeps the authored `+15`;
- two rolled chestplates never stack.

Many current items already use rolls: weapons roll damage/attack speed, the Can
rolls attack speed and velocity, and most armor rolls one or two stats. Do not put
`stat_rolls` on an item with `is_stackable = true`.

### Quality names (optional, not wired)

`quality_names` is exported for a future quality label:

```text
quality_names = ["Crude", "Fine", "Superior", "Masterwork"]
```

Nothing currently displays it. Adding quality labels is a separate UI change.

### Attack and condition strategies

To change the attack itself, add strategies to `strategies`. Current classes:

| Strategy | What it does | Used by |
| --- | --- | --- |
| `AttackTrailStrategy` | Leaves a particle trail (`trail_scene`, `offset`) | Can, Duck floatie |
| `AttackShapeStrategy` | Changes lifetime (multiplier, then `lifetime_bonus` seconds) and/or hitbox size | Wizard hat, Tophat, Knight helmets, Blue Wizard hat, Duck floatie |
| `AttackGrowOnHitStrategy` | Grows every time it hits (`size_growth`, `lifetime_bonus`) | Belt |
| `RandomTurnOnHitStrategy` | Turns to a random direction after a hit | Wizard hat |
| `ReverseAttackStrategy` | Attacks come out behind the player | Fedora |
| `CashOnHitStrategy` | Coins per hit (`cash_per_hit`) | Crown |
| `SlowAttackDamageStrategy` | Slow weapons hit harder (`reference_cooldown`, min/max multiplier) | Unused since 2026-12-09 (was the Straw hat) |
| `VelocityDamageStrategy` | Faster attacks do more damage (`speed_per_bonus`, `bonus_damage`, or `damage_per_speed` for a straight percent) | Bottle, Shoes |
| `SpikesOnCritStrategy` | Critical hits burst spikes (`count`, `spike_damage`, `speed`, `lifetime`, `size`, `tint`) | Mace weapon |
| `TriggerEffectStrategy` | On a trigger (on-hit, on-crit, on-attack, on-dash, on-hurt, on-cash), by `chance`: gives a `condition` to the holder or, with `apply_to_target`, the other one involved, and runs `effects` (heal, count down, extend, spawn an attack, spin) on the holder. See [Conditions](../conditions.md#triggers) | Most items with an effect: Skirt, Boots, Shorts, Cowboy Belt, Legwarmers, Chainmail, Hard hats, Pirate hat... |
| `OnHitConditionStrategy` | The older on-hit-only form of the above | Ghetto Bludgeon weapon |
| `TakeCritsStrategy` | Inside a condition: every hit the holder takes crits | "Vulnerable" |
| `DashCooldownStrategy` | Changes the dash cooldown (`multiplier`, `extra_seconds`) | Childhood Joy, Pirate shoes |
| `SpinDashStrategy` | The old dash look: the player spins (`spin_speed`, 20 rad/s) instead of playing the dash animation; untick `enabled` to switch it off | Childhood Joy |
| `StanceDamageStrategy` | Every hit counts `stance_damage` more towards a stagger | Fez |
| `ConditionCritStrategy` | Always crits enemies that have a condition | Ghetto Bludgeon weapon |
| `KeepConditionStrategy` | Keeps a condition on the player while worn | Stinky Shirt |
| `StatMultiplyStrategy` | Multiplies a stat instead of adding (`stat`, `multiplier`) | Inside the Boots' condition |
| `AttackTintStrategy` | Tints the swing (`tint`) | Knight helmets |
| `AttackStyleStrategy` | Swaps in an `AttackStyle` model/sprite | Duck floatie |
| `AttackSpriteStrategy` | Swaps the swing `SpriteFrames`/animation | Wizard hat |
| `DashDamageStrategy` | Dash deals damage (`damage_multiplier`, `static_damage`) | Jester shoes |
| `DashLengthStrategy` | Changes dash distance (`length_multiplier`, `extra_distance`) | Jordans |
| `FixedDamageStrategy` | Replaces damage with a fixed value | Broken Sword weapon |

The Can (`Resources/Items/Held/item_can.tres`) is the simplest attack example:
`StatBonusStrategy` with `attack_speed` 20 and `attack_velocity` 10, plus
`AttackTrailStrategy` with `trail_scene = crackle_trail.tscn`.

Conditions last a few seconds and can hold their own strategies. See
[Conditions](../conditions.md). Pickups, chests, the shop and the rack share the
same strategy data; strategies keep no state. One `.tres` may be shared by many
items; anything that changes during one attack belongs on the `Attack`.

---

## 5. Make the item obtainable

Creating the `.tres` does not place it anywhere. Use one of the current paths.

### A. Tag-based loot pools (recommended, working now)

The treasure room's chest offers random items tagged **`treasure`**. This is the
normal way to make an item obtainable.

1. On the item, open **Loot Pool → Loot Tags**.
2. Add `treasure`, plus the slot word (`head`, `chest`, `legs`, `shoes`,
   `held`, `weapon`) and `armor` for armor. Current tags are `treasure`, `armor`,
   `head`, `chest`, `legs`, `shoes`, `held`, `weapon`.
3. Set **Loot Weight** (`1` is normal, `2` twice as likely, `0` never). Regular
   armor uses 1; weapons use `0.1` so they stay rare.
4. Save.

How the room picks offers:

- `RoomData` with a non-empty `loot_tags` uses the tag pool and **ignores**
  `loot_table`;
- `loot_tags_match_all = true` (the default) requires every listed tag; set it
  false for "any of these";
- `loot_exclude_ids` removes specific item IDs;
- `ItemFactory.pick_room_items()` uses `ItemRegistery.pick_weighted()`, preferring
  items for empty player slots (weapons are left out of that first pass, so bare
  hands do not make weapons common);
- when every pool slot is full, one offer is forced to a hat, because hats stack;
- a chest shows distinct item resources, then `ItemFactory.create()` rolls each
  offer.

`Resources/Rooms/Treasure/01Treasure.tres` uses `loot_mode = CHEST`,
`loot_tags = ["treasure"]`, and the default `loot_choice_count = 3`. The treasure
room now appears **after the boss**, not from a normal door roll.

### B. Explicit room loot table (still supported)

1. Open the room's `RoomData` under `Resources/Rooms/`.
2. Expand `loot_table`.
3. Add an array element and drag the item resource into it.
4. Set `loot_mode`, `loot_count` (pickups) or `loot_choice_count` (chest), and
   save.

`loot_table` is only used when `loot_tags` is empty. `BaseRoom` calls
`ItemFactory.pick_room_items()` on clear. A `CHEST` room spawns one `LootChest`
at the first marker; a `PICKUPS` room spawns up to
`min(loot_count, marker_count)` items. The explicit-table shuffle is no longer
biased.

For `PICKUPS`, the room scene needs one direct `Marker3D` under
`ItemSpawnMarkers` per item. For `CHEST`, one marker is enough.

### C. Hub shop

The hub's debug shopkeeper (`Shopkeeper` with `stock_every_item = true`) sells
every item in `ItemRegistery`, sorted by slot then name. He is debug-only: a
`DebugOnly` child hides him until the debug menu is open. `hub_stock.tres` now
only sets prices: a listed item keeps its entry's price, any other costs
`default_price` (5).

To set a price:

1. Open `Resources/Shop/hub_stock.tres`.
2. Add a `ShopStockEntry` to `entries` and assign the item's `ItemData`.
3. Set `price`; leave `stock = -1` for unlimited, or set a finite count.
4. Save and test a purchase through the shopkeeper.

**Shop items do not roll yet.** `ShopPanel` creates
`InventoryItem.new(entry.item)` for the preview and the purchase, so a shop item
has empty `rolled_stats`. See
[NP-059](../known-problems.md#np-059-the-shop-does-not-roll-item-stats). Use a
chest or pickup to test rolls.

### D. Hub reward chest

`Scenes/Levels/hub.tscn` has a `LootChest` with `hub_reward = true` and
`hub_loot_room` pointing at the treasure resource. It offers loot while
`RunManager.hub_reward_pending` is true. A boss clear sets it; the flag is saved
in `GameData.is_hub_chest_unlocked` and restored on load, so the chest survives a
restart until its one item is claimed. Otherwise it stays chained and closed. The
offers are rolled like any chest, so this is the easiest place to see a new item
with random stats without starting a run.

### E. Weapon rack

Main-hand weapons are also unlocked at the hub **weapon rack**
(`Resources/Shop/hub_weapon_rack.tres`). A weapon needs both files, and the item's
**Weapon** field must point at its `WeaponData`. Add a `ShopStockEntry` with the
weapon item and an unlock price. Buying unlocks it permanently; taking it gives
a fresh copy with **no stat roll**. Unlocked IDs save in
`PlayerStats.unlocked_weapon_ids`; putting the weapon away keeps it unlocked.
A weapon with the `treasure` tag (Dagger, weight 0.1) can also drop from a chest.

### F. Ring shop

Rings are not items in the inventory. Add a `RingData` to
`Resources/Rings/ring_catalog.tres`; the hub's `RingShop` lists every catalog
ring, sells the first level, and upgrades it for an increasing price. Rings do
not use `stat_rolls`; each level repeats the ring's strategies.

### G. Hub pickup

The hub has no free `ItemPickup` instances. To add one:

1. Open `Scenes/Levels/hub.tscn`.
2. Instantiate `Scenes/Items/item_pickup.tscn` as a child.
3. Assign `item_data` in the Inspector.
4. Place it above the floor.
5. Save and test.

`ItemPickup._ready()` rolls the item with `ItemFactory.create()`. The pickup
respawns whenever the hub scene is recreated, so do not add free pickups unless
that repeatable source is intended.

### H. Do not hand-place run-room pickups

Use `ItemSpawnMarkers` and the room's loot config for run loot. Hand-placed
pickups are not tied to the room clear and are cleared on room change.

---

## 6. Test the item

1. Run the headless boot check:

   ```bash
   godot --headless --path . --quit-after 5
   ```

   The item count should increase by one:

   ```text
   ItemRegistery: 55 items, 8 tags
   ```

   (55 before your item. The room count is currently 18:
   `Loaded 18 rooms into the pool.`)

2. Start the full game from the main menu. Do not run the item scene alone.
3. Obtain the item:
   - **Chest:** the hub reward chest after a boss, or use debug menu **0** then
     **L** to load the treasure room;
   - **Shop:** the debug shop, but remember it does not roll stats;
   - **Weapon rack:** a weapon is unlocked once and taken without a roll;
   - **Hub pickup:** confirm the model and interaction.
4. Check the item:
   - correct slot or rejected if it has none;
   - icon and name in the inventory;
   - tooltip shows the expected fixed stats;
   - if it has `stat_rolls`, the tooltip shows the rolled value (the range line
     is currently disabled);
   - equipping changes the stat sheet and gameplay for max health, move speed,
     attack, strength, damage percent, attack speed, attack velocity, attack
     size, crit chance, cash gain, or stance.
5. Save by quitting from the hub, relaunch, and confirm:
   - equipped items restore by ID;
   - rolled values on equipped items are identical, not rerolled;
   - a save from before rolls keeps the authored value.
6. Bag storage is inactive and not saved. Only equipped items and the bottom hat
   restore.

### If the item does not appear

| Symptom | Check |
| --- | --- |
| Item count did not increase | Resource outside `Resources/Items/`, empty `id`, or not an `ItemData` |
| Item count increased but count is wrong | Duplicate `id`, or an extra `.tres` in the folder |
| Warning "duplicate item id" | Two resources share an `id`; the first in sorted path order wins |
| Pickup is invisible | `model` and `icon` are empty, or the `ItemPickup.model_scene` fallback is empty |
| Pickup cannot be reached | Interact area is above/below the floor, or collision is missing |
| Item cannot be picked up | `equipment_slot_type` is `NONE`; equipment-only mode rejects it |
| Equip does nothing | Wrong slot, or the main hand received a non-`WeaponItemData` |
| Tooltip has no icon/name | `icon` / `item_name` not set |
| Fixed bonus has no gameplay effect | Only max health, move speed, attack, strength, damage percent, attack speed, attack velocity, attack size, crit chance, cash gain, and stance are read |
| No rolled value | No `stat_rolls`; item came from the shop or weapon rack; or an old save was loaded |
| Rolled value changes on reload | Save did not write `item_rolls`; check `populate_save_data()` and `export_equipped_rolls()` |
| Two rolled items merged | `can_stack_with()`/`_add_to_existing_stack()` should block rolls |
| Chest is empty after setting tags | No item matches all tags, all weights are 0, or every candidate is excluded |
| Chest has no offers | `CHEST` mode with no `ItemSpawnMarkers` marker; check the error log |
| Item vanishes after reload | Save predates the item, ID changed, or the item is outside `Resources/Items/` |
| Stack count resets to 1 | Known save limitation; quantity is not stored |

---

## 7. Checklist

- [ ] Resource saved under `Resources/Items/` as `.tres`.
- [ ] `id` is new, non-empty, and recorded; `67` is the next unused number above the current range, or use a descriptive string.
- [ ] `item_name`, `description`, and `icon` set; BBCode checked if used.
- [ ] `model` set or the pickup is deliberately invisible.
- [ ] Class is `EquipmentData`/`WeaponItemData` for anything equippable.
- [ ] `equipment_slot_type` matches the intended slot; held non-weapons use `8`.
- [ ] Fixed bonuses are one `StatBonusStrategy`; unaffected stats at 0.
- [ ] If random: `stat_rolls` ranges added, `step` is not 0, and the item is not stackable.
- [ ] If random: the authored value for each rolled stat is kept as the legacy fallback.
- [ ] `treasure` and slot tags set, and `loot_weight` above 0, or the item is in an explicit `loot_table`.
- [ ] Chest room has a marker; pickup room has enough markers for `loot_count`.
- [ ] Headless boot shows one more registered item (`56 items` after this one).
- [ ] Full-game chest/pickup, tooltip, equip, save/reload test passed.
- [ ] Rolled value survives a save/reload.
- [ ] Old save still shows the authored value.

---

## 8. Current limitations

- The shop does not roll item stats ([NP-059](../known-problems.md#np-059-the-shop-does-not-roll-item-stats)).
- The weapon rack and shop give fresh unrolled copies by design.
- `quality_names` is not displayed.
- `ItemData` collectibles cannot be obtained while the live inventory is equipment-only.
- Bag storage is inactive and not saved; only equipped items and the bottom hat restore.
- `defence`, `crit_multi`, `iframes`, and `life_steal` are not read by combat.
- The registry keeps the first duplicate ID in sorted path order and ignores
  items outside `Resources/Items/` ([NP-033](../known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id)).
- The tag pool is implemented, but room-pool scan order remains filesystem
  dependent ([NP-048](../known-problems.md#np-048-room-and-item-registry-order-is-filesystem-dependent)).

For the full current-state list, see [Inventory](../inventory.md) and
[Known problems](../known-problems.md).

*China #1*
