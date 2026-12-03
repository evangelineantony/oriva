# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_02/near_far_level_config.gd
# Description: Configurable Level & Trial Configuration for Module 02: Near-Far Quickness
# Standard: ORYVA Global Gameplay Design Standard (Pure Black, Neon Target Palette)
# ==============================================================================
class_name NearFarLevelConfig
extends RefCounted

const CONDITION_NEAR := "NEAR"
const CONDITION_FAR := "FAR"

# Calibrated visual dimensions (subtended visual angle differences on 2D display)
const NEAR_TARGET_SIZE := Vector2(170.0, 170.0)
const FAR_TARGET_SIZE := Vector2(68.0, 68.0)

# Colors adhering to AppConstants neon palette
const COLOR_NEAR := Color(0.0, 0.941, 1.0, 1.0)       # Electric Neon Cyan #00F0FF
const COLOR_FAR := Color(0.161, 0.475, 1.0, 1.0)       # Electric Blue #2979FF
const COLOR_FIXATION := Color(0.4, 0.45, 0.52, 0.6)   # Subtle fixation marker

# Calibrated presentation positions (normalized 0.0 to 1.0 relative to arena rect)
const ARENA_POSITIONS := [
	Vector2(0.25, 0.45), # Left
	Vector2(0.75, 0.45), # Right
	Vector2(0.50, 0.32), # Upper Center
	Vector2(0.50, 0.64), # Lower Center
	Vector2(0.35, 0.55), # Mid Left
	Vector2(0.65, 0.55), # Mid Right
	Vector2(0.50, 0.48), # Direct Center
	Vector2(0.28, 0.32), # Upper Left
	Vector2(0.72, 0.32), # Upper Right
	Vector2(0.50, 0.50)  # Center
]


## Returns the configuration dictionary for a given level (1, 2, or 3)
static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Alternating Near/Far sequence. Comfortable response window.",
				"total_trials": 6,
				"stimulus_duration": 1.8,
				"response_window": 2.2,
				"inter_trial_interval": 0.6,
				"sequence": [
					CONDITION_NEAR, CONDITION_FAR,
					CONDITION_NEAR, CONDITION_FAR,
					CONDITION_NEAR, CONDITION_FAR
				],
				"positions": [
					ARENA_POSITIONS[0], ARENA_POSITIONS[1],
					ARENA_POSITIONS[2], ARENA_POSITIONS[3],
					ARENA_POSITIONS[4], ARENA_POSITIONS[5]
				]
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Frequent shifts between Near and Far. Tighter response timing.",
				"total_trials": 8,
				"stimulus_duration": 1.2,
				"response_window": 1.5,
				"inter_trial_interval": 0.5,
				"sequence": [
					CONDITION_NEAR, CONDITION_FAR, CONDITION_FAR, CONDITION_NEAR,
					CONDITION_FAR, CONDITION_NEAR, CONDITION_NEAR, CONDITION_FAR
				],
				"positions": [
					ARENA_POSITIONS[6], ARENA_POSITIONS[0], ARENA_POSITIONS[7], ARENA_POSITIONS[1],
					ARENA_POSITIONS[8], ARENA_POSITIONS[4], ARENA_POSITIONS[5], ARENA_POSITIONS[3]
				]
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Rapid unpredictable shifts. Demanding response windows.",
				"total_trials": 10,
				"stimulus_duration": 0.8,
				"response_window": 1.0,
				"inter_trial_interval": 0.4,
				"sequence": [
					CONDITION_FAR, CONDITION_NEAR, CONDITION_NEAR, CONDITION_FAR, CONDITION_NEAR,
					CONDITION_FAR, CONDITION_FAR, CONDITION_NEAR, CONDITION_FAR, CONDITION_NEAR
				],
				"positions": [
					ARENA_POSITIONS[1], ARENA_POSITIONS[7], ARENA_POSITIONS[0], ARENA_POSITIONS[8],
					ARENA_POSITIONS[3], ARENA_POSITIONS[2], ARENA_POSITIONS[5], ARENA_POSITIONS[4],
					ARENA_POSITIONS[6], ARENA_POSITIONS[9]
				]
			}
		_:
			return get_level_data(1)


## Generates trial specification dictionary for a given level and trial index
static func get_trial_spec(level: int, trial_idx: int, prev_condition: String = "") -> Dictionary:
	var lvl_cfg := get_level_data(level)
	var seq: Array = lvl_cfg["sequence"]
	var positions: Array = lvl_cfg["positions"]

	var condition: String = seq[trial_idx % seq.size()]
	var norm_pos: Vector2 = positions[trial_idx % positions.size()]
	var is_shift: bool = (prev_condition != "" and prev_condition != condition)

	var target_size: Vector2 = NEAR_TARGET_SIZE if condition == CONDITION_NEAR else FAR_TARGET_SIZE
	var target_color: Color = COLOR_NEAR if condition == CONDITION_NEAR else COLOR_FAR

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_cfg["total_trials"],
		"condition": condition,
		"is_shift": is_shift,
		"prev_condition": prev_condition,
		"normalized_position": norm_pos,
		"target_size": target_size,
		"target_color": target_color,
		"stimulus_duration": lvl_cfg["stimulus_duration"],
		"response_window": lvl_cfg["response_window"],
		"inter_trial_interval": lvl_cfg["inter_trial_interval"]
	}

