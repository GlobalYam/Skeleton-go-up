class_name WeaponData
extends Resource

## One weapon: every number of its attack, its look and its own attack strategies. Read by the
## Weapon component (WeaponComponent in the docs). Not an inventory item: weapons are chosen,
## not picked up. A new weapon is one .tres of this. See docs/character-plan.md

@export var id: String = ""
@export var weapon_name: String = ""
@export var icon: Texture2D

@export_group("Attack")
## Damage of one hit. The character's attack bonus from items and rings is added on top
@export var damage := 1.0
## Damage added for each point of the character's strength. Fast weapons have little, heavy ones much:
## every hit gains it, so a fast weapon would otherwise gain the most
@export var strength_scaling := 1.0
## Width and length in metres the swing is drawn at. The hitbox is the ellipse that fits it. A spear is narrow and long.
## The character's attack_size stat multiplies it
@export var attack_size := Vector2(3.0, 3.0)
## Seconds the attack stays in the level
@export var attack_lifetime := 0.25
## How far in front of the wielder the attack appears
@export var attack_distance := 1.5
## How fast the attack travels forward, in metres per second, on top of the wielder's velocity.
## Not attack speed: attack speed is how often the weapon attacks. The character's attack_velocity
## stat is added to it (flat m/s)
@export var attack_velocity := 1.0
## The attack expires when its centre point meets a wall (Attack.expire_on_walls). On for every
## weapon; turn it off for one that should pass through walls
@export var expire_on_walls := true
## The wielder's own movement is added to the attack's. Off, it only moves at its attack_velocity,
## however the wielder moves
@export var inherit_velocity := true

@export_group("Timing")
## Seconds the wielder winds up before it strikes, the player's chance to get out of the way.
## 0 for an instant swing. Enemies only: the player always swings at once
@export var windup_time := 0.0
## Seconds after an attack before this weapon can attack again: the weapon's cooldown.
## The character's attack_speed stat shortens it (attacks come out more often, they do not travel faster). An enemy stands still for this long after striking
@export var recovery_time := 0.4

@export_group("Look")
## Animation of the swing, see Resources/AttackSprites/. Empty keeps the attack scene's own
@export var swing_frames: SpriteFrames
## Colour the swing is tinted with, white leaves it as drawn
@export var attack_tint := Color.WHITE
## Played where the attack comes out. Only the player plays it for now; enemies use their own
## weapon_sound (Enemy). UNASSIGNED_SOUND: silent
@export var attack_sound := SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
## Added to attack_sound's volume for this weapon only, in dB (negative is quieter), so one weapon
## can be toned down without changing the shared sound
@export var attack_sound_volume_db := 0.0

## Attack strategies that belong to this weapon only. They run after the character's own
@export var strategies: Array[AttackStrategy] = []
