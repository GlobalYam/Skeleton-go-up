class_name BaseRoom
extends Node


## The room's exits: the DoorPortal children of Doors, placed by hand. Door1 gets the first choice
@onready var doors_node: Node3D = get_node_or_null("Doors")
@onready var item_spawn_markers: Node3D = get_node_or_null("ItemSpawnMarkers")

var doors: Array[DoorPortal] = []

var item_pickup: PackedScene = preload("res://Scenes/Items/item_pickup.tscn")
var loot_chest_scene: PackedScene = preload("res://Scenes/Items/loot_chest.tscn")
var item_spawners: Array[Marker3D] = []

var enemies_remaining: int = 0
var room_data: RoomData
var is_cleared: bool = false
var _is_skipping: bool = false

## How big a room is, for how many enemies it can hold
enum RoomSize {
	SMALL,
	MEDIUM,
	LARGE,
}

## How big this room is. Combat and elite doors pick their room by it, from the number of enemies
## the room will get (RunManager.room_size_for and the thresholds in RunGenerationConfig)
@export var room_size: RoomSize = RoomSize.MEDIUM
## Spawned in the room's EnemySpawnAreas: depth x floor of them (RunManager.regular_enemy_count),
## each picked at random from this list, weighted by spawn_weights
@export var spawn_enemies: Array[PackedScene] = [
		preload("uid://do33to7n4ofmj"),  # bat_enemy.tscn
		preload("res://Scenes/Characters/Enemies/wizard_enemy.tscn"),
		preload("res://Scenes/Characters/Enemies/knight_enemy.tscn"),
		preload("res://Scenes/Characters/Enemies/rogue_enemy.tscn"),
]
## How likely each spawn_enemies entry is, in the same order: 2 is twice as likely as 1. A missing
## entry counts as 1. Default: half bats, a quarter wizards, an eighth each knights and rogues
@export var spawn_weights: Array[float] = [4.0, 2.0, 1.0, 1.0]
## The opening of a run: combat rooms of floor 1 up to this depth spawn only from early_enemies
## (elite rooms keep the usual mix). 0: no opening
@export var early_until_depth: int = 5
## Picked from in the opening rooms, weighted by early_weights. The first room of the run always gets
## exactly one of the first entry (a bat), whatever its count
@export var early_enemies: Array[PackedScene] = [
		preload("uid://do33to7n4ofmj"),  # bat_enemy.tscn
		preload("res://Scenes/Characters/Enemies/wizard_enemy.tscn"),
]
## How likely each early_enemies entry is, in the same order
@export var early_weights: Array[float] = [3.0, 1.0]
## Spawned on top of those in elite rooms: max(1, depth / 5) x floor of them
@export var elite_extra_enemies: Array[PackedScene] = [
		preload("uid://c5wohpo6566ib"),  # ghost_enemy.tscn
		preload("uid://cfxxeppspy0vr"),  # walking_gargoyle_enemy.tscn
]
## Spawned enemies are kept at least this far apart, when a free spot is found within 10 tries
@export var spawn_spacing: float = 1.5

@export_group("Boss room")
## Share of the usual depth x floor regular enemies a boss room spawns: 0.5 is half
@export_range(0.0, 2.0, 0.05) var boss_regular_share: float = 0.5
## Elite enemies a boss room spawns per floor, picked from elite_extra_enemies
@export var boss_elites_per_floor: int = 4
## Spawned once in every boss room, along with the room's usual enemies. On a big boss floor it is
## the big boss. It stands on the room's BossSpawnPoint marker (placed by hand, apart from the spawn
## areas); without one, at a random spot like the others. Empty: no boss enemy
@export var boss_enemy_scene: PackedScene = preload("res://Scenes/Characters/Enemies/big_guy_brute.tscn")
## Only the boss enemy spawns in a boss room, no regular or elite enemies with it (2026-12-10). Off:
## boss_regular_share and boss_elites_per_floor add them as before
@export var boss_alone: bool = true
## Every this many floors (5: floors 5, 10, 15...) the boss enemy is a big boss: extra scaling,
## health and size on top of its own. A placeholder for real boss fights. 0: never (the default:
## turned off 2026-12-10, every boss room has the normal Big Guy)
@export var big_boss_every_floors: int = 0
## Extra floors of enemy_scaling stacked on the big boss, on top of the floor's own
@export var big_boss_scaling_stacks: int = 10
## Multiplies the big boss's max health after everything else
@export var big_boss_health_multiplier: float = 10.0
## The big boss's body_size
@export var big_boss_size: float = 2.0
## Multiplies the big boss's attack_size, how big its attacks are (and so its reach)
@export var big_boss_attack_size: float = 2.0
## Percent attack speed added to the big boss: shorter recovery between attacks
@export var big_boss_attack_speed: float = 50.0
## Metres per second added to how fast the big boss's attacks travel
@export var big_boss_attack_velocity: float = 2.0
## Whether the boss room's usual enemies spawn alongside the big boss. Off: the big boss is alone
@export var big_boss_keeps_other_enemies: bool = true
@export_group("")
## How many enemies in this room may hold a combat token at a time. Holders chase the player straight
## on (EnemyCombat) instead of circling (EnemyCombatIdle/Pursue). When a holder dies, its token goes
## to another enemy. 0 turns tokens off
@export var combat_tokens: int = 2
## Makes every enemy in the room stronger on later floors, spawned or placed by hand. Shared by
## every room, so tuning Resources/Run/enemy_scaling.tres changes them all. Empty: no scaling
@export var enemy_scaling: EnemyScalingStrategy = preload("res://Resources/Run/enemy_scaling.tres")
## The boss enemy's scaling instead of enemy_scaling, stronger so the boss keeps up on later floors.
## Empty: the boss uses enemy_scaling
@export var boss_scaling: EnemyScalingStrategy = preload("res://Resources/Run/boss_scaling.tres")
## The boss drops this many coins per floor (times the player's gold gain, Player.get_kill_coins)
@export var boss_coins_per_floor: int = 10

# Living enemies in the room that can hold a token
var _token_enemies: Array[Enemy] = []
# The boss_enemy_scene enemy this room spawned, if any. It always takes a token first
var _boss_enemy: Enemy

func _ready() -> void:
	if doors_node != null:
		for i in doors_node.get_children():
			if i is DoorPortal:
				doors.append(i)
	
	if item_spawn_markers != null:
		for i in item_spawn_markers.get_children():
			if i is Marker3D:
				item_spawners.append(i)
	
	_spawn_enemies()
	
	var enemies: Array[Node]= find_children("*", "Enemy", true, false)
	enemies_remaining = 0
	for enemy_node: Node in enemies:
		var enemy := enemy_node as Enemy
		if enemy != null:
			_scale_enemy(enemy)
		if enemy != null and enemy.can_take_token():
			_token_enemies.append(enemy)
			enemy.killed.connect(_on_token_enemy_killed.bind(enemy))
		if enemy == null or not enemy.counts_toward_room_clear:
			continue
		enemies_remaining += 1
		if not enemy.killed.is_connected(on_enemy_killed):
			enemy.killed.connect(on_enemy_killed)
	 
	# Deferred: GameManager adds the room first and moves the player to its SpawnPoint after, so
	# "closest to the player" has to wait until the end of this frame
	_hand_out_tokens.call_deferred()
	if enemies_remaining <= 0:
		on_room_cleared()
	DebugUI.print(name)

## Gives combat tokens to the enemies without one that are closest to the player, until
## combat_tokens enemies hold one, or every enemy does. Random if there is no player yet.
## Elites first: if no elite holds a token, the closest elite without one gets the first free token.
## The boss enemy (boss_enemy_scene) before anyone: it always holds one, until it dies.
## Tokens are never taken from a holder, so this only applies when one is free
func _hand_out_tokens() -> void:
	var holders := _token_enemies.filter(func(enemy: Enemy) -> bool: return enemy.has_token).size()
	var waiting := _token_enemies.filter(func(enemy: Enemy) -> bool: return not enemy.has_token)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var player_pos := player.global_position
		waiting.sort_custom(func(a: Enemy, b: Enemy) -> bool:
			return a.global_position.distance_squared_to(player_pos) < b.global_position.distance_squared_to(player_pos))
	else:
		waiting.shuffle()
	var elite_holds := _token_enemies.any(func(enemy: Enemy) -> bool: return enemy.has_token and enemy.is_elite)
	if not elite_holds:
		var elite_index := waiting.find_custom(func(enemy: Enemy) -> bool: return enemy.is_elite)
		if elite_index > 0:
			waiting.push_front(waiting.pop_at(elite_index))
	var boss_index := waiting.find(_boss_enemy) if _boss_enemy != null else -1
	if boss_index > 0:
		waiting.push_front(waiting.pop_at(boss_index))
	for enemy: Enemy in waiting.slice(0, maxi(combat_tokens - holders, 0)):
		enemy.has_token = true

## A dying enemy gives its token back, and it goes to another enemy
func _on_token_enemy_killed(enemy: Enemy) -> void:
	_token_enemies.erase(enemy)
	if enemy.has_token:
		enemy.has_token = false
		_hand_out_tokens()

## Spawns the room's enemies at random spots in its EnemySpawnAreas, all at once. They fall to the
## floor from there. A room without spawn areas spawns nothing
func _spawn_enemies() -> void:
	var areas: Array[Node] = find_children("*", "EnemySpawnArea", true, false)
	if areas.is_empty():
		return
	var floor_number := RunManager.current_floor
	var depth := RunManager.current_depth
	# The same counts the door picked this room's size for
	var regular_count := RunManager.regular_enemy_count(floor_number, depth)
	var elite_count := 0
	if room_data and room_data.room_type == RoomData.RoomType.ELITE:
		elite_count = RunManager.elite_enemy_count(floor_number, depth)
	elif room_data and room_data.room_type == RoomData.RoomType.BOSS:
		# Fewer regular enemies, many more elites
		regular_count = roundi(regular_count * boss_regular_share)
		elite_count = boss_elites_per_floor * floor_number
	var is_boss_room := room_data != null and room_data.room_type == RoomData.RoomType.BOSS
	var big_boss := _is_big_boss_room() and boss_enemy_scene != null
	if big_boss and not big_boss_keeps_other_enemies:
		regular_count = 0
		elite_count = 0
	if is_boss_room and boss_enemy_scene != null and boss_alone:
		regular_count = 0
		elite_count = 0
	var scenes: Array[PackedScene] = []
	var pool := spawn_enemies
	var weights := spawn_weights
	var is_combat_room := room_data == null or room_data.room_type == RoomData.RoomType.COMBAT
	if is_combat_room and floor_number == 1 and depth <= early_until_depth and not early_enemies.is_empty():
		pool = early_enemies
		weights = early_weights
		if depth == 1:
			regular_count = mini(regular_count, 1)
			pool = early_enemies.slice(0, 1)
	if not pool.is_empty():
		for i in regular_count:
			scenes.append(_pick_weighted(pool, weights))
	if not elite_extra_enemies.is_empty():
		for i in elite_count:
			scenes.append(elite_extra_enemies.pick_random())
	# First, so it is the one made the big boss below
	if is_boss_room and boss_enemy_scene != null:
		scenes.push_front(boss_enemy_scene)
	var boss_marker := get_node_or_null("BossSpawnPoint") as Node3D
	var taken: Array[Vector3] = []
	for scene in scenes:
		var spot: Vector3 = areas.pick_random().random_point()
		if is_boss_room and boss_enemy_scene != null and taken.is_empty() and boss_marker != null:
			spot = boss_marker.global_position
		else:
			# Another spot if it is too close to an earlier one; after 10 tries the last one is used
			for attempt in 10:
				if not taken.any(func(other: Vector3): return other.distance_to(spot) < spawn_spacing):
					break
				spot = areas.pick_random().random_point()
		taken.append(spot)
		var enemy := scene.instantiate() as Node3D
		add_child(enemy)
		enemy.global_position = spot
		if is_boss_room and boss_enemy_scene != null and taken.size() == 1:
			_boss_enemy = enemy as Enemy
			RunManager.breadcrumb("Boss spawned: %s" % enemy.name)
			if _boss_enemy != null:
				_boss_enemy.become_boss()
				_boss_enemy.cash_reward = boss_coins_per_floor * floor_number
			if big_boss and _boss_enemy != null:
				_make_big_boss(_boss_enemy)
	if room_data and room_data.room_type == RoomData.RoomType.BOSS:
		AudioManager.play_audio(SoundEffect.SOUND_EFFECT_TYPE.BOSS_SPAWN)
		return
	AudioManager.play_audio_at_location(get_parent().global_position, SoundEffect.SOUND_EFFECT_TYPE.ENEMY_SPAWN)

## Whether this is a boss room on a big boss floor (big_boss_every_floors)
func _is_big_boss_room() -> bool:
	return room_data != null and room_data.room_type == RoomData.RoomType.BOSS \
			and big_boss_every_floors > 0 and RunManager.current_floor % big_boss_every_floors == 0

## Turns a freshly spawned enemy into the big boss: big_boss_scaling_stacks extra floors of
## enemy_scaling, max health times big_boss_health_multiplier, body size big_boss_size and its
## big_boss_attack_* bonuses, as one
## source of its own (the floor's scaling, added later by _scale_enemy, comes on top). Elite, so
## it takes a combat token first, and its health shows above it in debug mode
func _make_big_boss(enemy: Enemy) -> void:
	enemy.name = "BigBoss"
	enemy.is_elite = true
	enemy.show_debug_health = true
	var strategies: Array[Strategy] = []
	if enemy_scaling != null and big_boss_scaling_stacks > 0:
		var stacks := enemy_scaling.duplicate() as EnemyScalingStrategy
		stacks.floors = big_boss_scaling_stacks
		strategies.append(stacks)
	var health := StatMultiplyStrategy.new()
	health.stat = &"max_health"
	health.multiplier = big_boss_health_multiplier
	strategies.append(health)
	var size := StatMultiplyStrategy.new()
	size.stat = &"body_size"
	size.multiplier = big_boss_size
	strategies.append(size)
	var attack_size := StatMultiplyStrategy.new()
	attack_size.stat = &"attack_size"
	attack_size.multiplier = big_boss_attack_size
	strategies.append(attack_size)
	var attack_bonus := StatBonusStrategy.new()
	attack_bonus.set(&"attack_speed", big_boss_attack_speed)
	attack_bonus.set(&"attack_velocity", big_boss_attack_velocity)
	strategies.append(attack_bonus)
	enemy.stats.add_source(&"big_boss", strategies, StatsComponent.Group.RUN)
	enemy.stats.rebuild()
	enemy.health.fill()

## A random entry of pool, each as likely as its weight in weights (same order; a missing weight
## counts as 1, a weight of 0 never picks it)
func _pick_weighted(pool: Array[PackedScene], weights: Array) -> PackedScene:
	var total := 0.0
	for i in pool.size():
		total += float(weights[i]) if i < weights.size() else 1.0
	var roll := randf() * total
	for i in pool.size():
		roll -= float(weights[i]) if i < weights.size() else 1.0
		if roll < 0.0:
			return pool[i]
	return pool.back()

func on_enemy_killed() -> void:
	enemies_remaining -= 1
	if enemies_remaining <= 0: 
		on_room_cleared()

## Gives an enemy its copy of enemy_scaling for the floor. The enemy filled its health when it was
## created, so it is filled again at the new max
func _scale_enemy(enemy: Enemy) -> void:
	scale_enemy(enemy)

## Gives an enemy made after the room was set up, such as a boss's summoned skull, the floor's
## enemy_scaling. With scale_health off its max health stays as it is (the skulls keep their 5)
func scale_enemy(enemy: Enemy, scale_health := true) -> void:
	var floors := RunManager.current_floor - 1
	if enemy_scaling == null or floors <= 0 or enemy.stats == null:
		return
	var source := boss_scaling if enemy == _boss_enemy and boss_scaling != null else enemy_scaling
	var scaling := source.duplicate() as EnemyScalingStrategy
	scaling.floors = floors
	if not scale_health:
		scaling.max_health_percent_per_floor = 0.0
	var strategies: Array[Strategy] = [scaling]
	enemy.stats.add_source(self, strategies, StatsComponent.Group.RUN)
	enemy.stats.rebuild()
	enemy.health.fill()

## The room's boss died of its wounds (not removed by the debug tools). True for a boss room
## without a tracked boss enemy, as before
func _boss_was_killed() -> bool:
	if _boss_enemy == null:
		return true
	if not is_instance_valid(_boss_enemy):
		return false
	return _boss_enemy.health != null and _boss_enemy.health.is_dead()

func on_room_cleared() -> void:
	if room_data == null or is_cleared:
		return
	# A treasure room is cleared as soon as it is entered, so it has no door sound
	if room_data.room_type != RoomData.RoomType.TREASURE:
		AudioManager.play_audio_at_location(get_parent().global_position, SoundEffect.SOUND_EFFECT_TYPE.DOOR)
	# The hub reward only for a boss really killed: a debug skip or debug kill clears the room too
	if room_data.room_type == RoomData.RoomType.BOSS and _boss_was_killed():
		RunManager.boss_cleared_this_run = true

	_spawn_room_loot()
	
	for enemy: Enemy in find_children("*", "Enemy", true, false):
		if not enemy.counts_toward_room_clear and enemy.despawn_when_room_cleared:
			enemy.despawn()
	
	var choices = RunManager.get_next_choices()
	if choices.has(room_data) and room_data.room_type != RoomData.RoomType.TREASURE:
		choices.clear()
		print("Duplicate room, recalling function")
		on_room_cleared()
		return
	var advances_floor: bool = RunManager.next_door_advances_floor
	is_cleared = true
	
	if choices.is_empty():
		push_error("BaseRoom: no next rooms were returned")
		return
	
	# Doors without a choice stay inactive, and their banners hidden
	for i in mini(choices.size(), doors.size()):
		doors[i].setup_door(choices[i], advances_floor)
		_show_banners(doors[i], choices[i].room_type)

## While the debug menu is open, N skips the room (see skip_room()), like E kills enemies
func _unhandled_key_input(event: InputEvent) -> void:
	if not DebugUI.visible:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_N:
		return
	get_viewport().set_input_as_handled()
	skip_room()

## Removes the room's enemies, clears the room and goes through a random open door.
## In the hub this starts a run. Works once per room
func skip_room() -> void:
	if _is_skipping:
		return
	_is_skipping = true
	for enemy: Enemy in find_children("*", "Enemy", true, false):
		enemy.queue_free() # Removed, not killed: no cash, no death animation
	enemies_remaining = 0
	on_room_cleared()

	# Searched, not the doors list: the hub's door is not under Doors
	var open := find_children("*", "DoorPortal", true, false) \
		.filter(func(door: DoorPortal): return door.is_active)
	if open.is_empty():
		push_warning("BaseRoom: N pressed, but no door is open.")
		_is_skipping = false
		return
	var player = get_tree().get_first_node_in_group("player")
	open.pick_random().enter(player)

## Shows the hand-placed banners under a door as the type of the room behind it
func _show_banners(door: DoorPortal, type: RoomData.RoomType) -> void:
	for banner: RoomBanner in door.find_children("*", "RoomBanner", true, false):
		banner.show_room_type(type)

func _spawn_room_loot() -> void:
	if room_data == null:
		DebugUI.print("RoomData is missing!")
		return
	
	var has_loot_config := not room_data.loot_table.is_empty() or not room_data.loot_tags.is_empty()
	if not has_loot_config:
		return
	
	var count := room_data.loot_choice_count if room_data.loot_mode == RoomData.LootMode.CHEST \
		else room_data.loot_count
	var table := ItemFactory.pick_room_items(room_data, count)
	if table.is_empty():
		push_warning("Room %s has loot configured but the pool returned nothing" % room_data.room_name)
		return
	
	if room_data.loot_mode == RoomData.LootMode.CHEST:
		_spawn_loot_chest(table)
		return

	for i in mini(table.size(), item_spawners.size()):
		var pickup := item_pickup.instantiate() as ItemPickup
		pickup.setup_from_inventory_item(ItemFactory.create(table[i]))
		item_spawners[i].add_child(pickup)

func _spawn_loot_chest(table: Array[ItemData]) -> void:
	if item_spawners.is_empty():
		push_error("BaseRoom: loot mode is CHEST but no ItemSpawn marker exists.")
		return
	
	var chest := loot_chest_scene.instantiate() as LootChest
	if chest == null:
		push_error("BaseRoom: loot_chest.tscn does not instantiate as LootChest.")
		return

	# setup() is deliberately called before add_child(). LootChest._ready() can then
	# assume offers are already populated.
	chest.setup(table, room_data.loot_choice_count, room_data)
	item_spawners[0].add_child(chest)
