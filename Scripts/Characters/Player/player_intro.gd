extends State
class_name PlayerIntro

## Skelly falling into the hub, the player's first state every time the hub loads: slower on the
## first start of the game, faster when back from a run. No control until it ends.
##
## The code owns the timing: the impact comes a fixed lead after the hub appears. The fall sound is
## started so that it ends at the impact, and the model stays hidden until the fall animation has to
## start for its landing frame to meet it, at any speed. At the impact: the thud, dust at the feet, a
## camera shake, then the impact animation (if there is one), and idle when the last animation ends.
##
## The animations are played straight on the model's AnimationPlayer with the AnimationTree off,
## so the artists' tree needs no intro nodes: the tree is switched back on at the end.
## Uses the fall and the get-up that the Skelly.glb import slices out of FallIntro (Fall: frames
## 0-16, Getup: 17-258; the whole FallIntro is no longer imported), with landing_time below 0: the
## end of Fall is the landing. One animation alone also works: impact_animation empty and
## landing_time at its landing frame

## The fall: plays first. With no impact_animation it is the whole intro
@export var fall_animation: StringName = &"Fall"
## Plays from the impact to the end. Empty: the fall animation goes on through the landing
@export var impact_animation: StringName = &"Getup"
## Seconds into the fall animation (at speed 1) where the feet hit the ground. Below 0: the end of
## the fall animation (Fall: 16 frames at 30 fps, 0.53 s)
@export var landing_time := -1.0

@export_group("Sound")
## Whoosh before the landing: started so that it ends at the impact (cut at the start when the lead
## is shorter than the sound)
@export var fall_sound: AudioStream = preload("res://Assets/Audio/Player/falling.wav")
## The fall sound swells: it starts at fall_start_db and rises evenly (in dB) to fall_volume_db at
## the impact, as if Skelly were coming closer. Started partway in (respawn), it starts partway up
@export var fall_volume_db := -6.0
@export var fall_start_db := -24.0
## Plays at the impact
@export var impact_sound: AudioStream = preload("res://Assets/Audio/Player/falling_thud.wav")
@export var impact_volume_db := 0.0

## Turns the model around before the fall: the model's front is away from the camera by default
@export var turn_around := true

@export_group("Fade")
## Seconds the screen fades from black when the hub first loads. 0: no fade
@export var fade_time := 1.0
## Also fade from black when back from a run
@export var fade_on_respawn := false
## Seconds into the fade before the intro's clock starts (the fall sound, then the animation).
## The sound starts quiet, so it can begin before the fade has ended
@export var fade_lead := 0.5

@export_group("Camera")
## With the fade from black: the camera starts this many metres higher and comes down to its place
## as the hub fades in, slowing to a stop. 0: no move
@export var camera_drop := 4.0
@export var camera_drop_time := 2.5

@export_group("Music")
## The hub song starts at the landing and swells from silence to its own volume over this many
## seconds (the Music bus keeps the player's music volume setting)
@export var music_fade_in := 3.0

@export_group("First start")
## Animation speed on the first start of the game, from the main menu
@export var first_speed := 1.0
## Seconds from the hub appearing to the impact. falling.wav is 2.1 s, so 2.1 plays all of it
@export var first_lead := 2.1

@export_group("Respawn")
## Animation speed when the hub loads after a run ends
@export var respawn_speed := 2.0
## Seconds from the hub appearing to the impact: only the end of the fall sound plays
@export var respawn_lead := 0.7

@export_group("Impact")
@export var dust: PackedScene = preload("res://Scenes/Dynamics/landing_dust.tscn")
## Camera shake at the impact, seconds. 0: none
@export var shake_time := 0.3

var player: Player
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var model: Node3D
var _speed := 1.0
## Seconds since the intro started
var _time := 0.0
## When the fall animation starts and when the impact comes, in intro seconds
var _fall_start := 0.0
var _impact_at := 0.0
var _fall_started := false
var _impacted := false
var _sound_started := false
## Waiting for the main menu's loading screen to go: the game runs under it while it fades out
var _waiting := false
## The black screen while fading from black, null otherwise
var _black: ColorRect
var _pcam: Node3D
## The camera's own follow offset, put back at the end
var _camera_offset := Vector3.ZERO
var _camera_tween: Tween
var _camera_moves := false

func enter():
	player = get_parent().character
	model = player.get_node("%PlayerModel")
	animation_tree = model.find_children("*", "AnimationTree", true, false).pop_front()
	if animation_tree:
		animation_player = animation_tree.get_node_or_null(animation_tree.anim_player) as AnimationPlayer
	if animation_player == null or not animation_player.has_animation(fall_animation):
		push_warning("PlayerIntro: no '%s' animation on the player model, skipping the intro" % fall_animation)
		_finish.call_deferred()
		return
	player.intro_playing = true
	player.velocity = Vector3.ZERO
	var respawn := RunManager.hub_entry_after_run
	RunManager.hub_entry_after_run = false
	player.intro_first_start = not respawn
	_speed = maxf(respawn_speed if respawn else first_speed, 0.01)
	_impact_at = maxf(respawn_lead if respawn else first_lead, 0.0)
	var landing := landing_time
	if landing < 0.0:
		landing = animation_player.get_animation(fall_animation).length
	_fall_start = _impact_at - landing / _speed
	_time = 0.0
	_fall_started = false
	_impacted = false
	model.visible = false
	# The model itself, not Player.face_direction(): this runs in the state machine's _ready(),
	# before the player's own @onready vars (its model reference) are set
	if turn_around:
		model.rotate_y(PI)
	_sound_started = fall_sound == null
	_black = null
	_pcam = player.get_node_or_null("%PhantomCamera3D") as Node3D
	if _pcam:
		_camera_offset = _pcam.get("follow_offset")
	_camera_moves = false
	if fade_time > 0.0 and (fade_on_respawn or not respawn):
		_add_black()
		_camera_moves = camera_drop != 0.0 and _pcam != null
	# Nothing starts while the loading screen is up: _tick() starts the fade and the clock after it
	_waiting = true
	# After GameManager has moved the player to the spawn point (it does that after add_child), so
	# the camera starts on Skelly instead of sliding over from where the player was made
	_snap_camera.call_deferred()
	_tick(0.0)

func exit():
	if player and player.intro_playing:
		player.intro_playing = false
		player.intro_finished.emit(player.intro_first_start)
	if model:
		model.visible = true
	if animation_player and animation_player.animation_finished.is_connected(_on_animation_finished):
		animation_player.animation_finished.disconnect(_on_animation_finished)
	if animation_player:
		animation_player.stop()
	if animation_tree:
		animation_tree.active = true
	if _camera_tween and _camera_tween.is_valid():
		_camera_tween.kill()
	if _pcam:
		_pcam.set("follow_offset", _camera_offset)

func physics_update(delta: float):
	if animation_player == null:
		return
	_tick(delta)

func _tick(delta: float) -> void:
	if _waiting:
		if _loading_screen_up():
			return
		_waiting = false
		if _black:
			_fade_black()
			_time = -fade_lead
		if _camera_moves:
			_camera_tween = _pcam.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_camera_tween.tween_property(_pcam, "follow_offset", _camera_offset, camera_drop_time)
	else:
		_time += delta
	# The fall sound ends at the impact; started partway in when the lead is shorter than it
	if not _sound_started:
		var sound_start := _impact_at - fall_sound.get_length()
		if _time >= sound_start:
			_sound_started = true
			_play_fall(_time - sound_start)
	if not _fall_started and _time >= _fall_start:
		_fall_started = true
		model.visible = true
		animation_tree.active = false
		animation_player.animation_finished.connect(_on_animation_finished)
		animation_player.play(fall_animation, 0.0, _speed)
		# A lead shorter than the fall: start partway in, so the landing still meets the impact
		animation_player.seek((_time - _fall_start) * _speed, true)
	if not _impacted and _time >= _impact_at:
		_impacted = true
		_impact()

func _impact() -> void:
	_start_music()
	if impact_sound:
		_play(impact_sound, impact_volume_db, 0.0)
	var level := ParticleEmitter.level_of(player)
	if dust and level:
		var emitter := ParticleEmitter.spawn(dust, player)
		if emitter:
			emitter.global_position = player.global_position + Vector3(0, 0.1, 0)
	if shake_time > 0.0 and player.camera_3d:
		player.camera_3d.shake_on()
		get_tree().create_timer(shake_time).timeout.connect(player.camera_3d.shake_off)
	if impact_animation != &"" and animation_player.has_animation(impact_animation):
		animation_player.play(impact_animation, 0.0, _speed)
	elif not animation_player.is_playing():
		# The fall already ended at the landing and there is nothing after it
		_finish()

func _on_animation_finished(animation: StringName) -> void:
	# The fall ending at the landing hands over to the impact animation, not to idle
	if animation == fall_animation and not _impacted:
		return
	_finish()

func _finish() -> void:
	state_transitioned.emit(self, "playeridle")

func _snap_camera() -> void:
	if _pcam == null:
		return
	if _camera_moves:
		_pcam.set("follow_offset", _camera_offset + Vector3(0, camera_drop, 0))
	if _pcam.has_method("teleport_position"):
		_pcam.teleport_position()

## The hub song (hub_audio.gd leaves it to the intro), swelling from silence. The swell is even in
## loudness, not in dB, so it does not jump in at the end
func _start_music() -> void:
	var song := AudioManager.get_managed_player("hub_song")
	if song == null or song.get("playing"):
		return
	var target: float = song.get("volume_db")
	song.set("volume_db", -80.0)
	song.call("play")
	if music_fade_in <= 0.0:
		song.set("volume_db", target)
		return
	var set_share := func(share: float) -> void:
		if is_instance_valid(song):
			song.set("volume_db", target + linear_to_db(maxf(share, 0.0001)))
	song.create_tween().tween_method(set_share, 0.0, 1.0, music_fade_in)

## A plain sound on the SFX bus, freed when done. Not through AudioManager: it can't start partway in
func _play(stream: AudioStream, volume_db: float, from: float) -> void:
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume_db
	audio.bus = &"SFX"
	audio.finished.connect(audio.queue_free)
	add_child(audio)
	audio.play(from)

## A black screen over the game (under the loading screen), until _fade_black()
func _add_black() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_black)
	add_child(layer)

func _fade_black() -> void:
	var layer := _black.get_parent()
	var tween := layer.create_tween()
	tween.tween_property(_black, "modulate:a", 0.0, fade_time)
	tween.tween_callback(layer.queue_free)
	_black = null

## The main menu's loading screen is still showing (its backdrop is hidden once it has faded out)
func _loading_screen_up() -> bool:
	var loading := get_node_or_null("/root/LoadingScreen")
	if loading == null:
		return false
	var backdrop := loading.get_node_or_null("Backdrop") as CanvasItem
	return backdrop != null and backdrop.visible

## The fall sound, swelling from fall_start_db to fall_volume_db over what is left of it
func _play_fall(from: float) -> void:
	var length := fall_sound.get_length()
	var played := clampf(from / length, 0.0, 1.0)
	var audio := AudioStreamPlayer.new()
	audio.stream = fall_sound
	audio.bus = &"SFX"
	audio.volume_db = lerpf(fall_start_db, fall_volume_db, played)
	audio.finished.connect(audio.queue_free)
	add_child(audio)
	audio.play(from)
	audio.create_tween().tween_property(audio, "volume_db", fall_volume_db, maxf(length - from, 0.01))
