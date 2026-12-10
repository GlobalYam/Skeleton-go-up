class_name EnemyGalleryStand
extends Marker3D

## Debug: shows one enemy in the enemy gallery room (Scenes/Levels/Rooms/Debug), standing still and
## harmless, so its animations can be looked at in game. EnemyGallerySwitch picks the animation.
## The enemy is made from enemy_scene with all its gameplay switched off: no AI, no movement, no
## collision, so it can't be hit and doesn't count for clearing the room. Only its animations run,
## through its own EnemyAnimation, so they play exactly as in a fight, attack timing included. On
## the Attack step it also makes its real attack, which can hit the player

const GROUP := &"enemy_gallery_stand"
## What the switch steps through, in order
const STEPS: Array[String] = ["Idle", "Move", "Attack", "Hurt", "Death"]
## Pause before a one-off animation (attack, hurt, death) plays again
const REPEAT_PAUSE := 0.6

@export var enemy_scene: PackedScene
## Raises the enemy above the stand. The enemy is put with the bottom of its collision shape on the
## stand, which may not fit every model
@export var height_offset := 0.0

var enemy: Enemy
var _animation: EnemyAnimation
var _step := "Idle"
## Counts up on every change, so a repeat waiting from an earlier step stops
var _generation := 0

func _ready() -> void:
	add_to_group(GROUP)
	spawn()

## Replaces the shown enemy with a new one from enemy_scene
func spawn() -> void:
	if enemy != null:
		# Out of the tree at once: freed later, it would still hold its name and the new enemy would
		# get a generated one (@CharacterBody3D@123)
		remove_child(enemy)
		enemy.queue_free()
		enemy = null
	if enemy_scene == null:
		return
	enemy = enemy_scene.instantiate() as Enemy
	if enemy == null:
		push_warning("EnemyGalleryStand: %s is not an Enemy" % enemy_scene.resource_path)
		return
	enemy.counts_toward_room_clear = false
	# The gallery counts as cleared at once (nothing in it counts), which would despawn enemies that
	# go when their room is cleared, such as the boss's skulls
	enemy.despawn_when_room_cleared = false
	# Disabled takes the whole enemy out of physics and stops its states. Only the animation parts
	# are set to run on their own
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	for node in enemy.find_children("*", "", true, false):
		if node is EnemyAnimation or node is AnimationMixer:
			node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(enemy)
	enemy.position.y = _shape_bottom_offset() + height_offset
	_animation = enemy.find_children("*", "EnemyAnimation", true, false).pop_front() as EnemyAnimation
	_add_name_label()
	show_step(_step)

## Plays one of STEPS. The one-off ones play again and again until another step is picked
func show_step(step: String) -> void:
	_step = step
	_generation += 1
	if _animation == null or _animation.playback == null:
		return
	var generation := _generation
	match step:
		"Idle":
			_enter("enemyidle")
		"Move":
			_enter("enemycombat")
		"Attack":
			while generation == _generation:
				_enter("enemywindup")
				await get_tree().create_timer(enemy.get_windup_time()).timeout
				if generation != _generation:
					return
				_strike()
				_enter("enemyrecovery")
				await get_tree().create_timer(enemy.get_recovery_time() + REPEAT_PAUSE).timeout
		"Hurt", "Death":
			var state := "enemyhurt" if step == "Hurt" else "enemydeath"
			while generation == _generation:
				_enter(state)
				await get_tree().create_timer(_one_off_length(step) + REPEAT_PAUSE).timeout

## The enemy's real attack, straight ahead, at the end of the windup as in a fight. It can hit the
## player. The enemy is switched off, so its weapon's cooldown never counts down: it is cleared here
func _strike() -> void:
	if enemy.weapon == null:
		return
	enemy.weapon.cooldown_left = 0.0
	enemy.attack(-enemy.global_basis.z)

## Shows the animation the enemy plays in one of its states, without entering the state: the
## EnemyAnimation is told the state changed, so speeds and names come from the enemy as in a fight
func _enter(state_name: String) -> void:
	var state: State = enemy.state_machine.states.get(state_name)
	if state == null:
		DebugUI.print("%s has no %s" % [enemy.name, state_name])
		return
	_animation._on_state_changed(state)

func _one_off_length(step: String) -> float:
	var names := [_animation.hurt_animation] if step == "Hurt" \
		else [_animation.death_animation, _animation.death_end_animation]
	var length := 0.0
	for animation_name: String in names:
		var animation := _animation._get_animation(animation_name) if animation_name != "" else null
		if animation != null:
			length += animation.length
	return maxf(length, 0.5)

## How far up the enemy must go for the bottom of its collision shape to be on the stand
func _shape_bottom_offset() -> float:
	for node in enemy.get_children():
		var shape := node as CollisionShape3D
		if shape != null and shape.shape != null:
			var box := shape.transform * shape.shape.get_debug_mesh().get_aabb()
			return -box.position.y
	return 0.0

func _add_name_label() -> void:
	var label := Label3D.new()
	label.text = enemy.name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.font_size = 48
	label.outline_size = 12
	label.position.y = 3.2
	enemy.add_child(label)
