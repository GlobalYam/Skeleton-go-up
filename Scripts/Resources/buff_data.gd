class_name BuffData
extends Resource

## A temporary buff: strategies a character holds for duration seconds. Anything a normal strategy
## does works here, stat strategies and attack strategies alike; only the source is a timer.
## Every application is its own stack, so the same buff applied three times counts three times.
## Applied with Character.apply_buff(), run by BuffComponent

## Seconds each application lasts
@export var duration: float = 5.0
## Held while the buff lasts
@export var strategies: Array[Strategy] = []
