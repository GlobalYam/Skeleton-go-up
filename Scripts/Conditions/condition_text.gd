class_name ConditionText
extends RefCounted

## Adds what a condition does under any text that names it in quotes: "Gain "Rush" for 5 seconds."
## gets a line "[Rush: +10 move-speed and +10 attack-velocity. (Does not stack)]" after it.
## The definitions come from the condition files in Resources/Conditions/ (ConditionData.description),
## so the text on every item stays in step with the condition. See docs/conditions.md
## Use it from UI scripts only: from ItemData or other game scripts it closes a compile cycle
## through the RunManager autoload

const FOLDER := "res://Resources/Conditions"

static var _by_name: Dictionary = {}
static var _loaded := false
static var _quoted: RegEx

## The text with a definition line for every condition it names, each once, in the order named
static func with_definitions(text: String) -> String:
	var lines := PackedStringArray()
	for data in named_in(text):
		lines.append("[lb]%s[rb]" % data.get_definition())
	if lines.is_empty():
		return text
	return text.strip_edges(false, true) + "\n" + "\n".join(lines)

## The text exactly as written, with every condition it names in quotes coloured (its text_color)
## and made a link ("condition:Name"), so a RichTextLabel can show its definition on hover. See
## ConditionHover. Quotes around other words stay plain
static func with_links(text: String) -> String:
	if _quoted == null:
		_quoted = RegEx.create_from_string("\"([^\"]+)\"")
	var out := ""
	var at := 0
	for match in _quoted.search_all(text):
		var data := find(match.get_string(1))
		if data == null:
			continue
		out += text.substr(at, match.get_start() - at)
		out += "[url=condition:%s][color=#%s]%s[/color][/url]" % [data.condition_name,
				data.text_color.to_html(false), match.get_string()]
		at = match.get_end()
	return out + text.substr(at)

## Every condition the text names in quotes, each once
static func named_in(text: String) -> Array[ConditionData]:
	var found: Array[ConditionData] = []
	if _quoted == null:
		_quoted = RegEx.create_from_string("\"([^\"]+)\"")
	for match in _quoted.search_all(text):
		var data := find(match.get_string(1))
		if data != null and not found.has(data):
			found.append(data)
	return found

## The condition with that name, null if there is none
static func find(condition_name: String) -> ConditionData:
	if not _loaded:
		_load()
	return _by_name.get(condition_name)

static func _load() -> void:
	_loaded = true
	var dir := DirAccess.open(FOLDER)
	if dir == null:
		push_warning("ConditionText: cannot open " + FOLDER)
		return
	for entry in dir.get_files():
		entry = entry.trim_suffix(".remap")
		if entry.get_extension() != "tres":
			continue
		var data := load(FOLDER.path_join(entry)) as ConditionData
		if data == null or data.condition_name.is_empty():
			continue
		if _by_name.has(data.condition_name):
			push_warning("ConditionText: two conditions are called %s" % data.condition_name)
			continue
		_by_name[data.condition_name] = data
