# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_03/target_capture_config.gd
# Description: Configuration & Trial Specification for Module 03: Target Capture
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Neon Target Palette)
# ==============================================================================
class_name TargetCaptureConfig
extends RefCounted

# Accent Colors
const COLOR_CYAN := Color(0.0, 0.898, 1.0, 1.0)    # #00E5FF
const COLOR_BLUE := Color(0.157, 0.482, 1.0, 1.0)   # #287BFF
const COLOR_VIOLET := Color(0.659, 0.333, 0.969, 1.0) # #A855F7
const COLOR_GREEN := Color(0.224, 1.0, 0.533, 1.0)  # #39FF88 (Confirmation feedback)
const COLOR_RED := Color(1.0, 0.235, 0.675, 1.0)    # #FF3CAC (Miss/Off-target feedback)

# Touch Screen Safety Margin
const MARGIN_X := 100.0
const MARGIN_Y := 80.0


static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Large targets with comfortable response window for task familiarisation.",
				"trials_count": 6,
				"target_diameter": 110.0,
				"target_color": COLOR_CYAN,
				"stimulus_duration": 2.0,
				"response_window": 2.4,
				"inter_trial_interval": 0.6
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Moderately smaller targets with tighter presentation timing.",
				"trials_count": 8,
				"target_diameter": 76.0,
				"target_color": COLOR_BLUE,
				"stimulus_duration": 1.4,
				"response_window": 1.6,
				"inter_trial_interval": 0.5
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Small rapid targets requiring high-speed visual acquisition.",
				"trials_count": 10,
				"target_diameter": 52.0,
				"target_color": COLOR_VIOLET,
				"stimulus_duration": 0.9,
				"response_window": 1.1,
				"inter_trial_interval": 0.4
			}
		_:
			return get_level_data(1)


## Generates a valid random coordinate within the playable arena ensuring the target is fully visible
static func generate_random_position(
	arena_size: Vector2,
	target_diameter: float,
	rng: RandomNumberGenerator = null
) -> Vector2:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var safe_w: float = minf(arena_size.x, 1920.0)
	var safe_h: float = minf(arena_size.y, 960.0)

	var radius := target_diameter / 2.0
	var min_x := MARGIN_X + radius
	var max_x := maxf(min_x + 50.0, safe_w - MARGIN_X - radius)
	var min_y := MARGIN_Y + radius
	var max_y := maxf(min_y + 50.0, safe_h - MARGIN_Y - radius)

	return Vector2(
		rng.randf_range(min_x, max_x),
		rng.randf_range(min_y, max_y)
	)


## Returns full specification for a single trial
static func get_trial_spec(
	level: int,
	trial_idx: int,
	arena_size: Vector2,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var lvl_data := get_level_data(level)
	var diameter: float = lvl_data["target_diameter"]
	var pos := generate_random_position(arena_size, diameter, rng)

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"target_diameter": diameter,
		"target_color": lvl_data["target_color"],
		"target_center_pos": pos,
		"stimulus_duration": lvl_data["stimulus_duration"],
		"response_window": lvl_data["response_window"],
		"inter_trial_interval": lvl_data["inter_trial_interval"]
	}
