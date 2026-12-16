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
again after changing those exports in code. Emitters of the same scene with the same area, tint
and speed share one copy (all the coins' sparkles are one material), so never change a spawned
emitter's process material in place: set its exports and call `apply_area()`. An emitter only
runs `_physics_process` while it follows a node. `AttackTrailStrategy` keeps one tinted copy per
colour, shared by every attack of that colour.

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

## Effect limits and the Low Effects setting

So big fights don't tank low-end PCs, effects are capped (`SettingsManager.max_emitters()` and
`max_texts()`):

| | High (default) | Low |
| --- | --- | --- |
| Particle effects alive at once (`ParticleEmitter.spawn`) | 200 | 60 |
| Floating texts on screen (`FloatingTexts`) | 64 | 24 |
| Particles made per effect (`amount_ratio`) | all | half |

`ParticleEmitter.spawn()` counts the emitters it made and returns null once the cap is reached, so
the effect is skipped (callers already handle null). Floating text past its cap reuses the oldest.
Emitters placed in scenes and coins themselves (they are cash) are not capped. The
"Low Effects" checkbox in the settings (Graphics) is saved as `low_effects` in
`user://settings.cfg`, off by default; the numbers are constants at the top of
`Scripts/Managers/settings_manager.gd`.

## Character outline (experimental)

`CharacterOutline` (a node in `game_manager.tscn`, `Scripts/Rendering/character_outline.gd`) draws
a one-game-pixel outline round the player, the enemies, the shopkeepers and props. Every prop mesh,
and every mesh of the others under their skeleton (so the camera's overlay quad is left out), gets
`character_outline.gdshader` as its `material_overlay`:
the mesh drawn again as its back faces, pushed outwards by one pixelate block on screen (the
`PixelateEffect` block size), so the outline is as wide at any distance. The block is worked out
from the real window height (`CharacterOutline.render_height()`), as the effect does: the UI canvas
height (`get_visible_rect()`) is the stretched 1152×648 canvas and made the outline thinner than a
block, and different at every window size and aspect ratio, until 2026-12-09. Meshes added later, such as
worn items or a new room's enemies, are found as they enter the tree. `Character.flash()` draws the
outline after its flash and puts it back when the flash ends.

Meshes that cut holes by alpha, such as the tuft cards on the knight helmets (`Gear_Master.gdshader`,
alpha cut 0.3), get `character_outline_cutout.gdshader` and `flash_cutout.gdshader` instead:
the same outline and flash, but reading the mesh's own texture and leaving out the pixels it
leaves out, so a card is not drawn as a solid black or white rectangle. `CharacterOutline.cutout_of()`
finds them: a ShaderMaterial with `ALPHA` in its code and an `albedo_texture` parameter, or a
StandardMaterial3D with alpha scissor or hash. One material per texture; every other mesh keeps
the plain shaders. A character's flash materials are kept per kind of mesh (texture, outlined or
not), as each needs its own outline as next pass.

It is the "Character Outlines" checkbox in the settings (Graphics), saved as `outlines` in
`user://settings.cfg` and on by default: `SettingsManager.outlines_changed` turns `enabled` on the
node on and off live. On the node: `color` and `width` (in game pixels). On sharp,
low-poly edges the pushed-out copy can split, leaving small gaps in the outline.

## Character deaths

### Dissolve

`Dissolve.run(root, duration, edge_color, delay, skip)` (`Scripts/Rendering/dissolve.gd`)
eats a model away in blocks with a glowing edge, and returns its tween (owned by
`root`; add a callback to free it). The shader (`dissolve.gdshader`) draws each
mesh's own texture and colour unshaded, like Gear_Master. One material per texture,
colour and edge colour is shared; progress and the model's height range are instance
uniforms. Shader exports: `block_size` 0.08 m, `edge_width` 0.1, `height_bias` 0.6
(feet first, noisy), `alpha_cut` 0.3. The materials are swapped for good, the outline
and any hit flash are removed (`Character.stop_flash()`). Meshes it can't copy
(half-transparent ones, shaders without `albedo_texture`) fade with `transparency`
instead. Used by `EnemyDeath` (`despawn_time` 1.25, `dissolve_time` 1.0,
`dissolve_color`, all per scene) and `PlayerDeath` (items only). Meant for the
gargoyle crumble next.

### Death exports

Every character (player, enemy, prop) has a **Death** group on its root,
inherited from `Character`:

| Export | Default | Meaning |
| --- | --- | --- |
| `cash_reward` | 1 | Coins dropped on death (2 on elites, 10 × floor on the boss); gold gain multiplies them (`Player.get_kill_coins`). 0 drops nothing |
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
`PlayerDeath` just before the run ends and is saved. A coin that arrives is one cash gain, and
so one On-gold-gained trigger; `collect_all` pays every coin as one gain, one trigger.

A coin is a spinning camera-facing quad, `Sprite` in `coin_drop.tscn`, drawn by
`Scripts/Rendering/coin_sprite.gdshader` (shared `Scenes/Items/coin_sprite_material.tres`) from
`Assets/2D/Effects/coin_spritesheet.png`: 6 x 5 cells of 128 px, 28 frames (the last cell is empty
and the one before it is the same as the first). `Coin._process` picks the frame (an instance
uniform), one turn every half second as the old 3D coin, from a random start so a drop's coins
don't spin in step; it stops while the game is paused. Unshaded, nearest filtering, no shadow (a
billboard's shadow turns with the camera). The shader also draws the **outline**: dark pixels
round the coin, one pixelate block wide like the character outline. `CharacterOutline` sets its
width and colour, and 0 width when the Outlines setting is off. The quad is 1.5 cells wide
(0.0033 m a sheet pixel) because the cells have almost no margin for the outline. Not an
`AnimatedSprite3D`: sprites can't carry the outline, and identical quads are drawn together. The 3D coin model
(`coin.tscn`) is still the decoration on the table in combat room 11.

`landing_dust.tscn` (the player intro's landing, see [Player](player.md#intro)) is a
grey-brown copy of it thrown out low. `death_burst.tscn` is a placeholder: 14 white crackle sprites (`crackle-Sheet.png`)
at 75% opacity, bursting out of a 1 m sphere, mostly upwards (140° spread, up to
6 m/s), drifting for 1.5 s with light gravity and damping. Tune its look in the
editor.

## Healing and floating text

Every heal that adds health, from any source (chest, healing pool), goes through
`HealthComponent.heal()`, which sends `healed(amount)` with the health really added
(never past max health), plays the `HEAL` sound and shows on the character:

- `heal_burst.tscn`, a green instance of the sparkle burst preset. It is a placeholder for a
  "+" sprite effect a teammate is making; swap the scene in `HealthComponent.HEAL_EFFECT`.
- A green "+N" as floating text; quick heals add up into one number.

A heal at full health adds nothing and shows nothing.

### Floating text

Damage numbers, heals and short lines said by characters (barks) are all floating text. Each one is a
`FloatingText` (`Scripts/Effects/FloatingText/floating_text.gd`): a `CanvasGroup` holding a
`RichTextLabel`, drawn on the screen and placed every frame over a point in the world. The
`FloatingTexts` autoload (`floating_texts.gd`) pools them on canvas layer -1, above the 3D world
and below the HUD and menus, so they are never hidden by walls and are the same size at any
distance. They pause with the game. Text keeps going when the node it came from is freed.

| Call | Use |
|---|---|
| `FloatingTexts.spawn_number(value, node, style)` | A number: bigger for bigger amounts; heals merge into one |
| `FloatingTexts.say(text, node)` | A bark over a character's head that follows them |
| `FloatingText.spawn(text, node, style)` | Any text (old call, still works) |

Text starts at a character's visual centre (any other node: its origin). How it moves:

- **Pop on the hit frame.** It appears small and a little tall, overshoots to its biggest size about
  70 ms later, then springs back with a short wobble. Both curves are continuous: the spring back
  leaves the peak from rest and dips a little below full size, and the squash eases from tall to
  normal during the pop, then swells wide and wobbles out at the pace of `settle_time`. The pop plays during a hit stop
  (`Engine.time_scale` 0) on real time; the rest of the flight waits for the game.
- **Flight.** A small particle: a launch speed up and sideways, gravity and drag, in UI canvas units
  (the 1152x648 canvas), so it moves the same at any window size.
- **Flash.** It starts in the style's flash colour and turns to its colour.
- **Exit.** It shrinks and fades in its last moments. The `CanvasGroup` fades the fill, outline and
  shadow as one picture, so the outline never shows through.
- **Outline and shadow.** Drawn on the `CanvasGroup` by `floating_text_outline.gdshader`, not by the
  font: exactly one font pixel round every side, and the shadow one font pixel lower. The font's own
  outline rounded unevenly at these scales (thinner on some sides).
- **Stacking.** Quick hits on the same target (within 0.4 s) take the next slot, 14 units sideways
  and 14 up per slot, so they don't land on each other. Newer text draws on top of older.
- **Size by amount.** `1 + magnitude_gain * log10(amount / reference_damage)`, kept between 0.85 and
  1.6. `reference_damage` (3, on the autoload) is a typical hit that isn't a crit.
- **Merging.** A style with a `merge_window` (heals, 0.5 s) adds a new number on the same target to
  the one still showing, which pops again a little bigger.
- **Barks.** On screen for `1 + 0.055 x letters` seconds (1.4 to 4). One per speaker: a new line
  replaces the last. If the speaker is freed, the line stays where they were and fades.
- **Letters.** A style with a `letter_stagger` shows its letters one by one with a small hop, with
  the `[pop]` text effect (`RTPopIn`, `rt_pop_in.gd`).

**Font.** `Resources/FloatingText/editundo_crisp.ttf`, a copy of the UI's editundo imported without
smoothing, hinting or subpixel positioning; the UI font is unchanged. It is drawn at 16, its own
pixel grid, and scaled so that a font pixel is a whole number of screen pixels once settled
(`pixel_size`): 1.2 canvas units is 2 screen pixels at 1080p. Positions are rounded to whole
screen pixels. Sizes therefore change in steps: at 1080p, hits from 1 to about 15 show at the same
size, bigger ones one step up.

**Styles.** Each style is a `FloatingTextStyle` (`floating_text_style.gd`) in
`Resources/FloatingText/`; tune them in the inspector, also while the game runs (remote
inspector). Speeds in canvas units per second.

| Style | Used for | Colour | Pixel size | Life | Pop | Launch up / side | Gravity | Extras |
|---|---|---|---|---|---|---|---|---|
| `DAMAGE` | hits on enemies and props | white | 1.2 | 0.75 s | 0.4 to 1.35 | 168-204 / 54 | 480 | |
| `CRIT` | critical hits | orange | 1.8 | 1.0 s | 0.3 to 1.8, slower 0.32 s spring back | 192-216 / 30 | 390 | "!", shake, tilt, letters hop, on top |
| `HURT` | damage the player takes | red | 1.2 | 0.8 s | 0.4 to 1.4 | 108-132 / 96 | 660 | "-", shake, tilt, falls away |
| `HEAL` | health gained | green | 1.2 | 0.9 s | 0.6 to 1.15 | 42-54 / 0 | 0 | "+", rises slowly, merges |
| `BARK` | lines said by characters | white | 0.9 | by length | 0.6 to 1.1 | 0 | 0 | follows the speaker 2.2 m above its origin, letters hop |

**Sandbox.** `Scenes/sandbox/floating_text_sandbox.tscn` (script
`Scripts/Effects/FloatingText/floating_text_sandbox.gd`): the game camera's angle and some
targets. Keys: 1-4 damage, crit, hurt, heal; Space (hold) 12 hits a second; M heal ticks; H a crit
with a hit stop; B a bark on the walking target; T slow motion for the text only
(`FloatingTexts.time_mult`); R reloads the styles. Recorded with Movie Maker it plays a fixed
sequence instead.

Damage numbers: `DamageNumberComponent` (on the player, the enemies and the training dummy,
connected to the HealthComponent's `hit` signal) spawns one number per hit with `spawn_number`; hits of 0 show
nothing. A character without the node shows no numbers (pots, for example). Crits are known
from `HealthComponent.last_hit_crit`, set by `take_damage(..., crit)`, which `Attack` passes.

## Timer ring

`TimerRing` (`Scenes/Components/timer_ring.tscn`, `Scripts/Components/timer_ring.gd` and
`timer_ring.gdshader`) shows up to 4 timers as thin arcs on a flat quad, such as round a
character's feet. Each arc is a `TimerRingArc` resource (`Scripts/Resources/timer_ring_arc.gd`):

| Field | Meaning |
|---|---|
| `source`, `property` | Node (relative to the ring) and property holding the seconds left, such as `../WeaponComponent` + `cooldown_left`. Empty: fed from code |
| `color` | Arc colour; its alpha is the arc's strength |
| `inner`, `outer` | Radii as a share of the half width (1 = edge of the quad) |
| `min_shown` | Runs shorter than this never show |

A timer counts down to 0; when its value jumps up a new run starts and that value is the full
arc. While running the arc fills clockwise from the top (the part still running is drawn at
`track_alpha`, 0.2); at 0 it pulses wider and brighter and fades out over `pulse_time`
(0.3 s). With nothing running the ring is hidden. It only reads the timers.

To use it elsewhere, instance `timer_ring.tscn` (or inherit it, as the player's
`cooldown_ring.tscn` does) and fill in `arcs`. A timer without a property on a node, such as a
condition's time left, is fed with `set_time_left(index, seconds)` every frame.
`set_arc_color(index, color)` changes an arc's colour while it runs (the boss ring, one colour
per attack cycle). The mesh
carries `Character.EFFECT_MESH`, so a character's hit flash and `get_visual_center()` skip it.

## Startup warmup

Several effects are loaded by path only when they are first needed:
`Character.die()` loads the death burst, `Coin` loads the coin scene, and
`Attack` loads the attack scene. On Godot 4.7 / Forward+, the renderer only
precompiles pipelines for things it has seen at load or instance time, so the
first such use can still hitch.

The `LoadingScreen` autoload fixes that at game start. It reads
`Scripts/Effects/effect_catalog.gd`, loads and instantiates each scene there in
small batches (one frame allowed to draw between batches) under a hidden,
non-processing node, and also instantiates every distinct item model from
`ItemRegistery` and each item's visual profile. The catalog also lists the enemy
scenes (the boss's Big Guy too) and every condition visual. It also makes the hit flash's
cut-out material once (`Character.warm_flash()`): the first one made took about 3 ms, on the
first hit on a knight. See [UI, loading screen](ui.md#loading-screen). It runs
only when the game is started from the main menu; room changes are unaffected.

Add a new dynamically spawned effect or enemy to `effect_catalog.gd` so it is
warmed too. Effects that are already placed in a room scene are loaded with the
room and do not need an entry.

Godot frees a material's shader with the last material that uses it, so a material made in code
and freed (such as an emitter's process material copy) has to be compiled again the next time.
`ParticleEmitter` keeps its copies (see above), so a condition visual is ready after the warmup
and stays ready. Before, the first Bleed of a game took about 3 ms although its scene was warmed,
and the first Curse or Soaked 3 to 6 ms.
