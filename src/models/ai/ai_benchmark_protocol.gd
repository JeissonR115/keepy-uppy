class_name AIBenchmarkProtocol
extends RefCounted

const SCHEMA_VERSION := 1
const SEED_MANIFEST_VERSION := 1
const PROFILE_ORDER := ["defensive", "aggressive", "balanced", "variable"]
const DEVELOPMENT_SEED_START := 10000
const HELD_OUT_SEED_START := 90000
const SEEDS_PER_SPLIT := 64
const DEFAULT_SEEDS_PER_CELL := 30
const MIN_COMPLETE_SEED_BLOCKS := 30
const MIN_OPENING_SERVER_SHARE := 0.25
const MAX_MATCHES := 4096
const MAX_EVENTS_PER_MATCH := 4096
const MAX_REPORT_BYTES := 32 * 1024 * 1024
const DEFAULT_TARGET_SCORE := 5
const DEFAULT_SETS_TO_WIN := 3
const DEFAULT_ARENA_CATALOG := preload("res://src/resources/arena_catalog.tres")


static func registered_arena_ids(catalog: ArenaCatalog) -> Array[String]:
	var result: Array[String] = []
	if catalog == null:
		return result
	for arena: ArenaData in catalog.get_valid_arenas():
		result.append(arena.id)
	return result


static func seed_pool(split: String) -> Array[int]:
	var first_seed := -1
	match split:
		"development":
			first_seed = DEVELOPMENT_SEED_START
		"held_out":
			first_seed = HELD_OUT_SEED_START
		_:
			return []
	var result: Array[int] = []
	for offset in range(SEEDS_PER_SPLIT):
		result.append(first_seed + offset)
	return result


static func is_seed_allowed(seed: int, split: String) -> bool:
	return seed_pool(split).has(seed)


static func build_plan(
	split: String,
	seeds_per_cell: int,
	arena_ids: Array[String],
	target_score: int = DEFAULT_TARGET_SCORE,
	sets_to_win: int = DEFAULT_SETS_TO_WIN
) -> Dictionary:
	var pool := seed_pool(split)
	if pool.is_empty():
		return _invalid("Unsupported benchmark seed split.")
	if seeds_per_cell < 1 or seeds_per_cell > pool.size():
		return _invalid("Seed count must be between 1 and the selected split pool size.")
	if arena_ids.is_empty():
		return _invalid("Benchmark requires at least one registered arena.")
	if (
		target_score < 1
		or target_score > 99
		or sets_to_win < 1
		or sets_to_win > 99
	):
		return _invalid("Benchmark match format is outside the supported game settings.")

	var seen_arenas: Dictionary = {}
	var registered_ids := registered_arena_ids(DEFAULT_ARENA_CATALOG)
	for arena_id: String in arena_ids:
		if (
			arena_id.is_empty()
			or arena_id.length() > 64
			or seen_arenas.has(arena_id)
			or not registered_ids.has(arena_id)
		):
			return _invalid("Benchmark arena IDs must be registered, bounded, and unique.")
		seen_arenas[arena_id] = true

	var seeds: Array[int] = []
	for index in range(seeds_per_cell):
		seeds.append(pool[index])
	var cells: Array[Dictionary] = []
	for seed in seeds:
		for arena_id: String in arena_ids:
			for player_1_profile: String in PROFILE_ORDER:
				for player_2_profile: String in PROFILE_ORDER:
					cells.append({
						"seed": seed,
						"arena_id": arena_id,
						"player_1_profile": player_1_profile,
						"player_2_profile": player_2_profile,
						"target_score": target_score,
						"sets_to_win": sets_to_win,
					})
	if cells.size() > MAX_MATCHES:
		return _invalid("Benchmark plan exceeds its configured match-count bound.")

	return {
		"ok": true,
		"schema_version": SCHEMA_VERSION,
		"seed_manifest_version": SEED_MANIFEST_VERSION,
		"split": split,
		"seeds_per_cell": seeds_per_cell,
		"seeds": seeds,
		"profile_order": PROFILE_ORDER.duplicate(),
		"arena_ids": arena_ids.duplicate(),
		"target_score": target_score,
		"sets_to_win": sets_to_win,
		"smoke_only": (
			target_score != DEFAULT_TARGET_SCORE
			or sets_to_win != DEFAULT_SETS_TO_WIN
		),
		"cells": cells,
	}


static func validate_plan(plan: Dictionary) -> bool:
	if (
		plan.get("ok") != true
		or int(plan.get("schema_version", -1)) != SCHEMA_VERSION
		or int(plan.get("seed_manifest_version", -1)) != SEED_MANIFEST_VERSION
	):
		return false
	var split := String(plan.get("split", ""))
	var seeds_per_cell := int(plan.get("seeds_per_cell", 0))
	var arenas: Variant = plan.get("arena_ids")
	var seeds: Variant = plan.get("seeds")
	var cells: Variant = plan.get("cells")
	if (
		seed_pool(split).is_empty()
		or seeds_per_cell < 1
		or seeds_per_cell > SEEDS_PER_SPLIT
		or typeof(arenas) != TYPE_ARRAY
		or arenas.is_empty()
		or typeof(seeds) != TYPE_ARRAY
		or seeds.size() != seeds_per_cell
		or typeof(cells) != TYPE_ARRAY
		or cells.size() != seeds_per_cell * arenas.size() * PROFILE_ORDER.size() * PROFILE_ORDER.size()
		or int(plan.get("target_score", 0)) < 1
		or int(plan.get("target_score", 100)) > 99
		or int(plan.get("sets_to_win", 0)) < 1
		or int(plan.get("sets_to_win", 100)) > 99
		or bool(plan.get("smoke_only", true))
			!= (
				int(plan.get("target_score", -1)) != DEFAULT_TARGET_SCORE
				or int(plan.get("sets_to_win", -1)) != DEFAULT_SETS_TO_WIN
			)
	):
		return false
	var registered_ids := registered_arena_ids(DEFAULT_ARENA_CATALOG)
	for arena_id: Variant in arenas:
		if typeof(arena_id) != TYPE_STRING or not registered_ids.has(arena_id):
			return false
	var expected_pool := seed_pool(split)
	for index in range(seeds.size()):
		if seeds[index] != expected_pool[index]:
			return false
	var seen_cells: Dictionary = {}
	for cell: Variant in cells:
		if (
			typeof(cell) != TYPE_DICTIONARY
			or not _valid_cell(cell, split, seeds, arenas, plan)
		):
			return false
		var key := cell_key(cell)
		if seen_cells.has(key):
			return false
		seen_cells[key] = true
	return seen_cells.size() == cells.size()


static func cell_key(cell: Dictionary) -> String:
	return "%s|%s|%s|%d" % [
		String(cell.get("arena_id", "")),
		String(cell.get("player_1_profile", "")),
		String(cell.get("player_2_profile", "")),
		int(cell.get("seed", -1)),
	]


static func _valid_cell(
	cell: Dictionary,
	split: String,
	seeds: Array,
	arenas: Array,
	plan: Dictionary
) -> bool:
	return (
		cell.has("seed")
		and seeds.has(cell["seed"])
		and cell.get("split", split) == split
		and arenas.has(cell.get("arena_id"))
		and PROFILE_ORDER.has(cell.get("player_1_profile"))
		and PROFILE_ORDER.has(cell.get("player_2_profile"))
		and int(cell.get("target_score", -1)) == int(plan.get("target_score", -2))
		and int(cell.get("sets_to_win", -1)) == int(plan.get("sets_to_win", -2))
	)


static func _invalid(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
