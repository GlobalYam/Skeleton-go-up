extends Control

## Pixels per second the diamond background moves.
@export var scroll_speed := 24.0
## Direction the diamonds travel on screen.
@export var scroll_direction := Vector2(1, 1)

@onready var background: ColorRect = %Background

var _offset := Vector2.ZERO
var _period := 32.0


func _ready() -> void:
	var mat := background.material as ShaderMaterial
	var tex: Texture2D = mat.get_shader_parameter("tile_texture")
	var tile_scale: float = mat.get_shader_parameter("tile_scale")
	# One full tile; wrapping the offset here keeps it from growing forever.
	_period = tex.get_width() * tile_scale


func _process(delta: float) -> void:
	# Offset moves the sampling point, so subtract to move the pattern along scroll_direction.
	_offset = (_offset - scroll_direction.normalized() * scroll_speed * delta).posmod(_period)
	(background.material as ShaderMaterial).set_shader_parameter("scroll_offset", _offset)
