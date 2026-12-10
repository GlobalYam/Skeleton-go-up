# Adding items in the Godot editor

A step-by-step guide for adding a new item without writing code. Everything here is done in
the Godot editor: the **FileSystem** dock (bottom left), the **Inspector** (right) and the
**Scene** tabs at the top.

You will:

1. make the item's file by copying an existing item,
2. fill in its name, slot, model and picture,
3. give it **stat bonuses** (a `StatBonusStrategy`),
4. optionally give it an **attack effect** such as a particle trail (an `AttackTrailStrategy`),
5. put it somewhere the player can get it,
6. test it.

The programmer-facing details (save data, how the code reads items) are in
[Adding an item](adding-items.md). You don't need them for this guide.

> The screenshots show the Fedora and other existing items; your own item looks the same.

---

## Words used in this guide

| Word | Meaning |
| --- | --- |
| **Item file** | A `.tres` file under `Resources/Items/`. One file is one item. The game finds every item file in that folder by itself; there is no list to add it to |
| **Slot** | Where the item is worn: Head, Chest, Legs, Shoes, Main hand or Off-hand. Hats stack; other slots hold one item |
| **Strategy** | One thing the item does while it is worn: "+2 max health", "attacks leave a trail", "attacks fly backwards". An item can have several. You pick them from a list in the Inspector; they are already written |
| **Asset scene** | The 3D model of an item, a `.tscn` under `Assets/3D/asset_scenes/`. Made by the art side |

---

## 1. Make the item file

The easiest and safest way is to copy an item that is close to the new one.

1. In the **FileSystem** dock, open `Resources/Items/`. Items are sorted by slot:

   | Folder | Items |
   | --- | --- |
   | `Armor/Head/` | Hats and helmets (Fez, Fedora, Crown, Straw hat, Wizard hat, bicycle helmets, hard hats, knight helmets, …) |
   | `Armor/Chest/` | Chestplate, Chainmail, Leather Armor, Plain/Fancy/Stinky Shirt |
   | `Armor/Legs/` | Belt, Cowboy Belt, Skirt, Shorts, Hoodie, Duck floatie |
   | `Armor/Shoes/` | Shoes, Boots, Jester shoes, Jordans, Legwarmers, Sandals, Slippers |
   | `Held/` | Off-hand items (Bottle, Can) |
   | `Weapons/` | Main-hand weapons (see [Weapons](#weapons-are-different) first) |

2. Right-click the item to copy, for example `Armor/Head/item_fedora.tres`, and choose
   **Duplicate…**.
3. Name the copy `item_` and the item's name in lowercase, with `_` between words, for
   example `item_top_hat.tres`, and press **Duplicate**.
4. Double-click the new file. Its settings open in the **Inspector**.

![Duplicating an item in the FileSystem dock](images/adding-items/01-duplicate.png)

> A copy has its own strategies: changing the copy never changes the original.
> Always copy an item **file** (`.tres`). Don't create an item anywhere outside
> `Resources/Items/`, or the game won't find it.

---

## 2. Fill in the basics

With the new item open in the Inspector, change these fields. Everything else can stay as it
was copied.

![The item's fields in the Inspector](images/adding-items/02-inspector-basics.png)

| Field | What to put |
| --- | --- |
| **ID** | A new string. **The next unused number after the low sequence is `67`**, but a descriptive ID such as `item_lantern` is also fine. Never reuse an old ID: saved games remember items by it. IDs `1` and `2` were retired and later reused by Duck floatie and Cowboy Belt, so do not repeat that. Tell the team which ID you took |
| **Item Name** | The name shown in the game, such as `Top hat` |
| **Description** | The vanity/flavor text, such as a funny line in quotes. BBCode works. The tooltip and reward cards show it |
| **Effects** | What the item does, written separately from the vanity text. BBCode works, for example `[color=red]On-hit[/color]: burns`. Reward cards and the weapon rack show it; the tooltip does not |
| **Model** | The item's asset scene. Drag it in from `Assets/3D/asset_scenes/armor/Hats/…`, `armor/Chest/…`, `Off-hand/…`, `weapons/…`. Scene names start with their slot: `hat_`, `chest_`, `legs_`, `shoes_`, `hand_` |
| **Icon** | Only used if the item has no model, and in headless runs. With a model, the game draws the item's picture from the model by itself |
| **Equipment Slot Type** | Pick the slot from the dropdown: Head, Chest, Legs, Shoes, Off Hand. (Hand is for weapons) |
| **Loot Pool → Loot Tags** | Where the item can drop. See [step 5](#5-let-the-player-get-the-item) |
| **Loot Pool → Loot Weight** | How often it drops compared with other items. `1` is normal, `2` twice as often, `0` never. Weapons use `0.1` |
| **Enemy Allowed** | On by default. Turn it off if a random enemy wearing the item would break its attack or look like another enemy (Fedora, wizard hats, knight helmets) |
| **Random Stats → Stat Rolls** | Optional per-drop stat ranges. See [Random stats](#random-stats-optional) |

Press **Ctrl+S** to save.

### About the model

You don't place the model on the character by hand. The game puts it on the skeleton by
itself:

- **Chest, legs and shoes** follow the body when it moves, if the model has a rig (made in
  Blender). Most current scenes have one, including Chestplate and Leather Armor; a model
  without a skin sits fixed on its slot.
- **Hats** sit on the head where they were modelled on Skelly, and stack: the next hat sits on
  the one below. Every hat scene still needs a `Bottom` and a `Top` point (the art side adds
  these).
- **Main-hand and off-hand items** use the placement saved in the item's **Visual Profile**.
- **Off-hand items** go in the left hand.

If a model sits wrong on the character, the fix is in the asset scene or its visual profile,
not in the item. Ask whoever made the model.

### Hats, bags and slots

- Head is a stack: picking up another hat puts it on top, and any hat can be dropped.
- Other slots hold one item. Picking up a replacement drops the old one on the floor.
- The live inventory is equipment-only; its bag panel is hidden and the manager's
  storage is not exposed or saved. An item with **Equipment Slot Type = NONE**
  cannot be picked up in normal play.

---

## 3. Give it stat bonuses (StatBonusStrategy)

Most items change the player's stats. That is done with one **StatBonusStrategy**.

1. In the Inspector, find **Strategies** and click it to open the list.

   ![The Strategies list on an item](images/adding-items/03-strategies-list.png)

2. If there is already a `StatBonusStrategy` in the list (copied items usually have one),
   click it to open it and go to step 4.
3. Otherwise click **Add Element**. A new empty row appears. Click **`<empty>`** on it: a list
   of every strategy opens. Type `Stat` to shorten it and pick **StatBonusStrategy**. (Not
   **StatStrategy**: that is the empty base the others are built on, and does nothing.)

   ![Choosing New StatBonusStrategy](images/adding-items/04-new-stat-bonus.png)

4. Click the new **StatBonusStrategy** to open it. It lists every stat at `0`.

   ![The stats inside a StatBonusStrategy](images/adding-items/05-stat-bonus-fields.png)

5. Type the amount for each stat the item changes. Leave the others at `0`. Negative numbers
   work too, for a downside.
6. **Ctrl+S**.

### Which stats do something

Only use these stats. The others are in the list but nothing in the game uses them yet.

| Stat | What it does | Example |
| --- | --- | --- |
| **Max Health** | More health | `2` = 2 more health |
| **Move Speed** | Walk faster. The player's base speed is 10 | `1` = 10% faster; `-1` = a bit slower |
| **Attack** | Added to every hit's damage, the same for every weapon | `1` = +1 damage |
| **Strength** | Added to damage times the weapon's Strength Scaling: little for fast weapons, much for heavy ones. Use this for damage items | `1` = +0.25 (dagger) to +2.5 (mace) damage |
| **Damage Percent** | Percent more damage after everything else is added | `10` = 10% more |
| **Attack Speed** | Percent more attacks per second | `20` = 20% faster attacks |
| **Attack Velocity** | How fast the swing flies forward (metres per second). Also makes it reach further | `10` = noticeably faster, longer reach |
| **Attack Size** | Makes the swing bigger. The base is 1 | `0.2` = 20% bigger |
| **Crit Chance** | Percent chance a hit is critical. A critical hit always does double damage. The player starts at 10 | `10` = +10 percentage points |
| **Cash Gain** | Extra cash for every enemy killed | `1` = +1 cash per kill |
| **Stance** | How much damage the player can take without flinching | `2` = small hits no longer stagger |
| **Body Size** | Enemy/boss size multiplier, including collision | `2` = twice as big |

**Not used yet:** Defence, Crit Multi, Iframes, Life Steal. **Windup Time** and **Recovery
Time** only matter for enemies; a player's swing timing comes from the weapon.

The inventory screen lists the stats that work. Equip the item and check that the number
changed (see [Test it](#6-test-it)).

### Random stats (optional)

An item can roll a stat each time it drops, for example "2 to 20 max health". This is
**Random Stats → Stat Rolls** in the Inspector:

1. Click **Add Element**, then **`<empty>`** → pick **StatRollRange**.
2. Open it and set:
   - **Stat**: the stat's name in lowercase with underscores, such as `max_health` or
     `attack_speed`;
   - **Min Value** and **Max Value**: the range;
   - **Step**: `1` for whole numbers, `0.5` for halves. Never `0`.
3. **Ctrl+S**.

The rolled number **replaces** the number in the StatBonusStrategy for that stat. It is not
added on top. Keep the authored value as the fallback for old saves.

Items bought in the shop, rings and weapons taken from the weapon rack do not roll. Items from
chests and ground pickups do. The Chestplate currently rolls `15–25` max health; the item
tooltip shows the rolled number, but its range line is currently disabled.

---

## 4. Give it an attack effect (strategies)

Besides stats, an item can change the player's attacks. These are more strategies in the same
**Strategies** list. You add them the same way: **Add Element** → **`<empty>`** → pick one.

### Example: a particle trail (AttackTrailStrategy)

The Can and Duck floatie use this: every swing leaves a crackle of particles behind it.

1. In **Strategies**, click **Add Element**, then **`<empty>`** → pick **AttackTrailStrategy**.
2. Click the new **AttackTrailStrategy** to open it.
3. **Trail Scene**: drag in a trail scene from the FileSystem. The existing ones are
   `Scenes/Dynamics/crackle_trail.tscn` and `Scenes/Dynamics/duck_trail.tscn`.
4. **Offset**: where the trail sits compared with the attack. `(0, 1, 0)` is 1 metre up, the
   height of the swing. Usually leave it.
5. **Ctrl+S**.

![An AttackTrailStrategy with the crackle trail](images/adding-items/06-trail-strategy.png)

#### Making a different-looking trail

A trail is a particle scene. To make a new one without code:

1. Duplicate `Scenes/Dynamics/crackle_trail.tscn` (right-click → **Duplicate…**), for example
   as `fire_trail.tscn`.
2. Open it. Select the root node and change its look in the Inspector:
   - **Process Material → Color**: the tint;
   - **Draw Pass 1 → Material → Albedo → Texture**: the particle picture (a sprite sheet);
   - **Amount** and **Lifetime**: how many particles and how long they stay.
3. Keep these as they are, or the trail breaks:
   - the **script** on the root node (`attack_trail.gd`), which makes it follow the attack;
   - **Local Coords** turned **off**, so the particles stay behind as the attack moves.
4. Save, and use the new scene as the item's **Trail Scene**.

![The crackle trail's settings](images/adding-items/07-trail-scene.png)

### The other attack effects

These already exist and are used by current items. Add them the same way and set the
numbers in the Inspector. Each one says which item uses it, so you can open that item to see
an example.

| Strategy | What it does | Settings | Used by |
| --- | --- | --- | --- |
| **AttackTrailStrategy** | Every attack leaves a particle trail | Trail Scene, Offset | Can, Duck floatie |
| **AttackShapeStrategy** | Changes how long attacks last and how big they are | Lifetime Multiplier (`5` = five times as long), Lifetime Bonus (seconds added), Size (width and length in metres; `0, 0` keeps the weapon's) | Wizard hat, Tophat, Knight helmets, Blue Wizard hat, Duck floatie |
| **AttackGrowOnHitStrategy** | Each attack grows every time it hits something | Size Growth (`0.05` = 5% bigger per hit), Lifetime Bonus (seconds added per hit) | Belt |
| **RandomTurnOnHitStrategy** | After a hit, the attack flies off in a random direction, so it can bounce between enemies | none | Wizard hat |
| **ReverseAttackStrategy** | Attacks come out behind the player, flying the other way | none | Fedora |
| **CashOnHitStrategy** | Coins dropped by everything hit: enemies, pots, the training dummy | Cash Per Hit | Crown |
| **SlowAttackDamageStrategy** | Slow weapons hit harder, fast weapons softer | Reference Cooldown, Min Multiplier, Max Multiplier | Unused (was the Straw hat) |
| **VelocityDamageStrategy** | The faster the attack moves, the more damage (running into enemies counts) | Speed Per Bonus, Bonus Damage, or Damage Per Speed (`0.1` = 10% of the speed) | Bottle, Shoes |
| **SpikesOnCritStrategy** | Critical hits burst spikes out of the enemy | Count, Spike Damage, Speed, Lifetime, Size, Tint | Mace (built into the weapon) |
| **TriggerEffectStrategy** | When something happens (a hit, a crit, an attack, a dash, getting hurt, a coin), gives a **condition** and/or runs **effects** | Trigger, Chance, Condition, Apply To Target, Effects | Skirt, Boots, Shorts, Chainmail, Legwarmers, Hard hats, ... |
| **OnHitConditionStrategy** | The older on-hit-only version of TriggerEffectStrategy | Condition, Chance, Apply To Target | Ghetto Bludgeon weapon |
| **DashCooldownStrategy** | Longer or shorter dash cooldown | Multiplier, Extra Seconds | Childhood Joy, Pirate shoes |
| **SpinDashStrategy** | The player spins like a propeller while dashing (the old dash look) | Enabled, Spin Speed | Childhood Joy |
| **StanceDamageStrategy** | Hits stagger enemies sooner | Stance Damage | Fez |
| **ConditionCritStrategy** | Hits on enemies that have a condition are always critical hits | Condition | Ghetto Bludgeon weapon |
| **KeepConditionStrategy** | The player always has a **condition** while wearing the item: it starts over every time it runs out | Condition | Stinky Shirt |
| **StatMultiplyStrategy** | Multiplies one stat instead of adding to it, such as `0.9` move speed for a 10% slow | Stat, Multiplier | inside the Boots' condition |
| **AttackTintStrategy** | Colours the swing | Tint | Knight helmets |
| **AttackStyleStrategy** | Swaps the attack's whole look for an `AttackStyle` | Style | Duck floatie |
| **AttackSpriteStrategy** | Swaps the swing sprite sheet/animation | Sprite Frames, Animation, Loop Reference Speed | Wizard hat |
| **DashDamageStrategy** | The dash damages enemies | Damage Multiplier, Static Damage | Jester shoes |
| **DashLengthStrategy** | Makes the dash longer | Length Multiplier, Extra Distance | Jordans |
| **FixedDamageStrategy** | Replaces the hit's damage with a fixed number | Damage | Broken Sword weapon |

### Conditions (TriggerEffectStrategy)

A condition only lasts a few seconds. It can hold strategies meanwhile, and do things when it
ticks or runs out, see [Conditions](../conditions.md). Named conditions are files in
`Resources/Conditions/` ("Rapid", "Soaked", "Heat"...): reuse one when it fits.

- **Skirt**: every hit gives the player "Rapid" (faster attacks) for a short time.
- **Boots**: every hit gives the enemy hit "Soaked" (**Apply To Target** is on).
- **Legwarmers**: every dash gives the player "Heat", which ends in a fire wave.

To set one up:

1. Add a **TriggerEffectStrategy** to the item's Strategies, open it and pick its **Trigger**.
2. **Condition**: drag a file from `Resources/Conditions/`. For a new one, make a new
   **ConditionData** file there with a **Condition Name** and a **Description** (what it does,
   such as `-2 move-speed.`). **Duration** on the strategy: 0 keeps the condition's own length.
3. **Duration**: seconds it lasts.
4. The condition's own **Strategies**: add what it does, the same way as on an item. For
   example a **StatBonusStrategy** with Attack Speed `30`, or a **StatMultiplyStrategy** with
   Stat `move_speed` and Multiplier `0.9`.
5. **Apply To Target**: on = the enemy that was hit gets it; off = the player gets it.
6. **Effects** (optional): things that happen on the player at once, such as a **HealEffect**
   or a **SpawnAttackEffect** wave, with or without a condition.
7. Write the item's **Effects** text in the shared format, see
   [Conditions](../conditions.md#how-item-text-describes-them).

With **Stacking** on Stack every hit adds one more copy, with no limit. Keep the numbers small.

The picture is from before conditions replaced buffs: BuffData is now ConditionData.

![An OnHitBuffStrategy with its BuffData open](images/adding-items/08-buff.png)

### Strategies you can't make yourself

Every strategy above is a small script someone wrote. If you want an effect that is not in the
list ("enemies explode", "heal on kill"), describe it to a programmer: once they add a
strategy, it shows up in the **`<empty>`** list for everyone.

---

## 5. Let the player get the item

A new item file does nothing until it is put somewhere. Pick one or more:

### Treasure chests (by tags)

The treasure room's chest offers random items that have the **`treasure`** tag. The treasure
room now appears after the boss. The hub also has a reward chest that opens after a boss clear
and stays available until its one item is claimed, including across restarts.

1. On the item, open **Loot Pool → Loot Tags**.
2. Make sure it has `treasure` (copied items already do), plus the slot word (`head`,
   `chest`, `legs`, `shoes`, `held`, `weapon`) and `armor` for armor. **Add Element** adds a
   tag; type it in lowercase.
3. **Loot Weight** sets how often it shows up compared with the others. Weapons use `0.1`;
   `0` removes it.
4. **Ctrl+S**.

That's all: the item can now drop from treasure chests. A room with a non-empty `Loot Tags`
uses those tags and ignores its explicit `Loot Table`.

In a run, the chest is in the room marked `CHEST`; the treasure room is the one that currently
does this. It offers three distinct choices by default.

### The debug shop

Every item is in the debug shop automatically: Mr. Bones in the hub sells everything in
`Resources/Items/`. There is nothing to add. He only appears while the debug menu is open (see
[Test it](#6-test-it)).

A new item costs **5** cash there. To give it another price, open
`Resources/Shop/hub_stock.tres`, click **Add Element** under **Entries** → **`<empty>`** → pick
**ShopStockEntry**, open it, drag the item into **Item** and set **Price**.

Shop items do not roll random stats. Use a chest or pickup to test rolls.

### Weapons are different

Main-hand weapons are also unlocked at the **weapon rack** in the hub. (A weapon with the
`treasure` tag, like the Dagger, can also drop from chests.) A weapon needs two files: the item
(`Resources/Items/Weapons/…_item.tres`) and its attack numbers
(`Resources/Weapons/…_weapon.tres`: damage, strength scaling, size, speed, timing). To add one,
duplicate both files from an existing weapon (the Dagger is the simplest) and point the new
item's **Weapon** field at the new weapon file. Then add it to
`Resources/Shop/hub_weapon_rack.tres` the same way as a shop price (an entry with the weapon in
**Item** and the unlock cost in **Price**). Taking a weapon from the rack gives a fresh copy
with no stat roll. If you're unsure, ask a programmer to check the weapon file.

### Rings are different

Rings are `RingData`, not item files. To add one, duplicate a file in `Resources/Rings/`, give
it a new `id` and `ring_name`, set its strategies and prices, and add it to
`Resources/Rings/ring_catalog.tres`. The hub ring shop then lists it for buying and upgrading.

---

## 6. Test it

### Quick test: buy it from the debug shop

1. Save the item (**Ctrl+S**).
2. Press **F5** to run the game, and start from the main menu. You begin in the hub.
3. Press **0** to open the debug menu. Mr. Bones the shopkeeper appears in the hub.
4. Walk to him, interact and choose **Browse wares**. Your item is in the list, sorted by slot.
5. Buy it. It goes straight onto the character if its slot is free. A hat stacks; a full slot
   swaps and drops the old item.

Run the game with **F5**, not **F6**: a level run on its own has no HUD, so the shop, inventory
and chest UI don't open there.

Need cash? Kill a few things in a run, or press **C** while the debug menu is open for 9999
cash. Don't press **P** while the debug menu is open: it deletes your save.

### Quick test: a chest with rolls

1. Press **0** to open the debug menu, then **L** to open the room picker.
2. Pick the treasure room. It loads as the next room and clears immediately, spawning its chest.
3. Open the chest and check the reward cards. While the debug menu is open, **R** rerolls the
   chest offers without closing it.

You can also clear a boss and return to the hub; the hub chest then opens with the treasure
room's loot. The reward stays available until you take one item, including across restarts.

### What to check

- The shop shows the item's picture (drawn from its model), name and stats.
- Equipping it puts the model in the right place on the character.
- **Inventory screen** (the stat list): the numbers changed by the right amounts.
- Attack effects happen when you swing (trail, condition, …).
- In a run, it can show up in a treasure chest (if it has the `treasure` tag).
- A rolled item shows one value, and that value survives a save/reload if equipped.
- A second hat stacks on the first.

### If something is wrong

| Problem | Check |
| --- | --- |
| The item is not in the debug shop | It is saved under `Resources/Items/` as `.tres`; **ID** is filled in and not used by another item |
| Two items act as one, or one disappears | Two items have the same **ID**; the registry keeps the first in sorted path order |
| The pickup is invisible | **Model** and **Icon** are empty |
| The item cannot be picked up | **Equipment Slot Type** is **NONE**; equipment-only mode rejects it |
| The model sits wrong on the character | The asset scene needs fixing (rig, visual profile, or where the hat was modelled). Ask the art side |
| A stat does nothing | It is one of the stats that are not used yet (see the stat table) |
| The trail doesn't appear | **Trail Scene** is empty, or the trail scene lost its script or has Local Coords on |
| It never drops from chests | No `treasure` tag, **Loot Weight** is `0`, or another tag in a match-all pool does not match |
| The chest is empty | The tag pool returned nothing, or a `CHEST` room has no `ItemSpawnMarkers` marker |
| The shop item has no rolled stats | Expected: the shop does not roll (see [NP-059](../known-problems.md#np-059-the-shop-does-not-roll-item-stats)) |
| The chest has no range text | Expected: the tooltip's range line is currently disabled; it shows the rolled value |

---

## Checklist

- [ ] Item copied from a similar item and saved in the right `Resources/Items/` folder.
- [ ] New **ID** (next unused number after the low sequence is `67`, or a descriptive string), told to the team.
- [ ] **Item Name**, **Description**, **Effects** (BBCode ok), **Model** and **Equipment Slot Type** set.
- [ ] One **StatBonusStrategy** with only the stats that change.
- [ ] Any attack effects added and their settings filled in.
- [ ] `treasure` and slot tags set, or the item added to an explicit loot table.
- [ ] Bought from the debug shop and tested in a full run (F5).
- [ ] Opened from a chest/pickup and confirmed its rolled value.
- [ ] Saved and reloaded while equipped; the item and roll came back.
