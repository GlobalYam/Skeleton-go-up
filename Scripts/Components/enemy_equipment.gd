@tool
class_name EnemyEquipment
extends Node

## Puts an EnemyLoadout on a modular enemy (the lil guy): its hat on the model's HatPoint, its weapon
## on the WeaponPoint, and its tint on the model. In game the enemy also gets what the items do, as
## the player would: their effects go on its stats (base values, no rolls) and it attacks with the
## weapon (its WeaponData, windup_time included) instead of its own attack.
##
## The points stand in for the player's sockets: a hat goes on HatPoint (SocketHead) exactly as it
## sits on the player's head, and a weapon on WeaponPoint (SocketHandRight) with the placement the
## player holds it with (its visual profile). WeaponPoint follows the staff bone (staff_2), not the
## hand: the animations turn the staff, while the hand bone only follows it roughly, so a weapon on
## the hand pointed into the floor when attacking. It lies along the staff, grip where the hand
## holds it. OffHandPoint (on the right hand) stands in for SocketHandLeft, for off-hand items
## later; nothing uses it yet.
## So moving, turning or scaling a point in the model scene moves every hat or every weapon at
## once; the points' scale is the size of all items on this enemy.
## In the editor the first hat and the weapon are shown on the points (not saved), so the points
## can be adjusted by eye. The tint, and a wild card's random items, are only shown in game

## The bone the player's SocketHead follows (player_model.tscn). Hats were modelled on it
const HEAD_BONE := &"Skelly_spine_006"
## The rig every wearable is modelled on, the same as EquipmentVisuals.reference_rig
const REFERENCE_RIG := "res://Assets/Skeleton/Skelly.glb"

@export var loadout: EnemyLoadout:
	set(value):
		loadout = value
		if is_inside_tree() and Engine.is_editor_hint():
			_refresh.call_deferred()

## A hat's transform on HatPoint: where hats sit on the reference rig's head at its rest pose.
## Worked out once from REFERENCE_RIG, like EquipmentVisuals._authoring_to_socket()
static var _hat_on_head: Variant = null

var _drawn: Array[Node3D] = []

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	for node in _drawn:
		if is_instance_valid(node):
			node.queue_free()
	_drawn.clear()
	if loadout == null:
		return
	var editor := Engine.is_editor_hint()
	var hat: Resource = null
	var weapon: Resource = loadout.get("weapon")
	var tint: Color = loadout.get("tint")
	if loadout.get("wild_card"):
		# Only in game: the item list (ItemRegistery) is not loaded in the editor
		if editor:
			return
		hat = _random_item(func(item: ItemData) -> bool:
			return item is EquipmentData and item.loot_tags.has(&"head"))
		weapon = _random_item(func(item: ItemData) -> bool:
			return item is WeaponItemData and item.weapon != null)
		tint = Color.from_hsv(randf(), 0.55, 1.0)
	else:
		var hats: Array = loadout.get("hats")
		if not hats.is_empty():
			hat = hats[0] if editor else hats.pick_random()
	_add_hat(hat)
	_add_weapon(weapon)
	if not editor:
		_tint(tint)
		_wear([hat, weapon])
		_hold(weapon)

## A random item that has enemy_allowed on and passes fits, or null if there is none
func _random_item(fits: Callable) -> ItemData:
	var registry := get_node_or_null(^"/root/ItemRegistery")
	if registry == null:
		return null
	var pool: Array = registry.get_all().filter(func(item: ItemData) -> bool:
		return item != null and item.enemy_allowed and fits.call(item))
	return pool.pick_random() if not pool.is_empty() else null

## Adds the items' effects to the enemy's stats, as for the player's run items. Done in this node's
## _ready, which comes before the enemy's own: the enemy fills its health there, so a helmet's max
## health counts from the start
func _wear(items: Array) -> void:
	var stats := StatsComponent.find_on(owner)
	if stats == null:
		return
	for item: ItemData in items:
		if item != null:
			stats.add_source(item, item.strategies, StatsComponent.Group.RUN)
	stats.rebuild()

## The enemy attacks with the weapon: its WeaponComponent holds it like the player's main hand.
## A non-white attack_tint on the loadout is applied to a copy, so the shared player weapon keeps its own
func _hold(item: WeaponItemData) -> void:
	var weapon := owner.get("weapon") as Weapon
	if weapon == null or item == null or item.weapon == null:
		return
	var data := item.weapon
	if loadout.attack_tint != Color.WHITE:
		data = data.duplicate() as WeaponData
		data.attack_tint = loadout.attack_tint
	weapon.set_weapon(data)

func _add_hat(item: Resource) -> void:
	if item == null:
		return
	var point := _point(&"HatPoint")
	var visual := _instantiate(_item_scene(item))
	if point == null or visual == null:
		return
	visual.transform = _hat_transform()
	point.add_child(visual)
	_drawn.append(visual)

## The weapon's main-hand placement from its visual profile. auto_center and world_offset are
## not used: no weapon sets them today
func _add_weapon(item: Resource) -> void:
	if item == null:
		return
	var point := _point(&"WeaponPoint")
	var profile: Resource = item.get("visual_profile")
	if point == null or profile == null:
		return
	for placement: Resource in profile.get("placements"):
		if placement.get("ring_index") != -1 or placement.get("equipment_slot") != EquipmentSlot.Type.HAND:
			continue
		var visual := _instantiate(_item_scene(item))
		if visual == null:
			return
		visual.transform = placement.get("local_transform")
		visual.scale *= placement.get("visual_scale") as float
		point.add_child(visual)
		_drawn.append(visual)
		return

## A copy of each material of the model's meshes, multiplied by the tint, so enemies sharing the
## model never change each other's colour. Only the model's own meshes (the skeleton's direct
## children); the drawn items sit under the points and keep their colours
func _tint(tint: Color) -> void:
	if tint == Color.WHITE:
		return
	var skeleton := _point(&"HatPoint")
	while skeleton != null and not skeleton is Skeleton3D:
		skeleton = skeleton.get_parent()
	if skeleton == null:
		return
	for child in skeleton.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material == null:
				continue
			material = material.duplicate() as BaseMaterial3D
			material.albedo_color *= tint
			mesh.set_surface_override_material(surface, material)

func _point(point_name: StringName) -> Node3D:
	var root := owner if owner != null else get_parent()
	return root.find_child(String(point_name), true, false) as Node3D if root else null

func _item_scene(item: Resource) -> PackedScene:
	if item == null:
		return null
	var profile: Resource = item.get("visual_profile")
	if profile != null and profile.get("visual_scene") != null:
		return profile.get("visual_scene")
	return item.get("model")

## Items are cosmetic here: a scene's collision areas, such as a pickup's, are removed
func _instantiate(scene: PackedScene) -> Node3D:
	if scene == null:
		return null
	var visual := scene.instantiate() as Node3D
	if visual == null:
		return null
	for node in visual.find_children("*", "CollisionObject3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	return visual

static func _hat_transform() -> Transform3D:
	if _hat_on_head == null:
		_hat_on_head = Transform3D.IDENTITY
		var rig := (load(REFERENCE_RIG) as PackedScene).instantiate()
		var skeletons := rig.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			var skeleton := skeletons[0] as Skeleton3D
			var bone := skeleton.find_bone(HEAD_BONE)
			if bone >= 0:
				var skeleton_from_authoring := _transform_in(skeleton, rig).affine_inverse()
				_hat_on_head = skeleton.get_bone_global_rest(bone).affine_inverse() * skeleton_from_authoring
		rig.free()
	return _hat_on_head

# A copy of EquipmentVisuals.transform_in(): that script is not a tool script, so it can't be used
# here in the editor
static func _transform_in(node: Node, root: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current := node
	while current != null and current != root:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result
