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
## Coins this character drops when it dies: 1 for most, 2 for elites. Gold gain (Ring of Greed) multiplies them, see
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
func apply_condition(condition: ConditionData, applier: Character = null, length := -1.0) -> void:
	_get_conditions().apply(condition, applier, length)

## Starts a condition kept going by a strategy, see KeepConditionStrategy
func start_kept_condition(condition: ConditionData) -> void:
	_get_conditions().start_kept(condition)

## Whether this character has the condition, or another of the same name
func has_condition(condition: ConditionData) -> bool:
	var conditions := ConditionComponent.find_on(self)
	return conditions != null and conditions.find(condition) != null

## Counts every condition on this character down, or with only just the ones of that name, see
## ConditionComponent.count_down()
func count_down_conditions(seconds: float, only: ConditionData = null) -> void:
	var conditions := ConditionComponent.find_on(self)
	if conditions != null:
		conditions.count_down(seconds, only)

## Runs every TriggerEffectStrategy this character holds for the trigger, once. other is who it
## happened with: the one hit, or who dealt the hurt. Called by the dash,
## HealthComponent and Player.add_cash; hits, crits and attacks run through the attack itself.
## Duck-typed, not named, so Character does not depend on the strategy classes
func fire_trigger(trigger: int, other: Character = null) -> void:
	if stats == null:
		return
	for strategy in stats.get_strategies():
		if strategy.has_method(&"fire") and strategy.get(&"trigger") == trigger:
			strategy.fire(self, other)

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
	spawn_death_effect()

## Spawns this character's death_effect round the middle of its model, if it has one. Part of die();
## the player's death, which drops no coins, calls it alone
func spawn_death_effect() -> void:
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

## For meshes that cut holes by alpha (see CharacterOutline.cutout_of), such as the tuft cards on the
## knight helmets: they flash in their own shape, not as rectangles. Every other mesh keeps the plain
## StandardMaterial3D flash
const FLASH_CUTOUT_SHADER := preload("res://Scripts/Rendering/flash_cutout.gdshader")

# A cut-out flash made before play by warm_flash() and kept
static var _warm_cutout_flash: ShaderMaterial

## Makes a cut-out flash material once, before play: the first one made in a game takes about 3 ms
## (its shader is set up), which was a hitch on the first hit on a knight. LoadingScreen calls it
static func warm_flash() -> void:
	if _warm_cutout_flash == null:
		_warm_cutout_flash = ShaderMaterial.new()
		_warm_cutout_flash.shader = FLASH_CUTOUT_SHADER

# This character's flash overlays, so hitting one bat never flashes the others. One per kind of
# mesh: [cut-out texture or null, outlined], as each kind needs its own next pass
var _flash_materials := {}
var _flash_tween: Tween

## Covers every mesh under the character in color, then fades it out over duration.
## Everything visible flashes: the model, and later anything attached to it such as equipped items.
## Uses material_overlay, so the meshes' own (often shared) materials are never changed
func flash(duration: float = 0.2, color: Color = Color.WHITE) -> void:
	# Looked up on every hit, so meshes added or freed since the last one are included
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		# Particles of a condition, such as a bleed, would turn into solid squares
		if mesh is GPUParticles3D or mesh.has_meta(EFFECT_MESH):
			continue
		var material := _flash_material_for(mesh)
		# The outline (CharacterOutline) is drawn after the flash, so it stays during a hit. Set
		# on every hit, as the outline can be switched off in the settings
		material.next_pass = CharacterOutline.overlay_for(mesh)
		mesh.material_overlay = material
	# A new hit restarts the fade. Tweens follow the time scale, so it waits out the hit stop
	if _flash_tween:
		_flash_tween.kill()
	_set_flash_color(color)
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(alpha: float) -> void:
		_set_flash_color(Color(color, alpha)), color.a, 0.0, duration)
	_flash_tween.tween_callback(_clear_flash)

func _flash_material_for(mesh: GeometryInstance3D) -> Material:
	var cutout := CharacterOutline.cutout_of(mesh)
	var key := [cutout[0], mesh.has_meta(CharacterOutline.OUTLINED)]
	if not _flash_materials.has(key):
		var material: Material
		if cutout[0] == null:
			var plain := StandardMaterial3D.new()
			plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			plain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material = plain
		else:
			var cut := ShaderMaterial.new()
			cut.shader = FLASH_CUTOUT_SHADER
			cut.set_shader_parameter(&"alpha_texture", cutout[0])
			cut.set_shader_parameter(&"alpha_cut", cutout[1])
			material = cut
		# Drawn after everything else that is transparent. Without it a model whose own material
		# is sorted as transparent (the ghost's alpha antialiasing) is drawn over its flash
		material.render_priority = Material.RENDER_PRIORITY_MAX
		_flash_materials[key] = material
	return _flash_materials[key]

func _set_flash_color(color: Color) -> void:
	for material: Material in _flash_materials.values():
		if material is StandardMaterial3D:
			(material as StandardMaterial3D).albedo_color = color
		else:
			(material as ShaderMaterial).set_shader_parameter(&"flash_color", color)

## The middle of the character's model: the bounds of its visible meshes, in world space. Labels
## such as damage numbers are not meshes, so they do not count. The character's origin if it has
## no meshes. Effects such as the death burst are centred on it
func get_visual_center() -> Vector3:
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.has_meta(EFFECT_MESH):
			continue
		# Only meshes in the character's own world: the player's inventory preview model sits
		# under the player in a SubViewport at the origin, and would pull the centre towards it
		if mesh.get_viewport() != get_viewport():
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if not found else bounds.merge(box)
		found = true
	return bounds.get_center() if found else global_position

## Ends a running hit flash at once and takes its overlay off, so a dissolve (see Dissolve) starts
## from the plain model
func stop_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
		_flash_tween = null
	_clear_flash()

func _clear_flash() -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if mesh.material_overlay != null and mesh.material_overlay in _flash_materials.values():
			mesh.material_overlay = CharacterOutline.overlay_for(mesh)
