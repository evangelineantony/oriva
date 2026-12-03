# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_04/depth_sensitivity_config.gd
# Description: Configuration & Trial Management for Module 04: Depth Sensitivity
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Targets)
# ==============================================================================
class_name DepthSensitivityConfig
extends RefCounted

# Visual Dimensions & Standards
const BASE_TARGET_DIAMETER := 88.0
const BASE_TARGET_RADIUS := BASE_TARGET_DIAMETER / 2.0

# Accent Colors
const COLOR_STANDARD := Color(0.0, 0.898, 1.0, 1.0)       # Electric Cyan #00E5FF
const COLOR_CORRECT := Color(0.224, 1.0, 0.533, 1.0)       # Neon Green #39FF88
const COLOR_INCORRECT := Color(1.0, 0.235, 0.675, 1.0)     # Neon Pink/Red #FF3CAC

# Playable Arena Bounds
const SAFE_ARENA_WIDTH := 1920.0
const SAFE_ARENA_HEIGHT := 960.0


static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "3 comparison targets with prominent depth-cue disparity (+24%).",
				"target_count": 3,
				"disparity_pct": 24.0, # +24% relative optic scale
				"trials_count": 6,
				"stimulus_duration": 2.2,
				"response_window": 2.5,
				"inter_trial_interval": 0.6
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "4 comparison targets with moderate depth-cue disparity (+12%).",
				"target_count": 4,
				"disparity_pct": 12.0, # +12% relative optic scale
				"trials_count": 8,
				"stimulus_duration": 1.6,
				"response_window": 1.8,
				"inter_trial_interval": 0.5
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "4 comparison targets with fine sensory threshold depth disparity (+6%).",
				"target_count": 4,
				"disparity_pct": 6.0, # +6% sensory threshold disparity
				"trials_count": 10,
				"stimulus_duration": 1.1,
				"response_window": 1.3,
				"inter_trial_interval": 0.4
			}
		_:
			return get_level_data(1)


## Generates trial specification dictionary with calibrated target coordinates and disparity offset
static func get_trial_spec(
	level: int,
	trial_idx: int,
	arena_size: Vector2,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var count: int = lvl_data["target_count"]
	var disparity_pct: float = lvl_data["disparity_pct"]

	var safe_w: float = minf(arena_size.x, SAFE_ARENA_WIDTH)
	var safe_h: float = minf(arena_size.y, SAFE_ARENA_HEIGHT)

	# Randomly pick which target index has the depth disparity offset
	var odd_target_index: int = rng.randi_range(0, count - 1)

	# Calculate horizontal positioning centered in arena
	var center_y := safe_h * 0.5
	var horizontal_span := safe_w * 0.75
	var start_x := (safe_w - horizontal_span) * 0.5
	var step_x := horizontal_span / float(count - 1) if count > 1 else 0.0

	var targets_spec: Array[Dictionary] = []
	for i in range(count):
		var is_odd: bool = (i == odd_target_index)
		var scale_multiplier: float = (1.0 + (disparity_pct / 100.0)) if is_odd else 1.0
		var diameter: float = BASE_TARGET_DIAMETER * scale_multiplier
		var center_pos := Vector2(start_x + (float(i) * step_x), center_y)

		targets_spec.append({
			"index": i,
			"is_odd_target": is_odd,
			"center_position": center_pos,
			"diameter": diameter,
			"scale_multiplier": scale_multiplier
		})

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"target_count": count,
		"disparity_pct": disparity_pct,
		"odd_target_index": odd_target_index,
		"targets": targets_spec,
		"stimulus_duration": lvl_data["stimulus_duration"],
		"response_window": lvl_data["response_window"],
		"inter_trial_interval": lvl_data["inter_trial_interval"]
	}

