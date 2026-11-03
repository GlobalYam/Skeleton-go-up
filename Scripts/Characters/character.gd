class_name Character
extends CharacterBody3D

## The base of the player, every enemy and every prop: one way to reach a character's parts.
## Holds typed references to its components and nothing else. See docs/character-plan.md

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@onready var state_machine: StateMachine = StateMachine.find_on(self)

# One overlay per character, so hitting one bat never flashes the others
var _flash_material: StandardMaterial3D
var _flash_tween: Tween

## Covers every mesh under the character in color, then fades it out over duration.
## Everything visible flashes: the model, and later anything attached to it such as equipped items.
## Uses material_overlay, so the meshes' own (often shared) materials are never changed
func flash(duration: float = 0.2, color: Color = Color.WHITE) -> void:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Drawn after everything else that is transparent. Without it a model whose own material
		# is sorted as transparent (the ghost's alpha antialiasing) is drawn over its flash
		_flash_material.render_priority = Material.RENDER_PRIORITY_MAX
	_flash_material.albedo_color = color
	# Looked up on every hit, so meshes added or freed since the last one are included
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.material_overlay = _flash_material
	# A new hit restarts the fade. Tweens follow the time scale, so it waits out the hit stop
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_material, "albedo_color:a", 0.0, duration)
	_flash_tween.tween_callback(_clear_flash)

func _clear_flash() -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if mesh.material_overlay == _flash_material:
			mesh.material_overlay = null
