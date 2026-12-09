class_name ItemPickup
extends Node3D


## Item gained from this pickup
@export var item_data: ItemData
var inventory_item: InventoryItem
## Fallback model
@export var model_scene: PackedScene

@export_group("Idle motion")
## How fast the item turns on the spot
@export var spin_degrees_per_second := 40.0
## How high the item floats up and back down to the floor
@export var bob_height := 0.08
## Seconds for one float up and down
@export var bob_seconds := 2.0
@export_group("")

@onready var model_holder: Node3D = $Model
## White sparkles round the item (the sparkle preset). Fitted to the model's size
@onready var shine: ParticleEmitter = get_node_or_null("Shine") as ParticleEmitter

var is_taken: bool
# Seconds into the float, started at random so items lying together do not move in step
var _bob_time := 0.0

func _ready() -> void:
	if inventory_item == null:
		inventory_item = ItemFactory.create(item_data)
	_instantiate_model()
	_bob_time = randf() * bob_seconds

func _process(delta: float) -> void:
	model_holder.rotate_y(deg_to_rad(spin_degrees_per_second) * delta)
	if bob_seconds > 0.0:
		_bob_time = fmod(_bob_time + delta, bob_seconds)
		# From the floor up to bob_height and back, never below the floor
		model_holder.position.y = bob_height * 0.5 * (1.0 - cos(_bob_time / bob_seconds * TAU))

func setup_from_inventory_item(item: InventoryItem) -> void:
	inventory_item = item
	item_data = item.data if item != null else null

func _instantiate_model() -> void:
	if model_scene == null and item_data != null:
		model_scene = item_data.model

	if model_scene != null:
		var model := model_scene.instantiate()
		model_holder.add_child(model)
		_match_player_size(model as Node3D)
		EquipmentVisuals.center_wearable(model as Node3D, item_data)
		_rest_on_floor(model as Node3D)
		_fit_shine(model as Node3D)
		return

	if item_data == null or item_data.icon == null:
		return

	var sprite := Sprite3D.new()
	sprite.texture = item_data.icon
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.01
	model_holder.add_child(sprite)

## Draws the model at the size it has on the player, so it does not grow when picked up
func _match_player_size(model: Node3D) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if model == null or player == null or player.equipment_visuals == null:
		return
	model.scale *= player.equipment_visuals.drawn_scale(item_data)

## The pickup's origin is on the floor (dropped at the player's feet, or on a room's spawn
## marker), but models are centred or held by their grip. Lifts the model so its lowest point
## rests on the origin instead of sinking into the floor, and centres it over the origin so it
## turns on the spot
func _rest_on_floor(model: Node3D) -> void:
	if model == null:
		return
	var bounds := model.transform * EquipmentVisuals.authored_bounds(model)
	var center := bounds.get_center()
	model.position.x -= center.x
	model.position.z -= center.z
	if bounds.position.y < 0.0:
		model.position.y -= bounds.position.y

## Puts the sparkles round the middle of the model, as wide as the model
func _fit_shine(model: Node3D) -> void:
	if shine == null or model == null:
		return
	var bounds := model.transform * EquipmentVisuals.authored_bounds(model)
	if bounds.size.length_squared() <= 0.0:
		return
	shine.position = Vector3(0.0, bounds.get_center().y, 0.0)
	shine.area_radius = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)) * 0.5
	shine.apply_area()

## Whether the player has inspected it: until then the prompt is a small "Inspect" line, after that
## the full pickup view with the item and its comparison. Every dropped item starts uninspected,
## the player's own drops too, and goes back to it when the player walks away, so items on the
## floor never fill the screen
var is_inspected := false

## The player is no longer next to it (PlayerInteractComponent): back to the small prompt
func on_interaction_lost() -> void:
	is_inspected = false

func get_interaction_prompt() -> String:
	if is_taken or item_data == null:
		return ""
	if not is_inspected:
		return "Inspect: \"%s\"" % item_data.item_name
	return "Pick up %s" % item_data.item_name

func get_interaction_data() -> Dictionary:
	if not is_inspected:
		# No "item": the prompt stays small, without the item view
		return {"kind": "item_inspect"}
	return {"kind": "item", "item": inventory_item}

## The first interact inspects (the prompt grows into the full pickup view), the next picks it up
func on_interact() -> void:
	if is_taken or inventory_item == null:
		return
	if not is_inspected:
		is_inspected = true
		return

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return

	var result := player.acquire_item(inventory_item)
	if not result.get("ok", false):
		DebugUI.print(result.get("reason", "Cannot pick up item."))
		return

	is_taken = true
	queue_free()
