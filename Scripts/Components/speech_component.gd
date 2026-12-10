class_name SpeechComponent
extends Node

## Lets a character speak a line from its SpeechLines for a trigger, as floating text over its
## head (FloatingTexts.say). Add it as a child of the character (the speaker is the parent, or
## speaker if set). A ShopkeeperAnimations sibling triggers the greeting, taunts and goodbye with
## its animations; call speak() for anything else, such as on_interact. See docs/dialogue.md

## The lines; edit them in their .tres file (Resources/Dialogue)
@export var lines: SpeechLines
## The node the text appears over. Empty: the parent
@export var speaker: Node3D
## Metres above the usual speech height (the bark style's world_offset), for tall or raised
## speakers such as the shopkeepers behind their counters
@export var extra_height := 2.2
## Chance (0-1) that a taunt animation also says a line, so the taunts are not all talking
@export_range(0.0, 1.0) var taunt_chance := 0.5
## Seconds an intro line stays at least; talking to the character before then does not skip it
@export var intro_line_time := 2.5

@export_group("Voice")
## Played while a line appears, a blip every few letters, each at a random pitch. Its sound,
## volume and bus are the audio manager's entry for this type (Speech Voice). Unassigned: silent
@export var voice_sound := SoundEffect.SOUND_EFFECT_TYPE.SPEECH_VOICE
## A blip every this many letters (spaces not counted)
@export_range(1, 10) var voice_every_letters := 2
@export var voice_pitch_min := 0.85
@export var voice_pitch_max := 1.35

# Per trigger: the lines still to say before a list repeats
var _queues := {}
var _voice_player: AudioStreamPlayer3D
var _voice_timer: Timer
var _blips_left := 0
var _animations: ShopkeeperAnimations
## The next intro line to say, -1 when no intro is going on
var _intro_next := -1
## Time (msec) until which the current intro line can't be replaced
var _intro_busy_until := 0

func _ready() -> void:
	if speaker == null:
		speaker = get_parent() as Node3D
	if speaker != null and extra_height != 0.0:
		# A point above the speaker for the text to follow, so the text sits higher
		var point := Node3D.new()
		point.name = "SpeechPoint"
		speaker.add_child.call_deferred(point)
		var base := speaker
		point.ready.connect(func() -> void:
			point.global_position = base.global_position + Vector3.UP * extra_height, CONNECT_ONE_SHOT)
		speaker = point
	var voice: SoundEffect = AudioManager.get_sound_effect(voice_sound)
	if voice != null and voice.sound_effect != null:
		_voice_player = AudioStreamPlayer3D.new()
		_voice_player.stream = voice.sound_effect
		_voice_player.volume_db = voice.volume
		_voice_player.bus = voice.bus_name
		# The same 3D settings as the audio manager's sounds (sound_effect_settings.gd)
		_voice_player.unit_size = 3.0
		_voice_player.max_db = 0.0
		add_child(_voice_player)
		_voice_timer = Timer.new()
		_voice_timer.timeout.connect(_blip)
		add_child(_voice_timer)
	var animations := get_parent().get_node_or_null("Animations") as ShopkeeperAnimations
	_animations = animations
	if animations != null:
		animations.arrived.connect(speak.bind(&"greeting"))
		animations.invited.connect(func() -> void:
			if randf() < taunt_chance:
				speak(&"taunt"))
		animations.waved.connect(speak.bind(&"goodbye"))

## Says the next line for a trigger (&"greeting", &"interact", &"taunt", &"goodbye"). Returns the
## line, or "" if the list is empty
## During the intro, talking to the character (&"interact") says the next intro line and every
## other trigger says nothing
func speak(trigger: StringName) -> String:
	if is_in_intro():
		return _say_next_intro() if trigger == &"interact" else ""
	var line := next_line(trigger)
	_say(line)
	return line

func has_intro() -> bool:
	return lines != null and not lines.intro.is_empty()

## An intro line is still to be said
func is_in_intro() -> bool:
	return _intro_next >= 0

## Starts the intro: says the first line (the invite) with a taunt. ShopkeeperAnimations calls it
## when the player gets control after starting the game from the main menu
func start_intro() -> void:
	if not has_intro():
		return
	_intro_next = 0
	_intro_busy_until = 0
	_say_next_intro()

## The next intro line with a taunt animation. Nothing while the current one is still fresh, so
## talking to the character can't skip a line
func _say_next_intro() -> String:
	if Time.get_ticks_msec() < _intro_busy_until:
		return ""
	var line := lines.intro[_intro_next]
	_intro_next += 1
	if _intro_next >= lines.intro.size():
		_intro_next = -1
	_intro_busy_until = Time.get_ticks_msec() + int(intro_line_time * 1000.0)
	if _animations != null:
		_animations.taunt_now()
	_say(line, intro_line_time)
	return line

func _say(line: String, min_time := 0.0) -> void:
	if line != "" and speaker != null:
		FloatingTexts.say(line, speaker, min_time)
		_start_voice(line)

# Blips for as long as the letters take to appear (the speech style's letter_stagger)
func _start_voice(line: String) -> void:
	if _voice_player == null:
		return
	var letters := line.replace(" ", "").replace("\n", "").length()
	var stagger: float = FloatingTexts.STYLES[FloatingText.Style.BARK].letter_stagger
	_blips_left = ceili(float(letters) / voice_every_letters)
	_voice_timer.start(maxf(stagger * voice_every_letters, 0.03))
	_blip()

func _blip() -> void:
	if _blips_left <= 0:
		_voice_timer.stop()
		return
	_blips_left -= 1
	if is_instance_valid(speaker) and speaker.is_inside_tree():
		_voice_player.global_position = speaker.global_position
	_voice_player.pitch_scale = randf_range(voice_pitch_min, voice_pitch_max)
	_voice_player.play()

func next_line(trigger: StringName) -> String:
	if lines == null:
		return ""
	var all := lines.lines_for(trigger)
	if all.is_empty():
		return ""
	if not lines.no_repeats:
		return all.pick_random()
	var queue: Array = _queues.get(trigger, [])
	if queue.is_empty():
		queue = all.duplicate()
		queue.shuffle()
		_queues[trigger] = queue
	return queue.pop_back()
