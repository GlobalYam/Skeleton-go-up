class_name Attack
extends Area3D

## One attack in the level. Whoever makes it (a Weapon, SpikesOnCritStrategy, SpawnAttackEffect) fills
## in the values below and calls launch(). Only a Weapon gives it strategies and a crit chance, and
## runs their on_spawn: on-hit effects belong to the main weapon. See docs/combat.md

## The World collision layer, which expire_on_walls checks against
const WORLD_LAYER := 1
## Metres above the wielder's feet that attacks are spawned at. The attack's position is its
## centre: the middle of the hitbox and the sprite
const DEFAULT_HEIGHT := 1.0

## Seconds before the attack removes itself. Can be changed after spawning
@export var lifetime := 0.25
@export var damage := 1.0
## Percent chance (10 is 10%) that a hit is a critical hit: double damage and a yellow crackle on
## the target. The weapon sets it from the wielder's crit_chance stat
@export var crit_chance := 0.0

## How many times more a critical hit counts towards staggering the target than a normal hit
const CRIT_STANCE_MULTIPLIER := 5.0
const SCENE_PATH := "res://Scenes/Dynamics/Attack.tscn"
## Corners of the hitbox's ellipse
const HITBOX_POINTS := 16
const CRIT_EFFECT: PackedScene = preload("res://Scenes/Dynamics/crit_crackle.tscn")

## The character that made this attack, never damaged by it. Set before launch(). Read it through
## get_source(): an attack can outlive whoever made it
var source: Character
## Whether the velocity of whoever made it is added to its own, see travel(). Set before launch()
var inherit_velocity := true
## How much its hits count towards staggering the target, 0 never adds up to a stagger
var stance_multiplier := 1.0
## Added to how much every hit counts towards staggering, on top of its damage, see StanceDamageStrategy
var stance_bonus := 0.0
## Whether it hits props, such as pots. They are on the same layer as enemies. Props in
## Prop.AURA_TARGET_GROUP are always hit
var hits_props := true
# Set with travel(): the attack's own velocity, plus its maker's with inherit_velocity
var velocity := Vector3.ZERO
## Set by the weapon on spawn: seconds between the wielder's attacks (Weapon.get_cooldown()), for
## strategies that care how fast the wielder attacks, such as SlowAttackDamageStrategy
var cooldown := 0.0
## Whether the hit being dealt right now is a critical hit. Set in on_hit before the strategies'
## modify_hit_damage run, for on-crit effects such as the Mace's spikes
var is_crit_hit := false
## Width and length in metres the swing is drawn at. The hitbox is the ellipse that fits what is
## drawn, see AttackFrames. Zero keeps the scene's own size.
## Can be changed after spawning, for example by an attack strategy
var size := Vector2.ZERO:
	set(value):
		size = value
		if is_node_ready():
			_apply_size()
## Expires when its centre point meets a wall. Only the centre is checked, so a large attack can
## reach past edges and corners but never travels through a wall. On for every attack
var expire_on_walls := true
## Copied from the character and the weapon on spawn, in that order. See AttackStrategy
var strategies: Array[AttackStrategy] = []
# Bodies already hit, so one attack can't damage the same target twice
var hit_bodies: Array[Node3D] = []
# Seconds since the attack spawned
var age := 0.0
# Whether an enemy made this attack. Kept, as the enemy may be gone when it hits
var _from_enemy := false

## Animations whose loop flag is on (set in the SpriteFrames resource) play at their own FPS when
## the attack travels this fast, in m/s, and faster or slower with its speed. The wielder's own
## movement counts. Animations that do not loop are spread over the lifetime instead
@export var loop_reference_speed := 8.0

@onready var swing: AnimatedSprite3D = $Swing
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
# The scene's own size, which the swing sprite is drawn for. Its box only gives the size and height
@onready var _scene_size := Vector2(collision_shape.shape.size.x, collision_shape.shape.size.z)
@onready var _height: float = collision_shape.shape.size.y

## Style root node, visual only
@export var style_root: Node3D
var _style: AttackStyle

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Every attack gets a shape of its own, so resizing one never resizes the others
	collision_shape.shape = ConvexPolygonShape3D.new()
	_fit_swing()
	_apply_size()
	swing.play()

## A new attack to fill in and launch. Loaded here, not preloaded: the scene refers back to this script
static func create() -> Attack:
	return (load(SCENE_PATH) as PackedScene).instantiate() as Attack

## Puts the attack in the level at a position, facing a direction along the ground. Not from a
## physics callback such as body_entered: defer it there
func launch(parent: Node, at: Vector3, direction: Vector3) -> void:
	var maker := get_source()
	_from_enemy = maker != null and maker.is_in_group("enemy")
	# Must be in the tree before setting global_position
	parent.add_child(self)
	global_position = at
	look_at(at + direction, Vector3.UP)

## Sets the attack moving at its own velocity, plus its maker's with inherit_velocity: only the
## horizontal part, so gravity is left out. That is the maker's velocity before collisions, so
## hugging a wall makes attacks weird
func travel(own_velocity: Vector3) -> void:
	velocity = own_velocity
	var maker := get_source()
	if inherit_velocity and maker != null:
		velocity += Vector3(maker.velocity.x, 0, maker.velocity.z)

## The character that made this attack, null if it is gone
func get_source() -> Character:
	return Character.if_valid(source)

func _physics_process(delta: float) -> void:
	var step := velocity * delta
	if expire_on_walls and _hits_wall(step):
		expire("wall")
		return
	global_position += step

func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		expire("time")
		return
	_update_swing_speed()

## Swaps the swing's animation for another SpriteFrames resource, such as the Wizard hat's swirl.
## Sized to fill the hitbox like the scene's own
func set_swing_frames(frames: SpriteFrames, animation: StringName = &"default") -> void:
	if frames == null or not frames.has_animation(animation):
		push_warning("Attack: SpriteFrames without animation '%s'" % animation)
		return
	swing.sprite_frames = frames
	swing.play(animation)
	_fit_swing()
	_apply_size()

# Speed the swing plays at, set every frame since a strategy can change the lifetime or the
# velocity after spawning. A one-off animation ends when the attack does; a looping one follows
# the attack's speed
func _update_swing_speed() -> void:
	var frames := swing.sprite_frames
	if frames == null:
		return
	if frames.get_animation_loop(swing.animation):
		swing.speed_scale = velocity.length() / maxf(loop_reference_speed, 0.01)
		return
	var fps := frames.get_animation_speed(swing.animation)
	var duration := 0.0
	for i in frames.get_frame_count(swing.animation):
		duration += frames.get_frame_duration(swing.animation, i)
	if fps > 0.0 and lifetime > 0.0:
		swing.speed_scale = duration / fps / lifetime

# A frame is drawn as long as the scene's hitbox (3 m), whatever its size in pixels.
# The sprite is turned a quarter round, so its width runs along the attack's length
func _fit_swing() -> void:
	var texture := swing.sprite_frames.get_frame_texture(swing.animation, 0) if swing.sprite_frames else null
	if texture != null and texture.get_width() > 0:
		swing.pixel_size = _scene_size.y / texture.get_width()

## Rolls the crit with every strategy's modify_crit_chance, runs their modify_hit_damage in order,
## then deals what is left to the target
func on_hit(target: Node3D) -> void:
	var health := HealthComponent.find_on(target)
	if health == null:
		return
	
	var hit_damage := damage
	var hit_stance := stance_multiplier
	is_crit_hit = false
	
	var hit_crit_chance := crit_chance
	for strategy in strategies:
		hit_crit_chance = strategy.modify_crit_chance(self, target, hit_crit_chance)
	if _takes_crits(target):
		hit_crit_chance = 100.0
	# 100 checked on its own: randf() can be exactly 1
	if hit_crit_chance >= 100.0 or randf() * 100.0 < hit_crit_chance:
		hit_damage *= 2
		hit_stance *= CRIT_STANCE_MULTIPLIER
		is_crit_hit = true
		# Anything with health is a Character (enemies, the player, props), but checked to be safe
		var character := target as Character
		if character != null:
			var emitter := ParticleEmitter.spawn(CRIT_EFFECT, character)
			if emitter != null:
				emitter.global_position = character.get_visual_center()

	for strategy in strategies:
		hit_damage = strategy.modify_hit_damage(self, target, hit_damage)
	# Never below 0: a negative attack bonus (the Crown's -1) must not heal the target
	health.take_damage(maxf(hit_damage, 0.0), hit_stance, get_source(), is_crit_hit, stance_bonus)

# Whether the target holds a TakeCritsStrategy, such as from "Vulnerable"
func _takes_crits(target: Node3D) -> bool:
	var character := target as Character
	if character == null or character.stats == null:
		return false
	return character.stats.get_strategies().any(
		func(strategy: Strategy) -> bool: return strategy is TakeCritsStrategy)

## Removes the attack. Everything that ends an attack calls this, so effects for it (particles, a
## sound) go here. type says why it ended: "time", "wall" or "pierce"
func expire(_type: String) -> void:
	queue_free()

# Whether the centre point would meet a wall on its way along step
func _hits_wall(step: Vector3) -> bool:
	if step.is_zero_approx():
		return false
	var query := PhysicsRayQueryParameters3D.create(
		global_position, global_position + step, 1 << (WORLD_LAYER - 1))
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _on_body_entered(body: Node3D) -> void:
	if body == get_source() or body in hit_bodies:
		return
	if _from_enemy and body.is_in_group("enemy"):
		return
	if not hits_props and body is Prop and not body.is_in_group(Prop.AURA_TARGET_GROUP):
		return
	hit_bodies.append(body)
	DebugUI.print("Hit " + body.name)
	on_hit(body)

# Width runs along the attack's x axis, length along its z axis (it faces -z).
# The swing sprite is turned a quarter round in the scene, so its own axes are swapped
func _apply_size() -> void:
	var drawn := _scene_size if size == Vector2.ZERO else size
	swing.scale = Vector3(drawn.y / _scene_size.y, 1.0, drawn.x / _scene_size.x)
	var hitbox := drawn * AttackFrames.scale_of(swing.sprite_frames)
	var points := PackedVector3Array()
	for i in HITBOX_POINTS:
		var angle := TAU * i / HITBOX_POINTS
		var x := cos(angle) * hitbox.x / 2.0
		var z := sin(angle) * hitbox.y / 2.0
		points.append(Vector3(x, -_height / 2.0, z))
		points.append(Vector3(x, _height / 2.0, z))
	(collision_shape.shape as ConvexPolygonShape3D).points = points

func apply_style(style: AttackStyle) -> void:
	if style == null:
		return
	if _style != null and style.priority < _style.priority:
		return # Big man won
	_style = style
	_clear_style_visual()
	
	if style.sprite_frames != null:
		swing.visible = not style.hide_sprite or style.model_scene == null
		set_swing_frames(style.sprite_frames, style.animation)
	else:
		swing.visible = style.model_scene == null
	if style.model_scene != null:
		var model := style.model_scene.instantiate() as Node3D
		if model == null:
			push_warning("AttackStyle: model_scene root must be Node3D")
			return
		style_root.add_child(model)
		model.position = style.model_offset
		model.rotation_degrees = style.model_rotation_degrees
		model.scale *= style.model_scale

func _clear_style_visual() -> void:
	for child in style_root.get_children():
		child.queue_free()
