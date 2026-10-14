extends Sprite3D

# Set the maximum dimensions you want the sprite to fit inside (in meters/Godot units)
@export var max_width: float = 2.0
@export var max_height: float = 3.0

func _ready() -> void:
	fit_texture_to_bounds()

func fit_texture_to_bounds() -> void:
	if texture == null:
		return
	
	# Reset scale back to default before calculating
	scale = Vector3.ONE
	
	# Get pixel size of the image texture
	var tex_size: Vector2 = texture.get_size()
	if tex_size.x == 0 or tex_size.y == 0:
		return
	
	# Calculate actual unscaled 3D size (default pixel_size is 0.01 meters per pixel)
	var unscaled_width: float = tex_size.x * pixel_size
	var unscaled_height: float = tex_size.y * pixel_size
	
	# Determine scale factors needed for each axis
	var scale_x: float = max_width / unscaled_width
	var scale_y: float = max_height / unscaled_height
	
	# Use the smaller factor so the image fits fully inside without stretching aspect ratio
	var final_scale: float = min(scale_x, scale_y)
	
	# If the image is smaller than the maximum bounds, keep it at 1.0 (optional)
	# final_scale = min(final_scale, 1.0)
	
	scale = Vector3(final_scale, final_scale, final_scale)
