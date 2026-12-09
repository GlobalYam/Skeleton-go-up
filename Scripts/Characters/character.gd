class_name Character
extends CharacterBody3D

## The base of the player, every enemy and every prop: one way to reach a character's parts.
## Holds typed references to its components and nothing else. See docs/character-plan.md

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@onready var state_machine: StateMachine = StateMachine.find_on(self)

## Meta on a mesh that is an effect drawn on the character, not part of its body, such as the
## player's cooldown ring: flash() and get_visual_center() skip it
const EFFECT_MESH := &"character_effect_mesh"

@export_group("Death")
## Coins this character drops when it dies. The Ring of Greed adds to them, see
## Player.get_kill_coins(). 0 drops nothing
@export var cash_reward: int = 1
## Spawn a particle effect where this character dies
@export var has_death_effect := true
## The ParticleEmitter scene for this character's death. Empty uses the shared DEFAULT_DEATH_EFFECT
@export var death_effect: PackedScene
## Radius in metres of the area this character's effects emit from, such as the death burst round
## its model. Set it per scene to fit the model
@export var area_radius: float = 1.0
@export_group("")

## Gives this character a condition, see ConditionData. applier is who it came from
func apply_condition(condition: ConditionData, applier: Character = null) -> void:
	_get_conditions().apply(condition, applier)

## Starts a condition kept going by a strategy, see KeepConditionStrategy
func start_kept_condition(condition: ConditionData) -> void:
	_get_conditions().start_kept(condition)

## Whether this character has the condition, or another of the same name
func has_condition(condition: ConditionData) -> bool:
	var conditions := ConditionComponent.find_on(self)
	return conditions != null and conditions.find(condition) != null

## Counts every condition on this character down, see ConditionComponent.count_down()
func count_down_conditions(seconds: float) -> void:
	var conditions := ConditionComponent.find_on(self)
	if conditions != null:
		conditions.count_down(seconds)

## Makes every condition on this character last longer
func extend_conditions(seconds: float) -> void:
	var conditions := ConditionComponent.find_on(self)
	if conditions != null:
		conditions.extend(seconds)

# Added the first time a character gets a condition, so no character scene needs one
func _get_conditions() -> ConditionComponent:
	var conditions := ConditionComponent.find_on(self)
	if conditions == null:
		conditions = ConditionComponent.new()
		conditions.name = "ConditionComponent"
		add_child(conditions)
	return conditions

## The character if it still exists, otherwise null. For anything that remembers a character that
## may have been removed since, such as who made an attack. Untyped: a removed one can't be passed
## as a Character
static func if_valid(who: Variant) -> Character:
	return who as Character if is_instance_valid(who) and not who.is_queued_for_deletion() else null

## The death effect every character uses unless its scene picks another. Loaded when needed, not
## preloaded: preloading it here would make Character depend on itself through the effect's script
const DEFAULT_DEATH_EFFECT := "res://Scenes/Dynamics/death_burst.tscn"

## What every character's death does, called once by its death state: drops this character's
## cash_reward as coins and spawns its death_effect round it. The death state keeps what
## differs per kind, such as an enemy telling the room it is gone or a prop breaking apart
func die() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		drop_coins(player.get_kill_coins(cash_reward))
	if has_death_effect:
		var effect := death_effect if death_effect else load(DEFAULT_DEATH_EFFECT) as PackedScene
		var emitter := ParticleEmitter.spawn(effect, self, area_radius)
		if emitter:
			# Round the middle of the model, not the feet: the bat hovers, the ghost is tall
			emitter.global_position = get_visual_center() + emitter.offset

## Drops coins from the middle of this character, worth 1 cash each. They pop out in random
## directions, bounce at the height of its feet and then fly to the player, see Coin
func drop_coins(count: int) -> void:
	# The place is taken now: the character may be gone by the time the coins are added
	Coin.drop(GameManager.spawn_parent(self), get_visual_center(), global_position.y, count)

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
	# The outline (CharacterOutline) is drawn after the flash, so it stays during a hit
	_flash_material.next_pass = CharacterOutline.overlay_for(_any_outlined_mesh())
	# Looked up on every hit, so meshes added or freed since the last one are included
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		# Particles of a condition, such as a bleed, would turn into solid squares
		if mesh is GPUParticles3D or mesh.has_meta(EFFECT_MESH):
			continue
		mesh.material_overlay = _flash_material
	# A new hit restarts the fade. Tweens follow the time scale, so it waits out the hit stop
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_material, "albedo_color:a", 0.0, duration)
	_flash_tween.tween_callback(_clear_flash)

## The middle of the character's model: the bounds of its visible meshes, in world space. Labels
## such as damage numbers are not meshes, so they do not count. The character's origin if it has
## no meshes. Effects such as the death burst are centred on it
func get_visual_center() -> Vector3:
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.has_meta(EFFECT_MESH):
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if not found else bounds.merge(box)
		found = true
	return bounds.get_center() if found else global_position

func _clear_flash() -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if mesh.material_overlay == _flash_material:
			mesh.material_overlay = CharacterOutline.overlay_for(mesh)

func _any_outlined_mesh() -> GeometryInstance3D:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(CharacterOutline.OUTLINED):
			return mesh
	return null
