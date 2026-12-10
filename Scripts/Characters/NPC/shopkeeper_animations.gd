class_name ShopkeeperAnimations
extends Node

## Gives a shopkeeper some life: an invite when the player arrives in the hub, again now and then
## while they stay, and a wave goodbye when its shop is closed. Add it as a child of a shop that
## holds the shopkeeper model (shopkeep.tscn).
## The model's AnimationTree is a state machine (loop_Idle, Taunt1, Taunt2, Bye) whose transitions
## hold the blend times, set by the artists. This only travels to a state; the tree blends there
## and back to idle by itself

## When the arrival invite plays (the player arrived in the hub)
signal arrived
## When an invite (taunt) animation plays
signal invited
## When the goodbye wave plays
signal waved

## The model's AnimationTree. Empty: the first AnimationTree under the parent
@export var animation_tree: AnimationTree
## The invite when the player arrives in the hub
@export var arrival_animation: StringName = &"Taunt2"
## The invites while the player stays, played in turn (1, 2, 1, 2 ...)
@export var invite_animations: Array[StringName] = [&"Taunt1", &"Taunt2"]
## Played when the shop is closed
@export var goodbye_animation: StringName = &"Bye"
@export var idle_animation: StringName = &"loop_Idle"
## Seconds after the player gets control in the hub (the intro has ended) before the first invite
@export var first_invite_delay := 1.0
## Seconds between invites while the player stays in the hub, picked between these two
@export var invite_every_min := 20.0
@export var invite_every_max := 35.0

var _invite_timer: Timer
var _next_invite := 0
var _arrived := false

func _ready() -> void:
	if animation_tree == null:
		animation_tree = get_parent().find_child("AnimationTree", true, false) as AnimationTree
	if animation_tree == null:
		push_warning("ShopkeeperAnimations: no AnimationTree under %s" % get_parent().name)
		return
	# The shop is part of the hub, so this is ready when the player arrives there. The timer
	# stops while the game is paused (a shop is open) and goes with the hub
	_invite_timer = Timer.new()
	_invite_timer.one_shot = true
	_invite_timer.timeout.connect(_on_invite_timer)
	add_child(_invite_timer)
	_start_when_player_has_control()

## Nothing is said or played before the player's intro has ended. On the first start from the main
## menu, a Speech sibling with intro lines starts them (the first line, with a taunt) in place of
## the arrival greeting
func _start_when_player_has_control() -> void:
	# The player is added after the hub is ready; its intro has started by the next frame
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Player
	var first_start := false
	if player != null and player.intro_playing:
		first_start = await player.intro_finished
	var speech := get_parent().get_node_or_null("Speech") as SpeechComponent
	if first_start and speech != null and speech.has_intro():
		_arrived = true
		await get_tree().create_timer(first_invite_delay, false).timeout
		speech.start_intro()
		_invite_timer.start(randf_range(invite_every_min, invite_every_max))
	else:
		_invite_timer.start(first_invite_delay)

## The next invite (taunt) animation now, even from another animation (the tree blends there): for
## the intro lines, which come when the player talks
func taunt_now() -> void:
	var playback := _playback()
	if playback == null or invite_animations.is_empty():
		return
	playback.travel(invite_animations[_next_invite % invite_animations.size()])
	_next_invite += 1
	# No invited signal: that could say a taunt line over the intro line

## The first time is the arrival, after that the invites in turn
func _on_invite_timer() -> void:
	if not _arrived:
		_arrived = true
		if _travel_from_idle(arrival_animation):
			arrived.emit()
	else:
		invite()
	_invite_timer.start(randf_range(invite_every_min, invite_every_max))

## Waves the player over with the next invite in turn. Only from idle, so it never cuts into
## another animation; a skipped invite keeps its turn
func invite() -> void:
	if invite_animations.is_empty():
		return
	if _travel_from_idle(invite_animations[_next_invite % invite_animations.size()]):
		_next_invite += 1
		invited.emit()

func _travel_from_idle(state: StringName) -> bool:
	var playback := _playback()
	if playback == null or playback.get_current_node() != idle_animation:
		return false
	playback.travel(state)
	return true

## Even from an invite: the tree finishes it, then waves
func wave_goodbye() -> void:
	var playback := _playback()
	if playback != null:
		playback.travel(goodbye_animation)
		waved.emit()

## Call right after opening the shop: the next panel to close is the shop, and then it waves
func wave_when_closed(game_ui: GameUI) -> void:
	if game_ui != null and not game_ui.modal_closed.is_connected(wave_goodbye):
		game_ui.modal_closed.connect(wave_goodbye, CONNECT_ONE_SHOT)

func _playback() -> AnimationNodeStateMachinePlayback:
	if animation_tree == null:
		return null
	return animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
