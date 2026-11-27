@abstract
class_name PlayerInputSource
extends RefCounted


@abstract
func configure(player_prefix: String) -> bool


@abstract
func get_axis(negative_action: String, positive_action: String) -> float


@abstract
func is_just_pressed(action_suffix: String) -> bool


@abstract
func is_pressed(action_suffix: String) -> bool


@abstract
func is_just_released(action_suffix: String) -> bool


@abstract
func reset() -> void
