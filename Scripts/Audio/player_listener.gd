class_name PlayerListener
extends AudioListener3D

## ON. The sounds' 3D settings were retuned for it (unit_size_3d 3, max_db_3d 0 in
## sound_effect_settings.gd), see docs/known-problems.md NP-072. Tune by ear.
##
## The ear for 3D sounds. Without it Godot listens from the camera, which sits far above the player,
## so zooming changed every sound's volume and things near the camera (boss-room pillar gargoyles)
## sounded louder than things near the player. This stands at the player instead, turned like the
## camera so left and right still match the screen. Goes on the player scene, top level so the
## player's turning doesn't move it

## Off: the camera listens, as before. On: the player does
@export var enabled := true
## Height above the player's origin: about chest height
@export var height := 1.0
@export var camera: Camera3D

func _ready() -> void:
	if not enabled:
		# Godot makes a listener current by itself when none is; hand it back to the camera
		clear_current.call_deferred()
		set_process(false)
		return
	top_level = true
	# After PhantomCameraHost (priority 300) has moved the camera this frame
	process_priority = 301
	make_current()

func _process(_delta: float) -> void:
	var player := get_parent() as Node3D
	global_position = player.global_position + Vector3.UP * height
	if camera != null:
		global_basis = camera.global_basis.orthonormalized()
