extends Camera3D

@onready var phantom_camera_3d: PhantomCamera3D = %PhantomCamera3D
@export var amplitude: float = 50.0

func shake_on() -> void:
	phantom_camera_3d.noise.amplitude = amplitude

func shake_off() -> void:
	phantom_camera_3d.noise.amplitude = 0
