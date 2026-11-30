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
| `free_when_done` | Frees the emitter after a burst has played out, or once a followed node is gone and the last particles have faded |

The area is put on a copy of the process material in `_ready()` (`apply_area()`),
so emitters made from one scene never change each other. Call `apply_area()`
again after changing the area exports in code.

**Template:** `Scenes/Dynamics/particle_emitter.tscn` is a neutral starting point:
Continuous, 16 plain white squares (no texture, `0.3 m` billboard quads, unshaded,
vertex colour as albedo), a basic upward process material, a 1 m sphere area and
Local Coords off. Make a new effect with **New Inherited Scene** on it (shared
fixes reach the effect) or by duplicating it, then set the texture, colour and
mode. `death_burst.tscn` was made before the template and is a standalone scene.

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

## Character deaths

Every character (player, enemy, prop) has a **Death** group on its root,
inherited from `Character`:

| Export | Default | Meaning |
| --- | --- | --- |
| `cash_reward` | 1 | Cash paid on death through `Player.earn_cash` (the Ring of Greed adds to it). 0 pays nothing |
| `has_death_effect` | on | Whether a death effect spawns |
| `death_effect` | empty | The `ParticleEmitter` scene for this character. Empty uses the shared `Character.DEFAULT_DEATH_EFFECT`, `Scenes/Dynamics/death_burst.tscn` |
| `area_radius` | 1.0 | Radius of the area the character's effects emit from. Set it per scene to fit the model |

`Character.die()` is what every death shares: it pays `cash_reward` (with the coin
sound) and spawns the death effect with the character's `area_radius`, centred on
`Character.get_visual_center()`: the middle of the model's meshes, not the feet
(the bat hovers, the ghost is tall). The effect's own `offset` is added on top. The death
states call it once: `EnemyDeath` after telling the room the enemy is gone,
`PropDeath` before the prop breaks apart. Whatever differs per kind stays in its
death state. The player's death does not call it.

The shared effect is loaded when first needed, not preloaded: preloading it in
`Character` makes the character scripts depend on themselves through the effect's
script, and none of them compile.

`death_burst.tscn` is a placeholder: 14 white crackle sprites (`crackle-Sheet.png`)
at 75% opacity, bursting out of a 1 m sphere, mostly upwards (140° spread, up to
6 m/s), drifting for 1.5 s with light gravity and damping. Tune its look in the
editor.
