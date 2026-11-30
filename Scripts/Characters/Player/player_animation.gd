class_name PlayerAnimation
extends Node

## Plays the player model's animations: the walk to match how the player moves, and the swing.
## The model faces the cursor (Player.face_aim), so the walk animation is picked from the movement
## relative to the model's facing: forward, backward or sideways. The model's AnimationTree needs a
## BlendSpace2D called LocoMotion: x is sideways (+ right), y is forward (+ ahead)

## How fast the walk blend follows a change of movement, in blend units per second.
## 1 unit is the whole way from idle to running, so 16 takes about a sixteenth of a second
@export var blend_speed := 16.0
## Seconds to ease into and out of the dash pose
@export var dash_blend_time := 0.05

@onready var player: Player = get_owner()
# Looked up by unique name: the player's own @onready vars are not set yet when this child is ready
@onready var model: Node3D = get_owner().get_node("%PlayerModel")

var animation_tree: AnimationTree
## The streak drawn around the model while dashing, hidden otherwise
var dash_effect: Node3D
var blend := Vector2.ZERO
var dashing := false
var dash_blend := 0.0

func _ready() -> void:
	animation_tree = model.find_children("*", "AnimationTree", true, false).pop_front()
	dash_effect = model.get_node_or_null("dash_mesh_object")
	# The editor can save the tree switched off, which would leave the player without any animation
	if animation_tree:
		animation_tree.active = true

func _process(delta: float) -> void:
	if animation_tree == null:
		return
	var basis := model.global_basis
	# The model's front is +Z and its right hand is on -X. Normalized, so the model's scale does not matter
	var front := basis.z.normalized()
	var right := -basis.x.normalized()
	var velocity := Vector3(player.velocity.x, 0, player.velocity.z)
	# 1 is walking at full speed; the faster dash is kept inside the blend space
	var target := (Vector2(velocity.dot(right), velocity.dot(front)) / player.stats.total.move_speed).limit_length(1.0)
	# The velocity changes at once, so the blend is eased to keep the animation from jumping
	blend = blend.move_toward(target, blend_speed * delta)
	animation_tree.set("parameters/LocoMotion/blend_position", blend)
	dash_blend = move_toward(dash_blend, 1.0 if dashing else 0.0, delta / maxf(dash_blend_time, 0.001))
	animation_tree.set("parameters/DashBlend/blend_amount", dash_blend)

## Shows or hides the dash streak and eases the dash pose in or out. Called by the dash state
func set_dashing(on: bool) -> void:
	dashing = on
	if dash_effect:
		dash_effect.visible = on

## Plays the swing once on the upper body (the Attack OneShot's bone filter: right arm and spine),
## while the legs keep walking. Called by Player.attack() when the weapon really attacks.
## The model already faces the cursor, which is where the attack goes
func play_attack() -> void:
	if animation_tree:
		animation_tree.set("parameters/Attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
