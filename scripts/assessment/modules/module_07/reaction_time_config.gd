# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_07/reaction_time_config.gd
# Description: Configuration & Trial Management for Module 07: Reaction Time
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Reticles)
# ==============================================================================
class_name ReactionTimeConfig
extends RefCounted

# Visual Palette
const COLOR_BG := Color(0.0, 0.0, 0.0, 1.0)                    # Pure Black #000000
const COLOR_STIMULUS := Color(0.0, 0.898, 1.0, 1.0)             # Electric Cyan #00E5FF
const COLOR_HIT := Color(0.224, 1.0, 0.533, 1.0)               # Neon Green #39FF88
const COLOR_PREMATURE := Color(1.0, 0.235, 0.675, 1.0)         # Neon Pink #FF3CAC
const COLOR_TIMEOUT := Color(0.9, 0.35, 0.35, 1.0)             # Soft Alert Red
const COLOR_RETICLE := Color(0.35, 0.45, 0.6, 0.6)             # Fixation Reticle

# Arena Placement Margins (Local to ArenaArea, 1920x968)
const ARENA_X_MIN := 60.0
const ARENA_X_MAX := 1860.0
const ARENA_Y_MIN := 40.0
const ARENA_Y_MAX := 880.0

static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Large stimulus target (140px) with generous 2.5s response window. Maintain central focus and tap immediately upon presentation.",
				"target_diameter": 140.0,
				"min_delay": 1.5,
				"max_delay": 3.0,
				"response_window": 2.5,
				"trials_count": 5
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Medium stimulus target (100px) with 1.8s response window. Randomized pre-stimulus intervals demand constant visual vigilance.",
				"target_diameter": 100.0,
				"min_delay": 1.5,
				"max_delay": 3.2,
				"response_window": 1.8,
				"trials_count": 7
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Compact high-precision target (70px) with high-speed 1.2s response window. Maximum alertness and rapid motor execution required.",
				"target_diameter": 70.0,
				"min_delay": 1.2,
				"max_delay": 3.5,
				"response_window": 1.2,
				"trials_count": 9
			}
		_:
			return get_level_data(1)


static func get_trial_spec(
	level: int,
	trial_idx: int,
	rng: RandomNumberGenerator = null,
	arena_size: Vector2 = Vector2(1920, 968)
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var diameter: float = lvl_data["target_diameter"]
	var radius: float = diameter / 2.0

	var min_x: float = ARENA_X_MIN + radius
	var max_x: float = minf(ARENA_X_MAX, arena_size.x - ARENA_X_MIN) - radius
	var min_y: float = ARENA_Y_MIN + radius
	var max_y: float = minf(ARENA_Y_MAX, arena_size.y - 90.0) - radius

	# Random target center clamped inside arena boundaries
	var target_center := Vector2(
		rng.randf_range(min_x, max_x),
		rng.randf_range(min_y, max_y)
	)

	# Random pre-stimulus waiting delay
	var delay: float = rng.randf_range(lvl_data["min_delay"], lvl_data["max_delay"])

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"target_diameter": diameter,
		"target_center": target_center,
		"target_position": target_center - Vector2(radius, radius),
		"delay_seconds": delay,
		"response_window": lvl_data["response_window"],
		"stimulus_color": COLOR_STIMULUS
	}

