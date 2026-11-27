class_name PlayerInputCommand
extends RefCounted

var horizontal: float = 0.0
var vertical: float = 0.0
var held_actions: PackedStringArray = PackedStringArray()
var just_pressed_actions: PackedStringArray = PackedStringArray()
var just_released_actions: PackedStringArray = PackedStringArray()


func to_dictionary() -> Dictionary:
	return {
		"horizontal": horizontal,
		"vertical": vertical,
		"held_actions": Array(held_actions),
		"just_pressed_actions": Array(just_pressed_actions),
		"just_released_actions": Array(just_released_actions),
	}
