extends State
class_name PlayerDeath

## The player's death: the skeleton bursts into pieces like a pot (the broken skeleton takes the
## body's place), the worn and held items dissolve (see Dissolve), and the death screen comes up.
## Its button sends the player back to the hub. See docs/player.md

## The skeleton in pieces, each a RigidBody3D. Put where the body was when the player dies
@export var broken_model: PackedScene = preload("res://Assets/Skeleton/skeleton_broken/skeleton_broken.tscn")
## How hard the pieces fly out from the middle of the body
@export var burst_strength := 2.0
## How hard the pieces are thrown up as well
@export var burst_lift := 7
## How fast the pieces spin, in radians a second at most on each axis
@export var burst_spin := 12.0
## Metres the pieces start above the body, so none start inside the floor
@export var start_lift := 0.1
## Seconds the worn items take to dissolve
@export var item_dissolve_time := 0.6
## The colour of the glowing edge as the items dissolve
@export var item_dissolve_color := Dissolve.DEFAULT_EDGE_COLOR
## Seconds after death before the death screen shows
@export var screen_delay := 1.2
## Particles packed tight over the body as it swaps to the broken skeleton, to hide the swap
@export var swap_effect: PackedScene = preload("res://Scenes/Dynamics/death_burst.tscn")
## How many of swap_effect spawn at once: more makes the puff denser
@export var swap_bursts := 3
## Radius the swap puff emits from, smaller than the death effect so it covers the body
@export var swap_radius := 0.4
@export var death_screen: PackedScene = preload("res://Scenes/UI/death_screen.tscn")
## Seconds the music fades out in when the player dies; the death sound (the audio manager's Player
## Death entry, evilDeath.wav) starts once it is silent
@export var music_fade_time := 0.4

var player: Player
var stun: float

func enter():
	player = get_parent().character
	player.set_collision_layer_value(2, false)
	player.set_collision_mask_value(3, true)
	player.stop_flash()
	player.spawn_death_effect()
	_puff()
	var body: Array[MeshInstance3D] = []
	if player.equipment_visuals:
		body = player.equipment_visuals.own_meshes()
	_burst(body)
	for mesh: MeshInstance3D in body:
		mesh.hide()
	Dissolve.run(player, item_dissolve_time, item_dissolve_color, 0.0, body)
	get_tree().create_timer(screen_delay).timeout.connect(_show_death_screen)
	_death_sound()

## Fades every song out fast, then plays the death sound. On the audio manager, so it carries on
## through the hub reload
func _death_sound() -> void:
	AudioManager.stop_all_music(music_fade_time)
	# The hub song is a managed player in the hub, not one of the manager's music tracks
	var hub_song: Node = AudioManager.get_managed_player("hub_song")
	if hub_song != null and hub_song.get("playing"):
		hub_song.create_tween().tween_property(hub_song, "volume_db", -80.0, music_fade_time)
	get_tree().create_timer(music_fade_time).timeout.connect(
			AudioManager.play_audio.bind(SoundEffect.SOUND_EFFECT_TYPE.PLAYER_DEATH))

func physics_update(_delta: float):
	if player.is_on_floor():
		player.velocity = Vector3.ZERO

# The broken skeleton where the body is, the same size, its pieces thrown out and spun
func _burst(body: Array[MeshInstance3D]) -> void:
	if broken_model == null:
		return
	var broken := broken_model.instantiate() as Node3D
	var pieces: Array[RigidBody3D] = []
	pieces.assign(broken.find_children("*", "RigidBody3D", true, false))
	if pieces.is_empty():
		broken.free()
		return
	# Where the broken model must sit so its piece meshes land on the body mesh. Physics bodies can't
	# be scaled, so the scale goes on each piece's mesh and shape instead
	var piece_local := (pieces[0].get_child(0) as Node3D).transform
	var target: Transform3D = (body[0].global_transform if not body.is_empty() \
			else player.player_model.global_transform) * piece_local.affine_inverse()
	var size := target.basis.get_scale().x
	for piece in pieces:
		# Set before the pieces enter the physics world: they must not push the player or enemies
		piece.collision_layer = 0
		# Thin bones moving fast would pass into the floor
		piece.continuous_cd = true
		for child in piece.get_children():
			(child as Node3D).transform = (child as Node3D).transform.scaled(Vector3.ONE * size)
	GameManager.spawn_parent(player).add_child(broken)
	broken.global_transform = Transform3D(target.basis.orthonormalized(), target.origin + Vector3.UP * start_lift)
	var center := player.get_visual_center()
	for piece in pieces:
		var mesh := piece.get_child(0) as MeshInstance3D
		mesh.set_meta(CharacterOutline.OUTLINED, true)
		mesh.material_overlay = CharacterOutline.overlay_for(mesh)
		var piece_center := mesh.global_transform * mesh.get_aabb().get_center()
		var out := piece_center - center
		out.y = 0.0
		piece.apply_central_impulse(out.normalized() * burst_strength \
				+ Vector3.UP * burst_lift * randf_range(0.6, 1.0))
		piece.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) \
				* burst_spin

# A dense puff over the middle of the body, spawned before the body is hidden
func _puff() -> void:
	if swap_effect == null:
		return
	var center := player.get_visual_center()
	for i in swap_bursts:
		var emitter := ParticleEmitter.spawn(swap_effect, player, swap_radius)
		if emitter:
			emitter.global_position = center + emitter.offset

func _show_death_screen() -> void:
	var screen := death_screen.instantiate() as DeathScreen
	player.get_tree().current_scene.add_child(screen)
	screen.continue_pressed.connect(_end_run)
	screen.open(RunManager.current_floor)

func _end_run() -> void:
	# Coins still in the level are not lost, see Coin. Before end_run() too, so they are saved
	Coin.collect_all(player)
	# Before end_run(), which saves, so the hub reloads without the run's items
	player.inventory_manager.clear_run_items()
	RunManager.end_run()
