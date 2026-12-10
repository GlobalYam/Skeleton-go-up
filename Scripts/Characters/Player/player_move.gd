extends State
class_name PlayerMove

## Metres walked between two footstep sounds, so steps come faster at a higher move speed
@export var step_distance := 3.0

var player: Player
@onready var player_model: Node3D = %PlayerModel
## Metres walked since the last footstep
var _walked := 0.0

func enter():
	player = get_parent().character
	player.set_collision_layer_value(2, true)
	player.set_collision_mask_value(3, true)
	# The first step comes half a stride in, so a short tap of the key still makes one
	_walked = step_distance * 0.5


func physics_update(_delta: float):
	player.face_aim()
	player.move()
	_footsteps(_delta)
	if Input.is_action_pressed("attack"):
		player.attack()
	if player.velocity == Vector3.ZERO:
		state_transitioned.emit(self, "playeridle")
	if Input.is_action_just_pressed("dash") and player.dash_cooldown <= 0:
		state_transitioned.emit(self, "playerdash")

func _footsteps(delta: float) -> void:
	if not player.is_on_floor():
		return
	_walked += Vector2(player.velocity.x, player.velocity.z).length() * delta
	if _walked >= step_distance:
		_walked -= step_distance
		AudioManager.play_audio_at_location(player.global_position, SoundEffect.SOUND_EFFECT_TYPE.FOOTSTEP)
