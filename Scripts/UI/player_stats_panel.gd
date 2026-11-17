class_name PlayerStatsPanel
extends Control

@onready var stats_text: RichTextLabel = %StatsText

var player: Player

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
	for key: StringName in CharacterStats.stat_names():
		var total := float(player.stats.total.get(key))
		var bonus := player.stats.get_bonus(key)
		var row := "%s: %s" % [CharacterStats.get_stat_label(key), _format_number(total)]
		if not is_zero_approx(bonus):
			row += " (%s)" % CharacterStats.format_signed(bonus)
		lines.append(row)
	stats_text.text = "\n".join(lines)

func _on_health_changed(_current: float, _maximum: float) -> void:
	refresh()


func _on_cash_changed(_amount: int) -> void:
	refresh()

func _format_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.1f" % value
