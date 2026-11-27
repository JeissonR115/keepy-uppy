class_name AIReferenceOpponent
extends RefCounted

enum Profile { DEFENSIVE, AGGRESSIVE, BALANCED, VARIABLE }

const PROFILE_NAMES := ["defensive", "aggressive", "balanced", "variable"]
const VARIABLE_STYLES := ["defensive", "balanced", "aggressive"]

var profile_name: String:
	get:
		return PROFILE_NAMES[_profile]
var active_profile_name: String:
	get:
		return _active_profile_name
var controlled_player_id: String:
	get:
		return _controlled_player_id

var _profile: Profile
var _active_profile_name: String
var _controlled_player_id: String
var _random := RandomNumberGenerator.new()


func configure(profile: String, player_id: String, episode_seed: int) -> bool:
	if not PROFILE_NAMES.has(profile):
		push_error("Reference opponent profile is unsupported: %s." % profile)
		return false
	if not [
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.PLAYER_TWO_PREFIX,
	].has(player_id):
		push_error("Reference opponent requires a stable player ID.")
		return false
	if episode_seed < 0 or episode_seed > AIEpisodeRecord.MAX_SAFE_SEED:
		push_error("Reference opponent seed is outside its supported exact-integer range.")
		return false
	match profile:
		"defensive":
			_profile = Profile.DEFENSIVE
		"aggressive":
			_profile = Profile.AGGRESSIVE
		"balanced":
			_profile = Profile.BALANCED
		"variable":
			_profile = Profile.VARIABLE
	_controlled_player_id = player_id
	_random.seed = episode_seed
	begin_round()
	return true


func begin_round() -> void:
	if _profile == Profile.VARIABLE:
		_active_profile_name = VARIABLE_STYLES[
			_random.randi_range(0, VARIABLE_STYLES.size() - 1)
		]
	else:
		_active_profile_name = PROFILE_NAMES[_profile]


func configuration() -> AIConfiguration:
	var result := AIConfiguration.new()
	result.difficulty = AIConfiguration.Difficulty.NORMAL
	match _active_profile_name:
		"defensive":
			result.play_style = AIConfiguration.PlayStyle.DEFENSIVE
		"aggressive":
			result.play_style = AIConfiguration.PlayStyle.AGGRESSIVE
		"balanced":
			result.play_style = AIConfiguration.PlayStyle.BALANCED
		_:
			push_error("Reference opponent selected an invalid active profile.")
	return result


func decide(
	observation: AIObservation,
	prediction: AITrajectoryPrediction
) -> AIDecision:
	if (
		observation == null
		or observation.controlled_player_id != _controlled_player_id
		or observation.match_state != "active"
	):
		push_error("Reference opponent received a stale or mismatched observation.")
		return null
	return AIUtilityEvaluator.evaluate(observation, prediction, configuration())
