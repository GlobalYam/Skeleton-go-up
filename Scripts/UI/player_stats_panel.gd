class_name PlayerStatsPanel
extends Control

@onready var stats_text: RichTextLabel = %StatsText

var player: Player

## The stats the game uses for the player, in this order. Left out: defence, crit_multi,
## iframes and life_steal (nothing reads them), stance (no item changes it) and
## windup/recovery time (the player's weapon sets those)
const SHOWN_STATS: Array[StringName] = [
	&"max_health", &"move_speed", &"attack", &"strength", &"attack_speed", &"attack_velocity", &"attack_size",
	&"crit_chance", &"cash_gain",
]
## Stats whose total is a base value plus items; the rest are shown as the bonus itself
const WITH_BASE: Array[StringName] = [&"max_health", &"move_speed", &"attack_size", &"crit_chance"]

func bind_player(source: Player):
	player = source
	if not player.stats.changed.is_connected(refresh):
		player.stats.changed.connect(refresh)
	if not player.health.health_changed.is_connected(_on_health_changed):
		player.health.health_changed.connect(_on_health_changed)
	if not player.cash_changed.is_connected(_on_cash_changed):
		player.cash_changed.connect(_on_cash_changed)
	refresh()

func refresh():
	if player == null:
		return
	var lines := PackedStringArray()
	lines.append("Health: %s : %s" % [
		_format_number(player.health.current_health),
		_format_number(player.stats.total.max_health)
	])
	lines.append("Cash: %d" % player.get_cash())
	lines.append("")
	for key: StringName in SHOWN_STATS:
		var row := "%s: %s" % [CharacterStats.get_stat_label(key), _format_stat(key)]
		# Where the total includes a base value, the items' share is shown after it
		var bonus := player.stats.get_bonus(key)
		if key in WITH_BASE and not is_zero_approx(bonus):
			row += " (%s)" % CharacterStats.format_key_value(key, bonus)
		lines.append(row)
	stats_text.text = "\n".join(lines)

func _on_health_changed(_current: float, _maximum: float) -> void:
	refresh()


func _on_cash_changed(_amount: int) -> void:
	refresh()

## Each stat as the game applies it. Attack is only the bonus, since damage is the weapon's
## damage plus that bonus. attack_size multiplies the weapon's hitbox
func _format_stat(key: StringName) -> String:
	var total := float(player.stats.total.get(key))
	match key:
		&"attack":
			return CharacterStats.format_signed(player.stats.get_bonus(key))
		&"attack_speed":
			return "%+d%%" % roundi(total) if is_equal_approx(total, roundf(total)) else "%+.1f%%" % total
		&"crit_chance":
			return "%s%%" % _format_number(total)
		&"attack_size":
			return "x%s" % _format_number(total)
		&"attack_velocity", &"cash_gain", &"strength":
			return CharacterStats.format_signed(total)
	return _format_number(total)

func _format_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.1f" % value
