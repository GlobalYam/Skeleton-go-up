class_name SpawnAttackEffect
extends ConditionEffect

## Spawns an attack round the character that has the condition, such as the Stinky Shirt's pulse.
## Stays where it spawned, unless inherit_velocity is on. Has no strategies and never crits:
## on-hit effects belong to the main weapon

@export var damage: float = 1.0
## Width and length in metres. Equal for a circle
@export var size := Vector2(8, 8)
## Seconds the attack stays
@export var lifetime: float = 0.25
## How much it counts towards staggering what it hits. 0 never adds up to a stagger
@export var stance_multiplier: float = 0.0
## Whether it breaks props, such as pots
@export var hits_props := false
@export var expire_on_walls := false
## Keeps moving with the velocity the holder has when it spawns. Off, it stays where it spawned
@export var inherit_velocity := false

@export_group("Look")
## Empty keeps the attack scene's own swing
@export var swing_frames: SpriteFrames
## Alpha below 1 makes the swing see-through
@export var tint := Color.WHITE

func run(holder: Character, _condition: Condition) -> void:
	# Deferred: a hit can count conditions down, and hitboxes can't be added during its physics callback
	_spawn.call_deferred(holder)

# Untyped: the holder may be gone by now
func _spawn(who: Variant) -> void:
	var holder := Character.if_valid(who)
	if holder == null or not holder.is_inside_tree():
		return
	var attack := Attack.create()
	attack.source = holder
	attack.damage = damage
	attack.size = size
	attack.lifetime = lifetime
	attack.stance_multiplier = stance_multiplier
	attack.hits_props = hits_props
	attack.expire_on_walls = expire_on_walls
	attack.inherit_velocity = inherit_velocity
	attack.launch(GameManager.spawn_parent(holder),
			holder.global_position + Vector3.UP * Attack.DEFAULT_HEIGHT, Vector3.FORWARD)
	if swing_frames != null:
		attack.set_swing_frames(swing_frames)
	attack.swing.modulate = tint
	# The scene's alpha cut draws every pixel fully opaque
	if tint.a < 1.0:
		attack.swing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	attack.travel(Vector3.ZERO)
