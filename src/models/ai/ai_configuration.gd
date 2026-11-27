class_name AIConfiguration
extends Resource

enum Difficulty { EASY, NORMAL, HARD, EXPERT }
enum PlayStyle { DEFENSIVE, BALANCED, AGGRESSIVE, ADAPTIVE }

const ADAPTIVE_MINIMUM_SAMPLES := 8

@export var difficulty: Difficulty = Difficulty.NORMAL
@export var play_style: PlayStyle = PlayStyle.BALANCED


func target_time_cost() -> float:
	match difficulty:
		Difficulty.EASY:
			return 12.0
		Difficulty.NORMAL:
			return 8.0
		Difficulty.HARD:
			return 5.0
		Difficulty.EXPERT:
			return 2.0
	return 8.0


func resource_action_cost(
	opponent_estimate: AIOpponentEstimate = null
) -> float:
	var cost := 12.0
	match difficulty:
		Difficulty.EASY:
			cost = 12.0
		Difficulty.NORMAL:
			cost = 8.0
		Difficulty.HARD:
			cost = 5.0
		Difficulty.EXPERT:
			cost = 2.0
	match play_style:
		PlayStyle.DEFENSIVE:
			cost += 4.0
		PlayStyle.AGGRESSIVE:
			cost -= 3.0
		PlayStyle.ADAPTIVE:
			if _has_adaptive_history(opponent_estimate):
				cost -= maxf(opponent_estimate.jump_rate, opponent_estimate.dash_rate) * 4.0
	return maxf(cost, 0.0)


func return_descent_bonus() -> float:
	var bonus := 5.0
	match difficulty:
		Difficulty.EASY:
			bonus = 2.0
		Difficulty.NORMAL:
			bonus = 5.0
		Difficulty.HARD:
			bonus = 8.0
		Difficulty.EXPERT:
			bonus = 10.0
	match play_style:
		PlayStyle.DEFENSIVE:
			bonus -= 5.0
		PlayStyle.AGGRESSIVE:
			bonus += 10.0
	return maxf(bonus, 0.0)


func adaptive_return_bonus(opponent_estimate: AIOpponentEstimate = null) -> float:
	if not _has_adaptive_history(opponent_estimate):
		return 0.0
	return clampf(
		(
			opponent_estimate.movement_idle_rate
			- opponent_estimate.balloon_response_rate
		) * 12.0
		+ (
			opponent_estimate.position_center_rate
			- maxf(
				opponent_estimate.position_left_rate,
				opponent_estimate.position_right_rate
			)
		) * 4.0,
		-10.0,
		12.0
	)


func recovery_bonus(opponent_estimate: AIOpponentEstimate = null) -> float:
	if play_style == PlayStyle.DEFENSIVE:
		return 10.0
	if play_style == PlayStyle.ADAPTIVE and _has_adaptive_history(opponent_estimate):
		return maxf(opponent_estimate.balloon_response_rate, 0.0) * 6.0
	return 0.0


func navigation_hazard_cost(opponent_estimate: AIOpponentEstimate = null) -> float:
	match play_style:
		PlayStyle.DEFENSIVE:
			return 1.5
		PlayStyle.AGGRESSIVE:
			return 0.35
		PlayStyle.ADAPTIVE:
			if _has_adaptive_history(opponent_estimate):
				return clampf(1.0 + opponent_estimate.balloon_response_rate * 0.5, 0.5, 1.5)
	return 0.9


func route_anticipation_weight(opponent_estimate: AIOpponentEstimate = null) -> float:
	match play_style:
		PlayStyle.DEFENSIVE:
			return 1.25
		PlayStyle.AGGRESSIVE:
			return 0.7
		PlayStyle.ADAPTIVE:
			if _has_adaptive_history(opponent_estimate):
				return clampf(1.0 - opponent_estimate.balloon_response_rate * 0.25, 0.7, 1.25)
	return 1.0


func _has_adaptive_history(opponent_estimate: AIOpponentEstimate) -> bool:
	return (
		play_style == PlayStyle.ADAPTIVE
		and opponent_estimate != null
		and opponent_estimate.sample_count >= ADAPTIVE_MINIMUM_SAMPLES
	)
