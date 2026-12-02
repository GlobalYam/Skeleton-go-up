# Effects

Particle effects go through one node, `ParticleEmitter`
(`Scripts/Effects/particle_emitter.gd`, extends `GPUParticles3D`). Every particle
setting stays on the node as usual; the script adds a mode, following a node, and
an emission area. The older attack trail (`AttackTrail`, `crackle_trail.tscn`) is
separate and unchanged for now.

## ParticleEmitter

| Export | Meaning |
| --- | --- |
| `mode` | **Continuous**: emits until stopped, like a trail or an aura. **Burst**: fires once (`one_shot`), like an explosion |
| `follow_target` | A node to follow, offset by `offset`. Empty: the emitter stays put |
| `offset` | Where the emitter sits relative to the target's origin, or to where it is spawned |
| `area_shape` | **Point**, **Sphere** (a ball round the emitter) or **Ring** (a flat circle, such as round the feet) |
| `area_radius` | Radius of the area in metres |
| `area_randomness` | 0–1: how far inside the radius particles may start. 0 only on the edge, 1 anywhere. A sphere is its surface at 0, the whole ball above 0 |
| `tint` | Replaces the scene's own colour. Fully transparent keeps it |
| `speed` | Multiplies how fast the particles fly |
| `autostart` | Off: it waits for `play()`, for a burst placed in a scene. `stop()` ends a Continuous one |
| `free_when_done` | Frees the emitter after a burst has played out, or once a followed node is gone and the last particles have faded |

The area, tint and speed are put on a copy of the process material in `_ready()` (`apply_area()`),
so emitters made from one scene never change each other. Call `apply_area()`
again after changing those exports in code.

**Template:** `Scenes/Dynamics/particle_emitter.tscn` is a neutral starting point:
Continuous, 16 plain white squares (no texture, `0.3 m` billboard quads, unshaded,
vertex colour as albedo), a basic upward process material, a 1 m sphere area and
Local Coords off. Make a new effect with **New Inherited Scene** on it (shared
fixes reach the effect) or by duplicating it, then set the texture, colour and
mode. `death_burst.tscn` was made before the template and is a standalone scene.

`ParticleEmitter` must not name `GameManager` or any other class that preloads scenes: a scene
preloaded there with an emitter in it would then be a class cycle, and nothing compiles.

Two ways to use it:

- **From code:** `ParticleEmitter.spawn(scene, at, radius := -1.0, follow := false)`
  adds the emitter to the level (`GameManager.spawn_parent`), so it outlives the
  node it was spawned at and is still freed with the room. A radius below 0 keeps
  the scene's own.
- **In a scene:** place it as a child; it moves with its parent and needs no
  `follow_target`. Use Continuous for an aura.

For a trail that should stay behind as its node moves, turn **Local Coords** off.

**Bleed:** `Scenes/Dynamics/bleed_drip.tscn`, the visual of `bleed.tres`: red crackles
dripping straight down from the surface of a ball round the middle of the body, as big as
the character's `area_radius` (`ConditionData.visual_fits_body`). A stand-in until there is a bleed
particle. The hit flash skips particles under a character, so they keep their colour.

**Sparkle:** `Scenes/Dynamics/sparkle.tscn` (Continuous) and `sparkle_burst.tscn` (Burst), from
`sparkle.png`. Its sheet is 4 x 3 cells with the last two empty, so a sparkle ends a little
before its lifetime does. Attach `sparkle.tscn` to anything with
`ParticleEmitter.spawn(scene, node, -1.0, true)`, place it in a scene, or give it to an
`AttackTrailStrategy`, which takes the crackle's `AttackTrail` or a `ParticleEmitter` (and
colours it like the attack). Coins use both: the `sparkle` and `drop_burst` exports on
`coin_drop.tscn`. A burst is spawned once per drop, not per coin. Each coin that arrives also spawns `pickup_ring`
round the player: `coin_pickup_ring.tscn`, a small `sparkle_ring.tscn` that moves with them.

**Presets:** `sparkle.tscn` (shine), `sparkle_burst.tscn` (burst) and `sparkle_ring.tscn` (a flat halo
that spreads outwards). Use one by instancing it and tuning the instance: `amount`, `lifetime`,
`area_radius`, `tint` and `speed`. The preset and every other use of it stay as they are; editing the
preset changes all of them. The loot chest has one of each: `Shine` (white, until it is opened),
`OpenBurst` and `OpenRing` (yellow, played once the reward is taken). Item pickups have a white
`Shine` too, fitted to the item's size in `ItemPickup._fit_shine()`. In the hub, `ShopTableShine`
(over the ring shop's table) and `WeaponRackShine` (over the rack's weapons) are white instances
placed in `hub.tscn`; move them there if the props move.

## Character outline (experimental)

`CharacterOutline` (a node in `game_manager.tscn`, `Scripts/Rendering/character_outline.gd`) draws
a one-game-pixel outline round the player, the enemies, the shopkeepers and props. Every prop mesh,
and every mesh of the others under their skeleton (so the camera's overlay quad is left out), gets
`character_outline.gdshader` as its `material_overlay`:
the mesh drawn again as its back faces, pushed outwards by one pixelate block on screen (the
`PixelateEffect` block size), so the outline is as wide at any distance. Meshes added later, such as
worn items or a new room's enemies, are found as they enter the tree. `Character.flash()` draws the
outline after its flash and puts it back when the flash ends.

It is the "Character Outlines" checkbox in the settings (Graphics), saved as `outlines` in
`user://settings.cfg` and on by default: `SettingsManager.outlines_changed` turns `enabled` on the
node on and off live. On the node: `color` and `width` (in game pixels). On sharp,
low-poly edges the pushed-out copy can split, leaving small gaps in the outline.

## Screen outline (experimental)

`EdgeOutlineEffect` (`Scripts/Rendering/edge_outline_effect.gd` and `edge_outline.glsl`) outlines
everything on screen from the depth buffer: characters, props and the environment, such as walls
against the sky, the weapon rack and pillars. It sits on `pixelate_compositor.tres` before the
`PixelateEffect` and works in its blocks: for each block's centre pixel (the one pixelate copies to
the whole block) it compares the distance with the four neighbouring blocks, and if one is nearer by
more than `threshold` (0.5 % by default) the block is painted `line_color`. So every line is one
game pixel wide and lies just outside the nearer object, like the character outline. The depth
buffer is reversed (1 near, 0 far), so distance is taken as 1 / depth; only ratios are compared.

Where an object nearly touches what is behind it (a base on the floor) the step is small and no
line is drawn. Debug key `O` (debug menu open) turns it on and off; it is separate from the
"Character Outlines" setting, so the two can be compared.

## Character deaths

Every character (player, enemy, prop) has a **Death** group on its root,
inherited from `Character`:

| Export | Default | Meaning |
| --- | --- | --- |
| `cash_reward` | 1 | Coins dropped on death; the Ring of Greed adds to them (`Player.get_kill_coins`). 0 drops nothing |
| `has_death_effect` | on | Whether a death effect spawns |
| `death_effect` | empty | The `ParticleEmitter` scene for this character. Empty uses the shared `Character.DEFAULT_DEATH_EFFECT`, `Scenes/Dynamics/death_burst.tscn` |
| `area_radius` | 1.0 | Radius of the area the character's effects emit from. Set it per scene to fit the model |

`Character.die()` is what every death shares: it drops `cash_reward` as coins
and spawns the death effect with the character's `area_radius`, centred on
`Character.get_visual_center()`: the middle of the model's meshes, not the feet
(the bat hovers, the ghost is tall). The effect's own `offset` is added on top. The death
states call it once: `EnemyDeath` after telling the room the enemy is gone,
`PropDeath` before the prop breaks apart. Whatever differs per kind stays in its
death state. The player's death does not call it.

The shared effect is loaded when first needed, not preloaded: preloading it in
`Character` makes the character scripts depend on themselves through the effect's
script, and none of them compile.

### Coins

`Character.drop_coins(count)` drops coins from the middle of the model, worth 1 cash each
(`Coin`, `Scripts/Items/coin_drop.gd`). Deaths and the Crown use it. Each coin pops up in a
random direction, bounces at the height of the character's feet (nothing is measured, so the
ground is approximate), waits a random moment and flies to the player in a slight arc
that starts low and rises slowly. It is
collected on arrival, not on touch, so the pop always shows. The numbers are exports on
`coin_drop.tscn`. Coins are added to the level, deferred, since hits and deaths are
physics callbacks. `Coin.collect_all(player)` collects every coin in the level at once, and
`GameManager` calls it when leaving a room or the hub, before the level is freed, and
`PlayerDeath` just before the run ends and is saved.

`death_burst.tscn` is a placeholder: 14 white crackle sprites (`crackle-Sheet.png`)
at 75% opacity, bursting out of a 1 m sphere, mostly upwards (140° spread, up to
6 m/s), drifting for 1.5 s with light gravity and damping. Tune its look in the
editor.
