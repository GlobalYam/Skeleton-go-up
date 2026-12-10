class_name SpeechLines
extends Resource

## What a character can say, one list per trigger. Edit the lists in the inspector (one line per
## entry; a line break in a line shows as one). Used by a SpeechComponent; see docs/dialogue.md

## When the player arrives in the hub
@export_multiline var greetings: Array[String] = []
## When the player interacts with the character (the ring keeper's tips)
@export_multiline var on_interact: Array[String] = []
## With the taunt/invite animations, now and then while the player stays
@export_multiline var taunts: Array[String] = []
## When the character's shop is closed (with the wave)
@export_multiline var goodbyes: Array[String] = []
## Said in this order, each with a taunt animation, after the player starts the game from the main
## menu (not after a run): the first when the player gets control in the hub (in place of the
## arrival greeting), inviting them over; each next one when they talk to the character. Until the
## last is said, the character says nothing else (no tips, taunt lines or goodbyes)
@export_multiline var intro: Array[String] = []
## Lines of a list are said in a shuffled order and none twice before all have been said. Off:
## any line at random each time
@export var no_repeats := true

## The list for a trigger: &"greeting", &"interact", &"taunt", &"goodbye" or &"intro"
func lines_for(trigger: StringName) -> Array[String]:
	match trigger:
		&"greeting": return greetings
		&"interact": return on_interact
		&"taunt": return taunts
		&"goodbye": return goodbyes
		&"intro": return intro
	push_warning("SpeechLines: no list for trigger %s" % trigger)
	return []
