class_name HeadLookAt
extends Node

## Turns a character's head a little towards the player, on top of whatever animation plays. Add it
## as a child of a character that holds a Skeleton3D (the shopkeepers). It puts a LookAtModifier3D
## on the head bone, aimed at the player's head, held within small angles, and fades it in and
## out as the player comes near and leaves

## The bone that turns. On the shopkeeper model the head is spine_006 (its face is +Z)
@export var bone_name: StringName = &"Shopkeeper_spine_006"
## Most the head turns left or right, and up or down, in degrees
@export_range(0.0, 90.0) var turn_limit_degrees := 35.0
@export_range(0.0, 90.0) var tilt_limit_degrees := 15.0
## How much of the way it turns: 1 looks straight at the player (within the limits)
@export_range(0.0, 1.0) var strength := 0.7
## The player is looked at while closer than this, in metres
@export var look_distance := 10.0
## Where the player's head is, above their feet
@export var player_head_height := 1.5
## Seconds to turn towards a new spot, and to fade in or out
@export var turn_seconds := 0.6

var _modifier: LookAtModifier3D
var _target: Node3D
var _player: Node3D

func _ready() -> void:
	var skeletons := get_parent().find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		push_warning("HeadLookAt: no Skeleton3D under %s" % get_parent().name)
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone(bone_name) < 0:
		push_warning("HeadLookAt: no bone %s" % bone_name)
		return
	_target = Node3D.new()
	add_child(_target)
	_modifier = LookAtModifier3D.new()
	_modifier.bone_name = bone_name
	_modifier.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	_modifier.primary_rotation_axis = Vector3.AXIS_Y
	_modifier.use_secondary_rotation = true
	_modifier.use_angle_limitation = true
	_modifier.symmetry_limitation = true
	_modifier.primary_limit_angle = deg_to_rad(turn_limit_degrees * 2.0)
	_modifier.secondary_limit_angle = deg_to_rad(tilt_limit_degrees * 2.0)
	_modifier.duration = turn_seconds
	_modifier.transition_type = Tween.TRANS_SINE
	_modifier.ease_type = Tween.EASE_IN_OUT
	_modifier.influence = 0.0
	skeleton.add_child(_modifier)
	_modifier.target_node = _modifier.get_path_to(_target)

func _process(delta: float) -> void:
	if _modifier == null:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var wanted := 0.0
	if _player != null:
		_target.global_position = _player.global_position + Vector3.UP * player_head_height
		var here := (get_parent() as Node3D).global_position if get_parent() is Node3D else _target.global_position
		if here.distance_to(_player.global_position) < look_distance:
			wanted = strength
	_modifier.influence = move_toward(_modifier.influence, wanted, delta / maxf(turn_seconds, 0.01))
