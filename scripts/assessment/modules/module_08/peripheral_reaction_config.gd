# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_08/peripheral_reaction_config.gd
# Description: Configuration & Trial Management for Module 08: Peripheral Reaction
# Standard: ORIVA 60:30:10 Nugent Cream (#F1E5CE), Juniper Velvet (#35483D), Sriracha Red (#D94B35)
# Note: Prototype assessment measuring manual reaction time to peripheral stimuli;
#       does not verify physiological eye fixation without dedicated eye-tracking hardware.
# ==============================================================================
class_name PeripheralReactionConfig
extends RefCounted

# Visual Palette (ORIVA 60:30:10)
const COLOR_BG := Color(0.945098, 0.898039, 0.807843, 1.0)       # Nugent Cream #F1E5CE
const COLOR_STIMULUS := Color(0.85098, 0.294118, 0.207843, 1.0)  # Sriracha Red #D94B35
const COLOR_HIT := Color(0.207843, 0.282353, 0.239216, 1.0)       # Juniper Velvet #35483D
const COLOR_PREMATURE := Color(0.85098, 0.294118, 0.207843, 1.0) # Sriracha Red #D94B35
const COLOR_TIMEOUT := Color(0.85098, 0.294118, 0.207843, 1.0)   # Sriracha Red #D94B35
const COLOR_RETICLE := Color(0.141176, 0.196078, 0.164706, 0.85) # Deep Juniper Reticle

# Arena Placement Margins (Local to ArenaArea, 1920x968)
const ARENA_X_MIN := 40.0
const ARENA_X_MAX := 1880.0
const ARENA_Y_MIN := 30.0
const ARENA_Y_MAX := 890.0

# Radial Sector Definitions (angles relative to center)
const SECTORS := {
	"left": {"label": "Left", "min_angle": 160.0, "max_angle": 200.0},
	"right": {"label": "Right", "min_angle": -20.0, "max_angle": 20.0},
	"upper_left": {"label": "Upper-Left", "min_angle": 205.0, "max_angle": 245.0},
	"upper_right": {"label": "Upper-Right", "min_angle": 295.0, "max_angle": 335.0},
	"lower_left": {"label": "Lower-Left", "min_angle": 115.0, "max_angle": 155.0},
	"lower_right": {"label": "Lower-Right", "min_angle": 25.0, "max_angle": 65.0},
	"top": {"label": "Top", "min_angle": 250.0, "max_angle": 290.0},
	"bottom": {"label": "Bottom", "min_angle": 70.0, "max_angle": 110.0}
}


static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Moderately peripheral targets (120px) with generous 2.5s response window. Keep eyes centered on the reticle and tap targets in your side vision.",
				"target_diameter": 120.0,
				"min_eccentricity": 280.0,
				"max_eccentricity": 460.0,
				"min_delay": 1.5,
				"max_delay": 3.0,
				"response_window": 2.5,
				"trials_count": 6,
				"sectors": ["left", "right", "upper_left", "upper_right", "lower_left", "lower_right"]
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Targets appear farther from center (90px) across all 8 peripheral sectors with 1.45s window. Demands wider visual field surveillance.",
				"target_diameter": 90.0,
				"min_eccentricity": 420.0,
				"max_eccentricity": 680.0,
				"min_delay": 1.35,
				"max_delay": 3.3,
				"response_window": 1.45,
				"trials_count": 8,
				"sectors": ["left", "right", "upper_left", "upper_right", "lower_left", "lower_right", "top", "bottom"]
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Extreme peripheral reach (64px) with high-speed 0.95s response window. Rapid detection across full field span required.",
				"target_diameter": 64.0,
				"min_eccentricity": 520.0,
				"max_eccentricity": 860.0,
				"min_delay": 1.1,
				"max_delay": 3.6,
				"response_window": 0.95,
				"trials_count": 10,
				"sectors": ["left", "right", "upper_left", "upper_right", "lower_left", "lower_right", "top", "bottom"]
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

	var arena_center := arena_size * 0.5

	# Select sector cyclically or randomly
	var sector_list: Array = lvl_data["sectors"]
	var sector_key: String = sector_list[trial_idx % sector_list.size()]
	var sector_info: Dictionary = SECTORS.get(sector_key, SECTORS["right"])

	var min_deg: float = sector_info["min_angle"]
	var max_deg: float = sector_info["max_angle"]
	var angle_deg: float = rng.randf_range(min_deg, max_deg)
	var angle_rad: float = deg_to_rad(angle_deg)

	var dist: float = rng.randf_range(lvl_data["min_eccentricity"], lvl_data["max_eccentricity"])

	# Calculate preliminary center
	var offset := Vector2(cos(angle_rad), sin(angle_rad)) * dist
	var raw_center := arena_center + offset

	# Clamp to strictly visible safe arena bounds
	var min_x: float = ARENA_X_MIN + radius
	var max_x: float = minf(ARENA_X_MAX, arena_size.x - ARENA_X_MIN) - radius
	var min_y: float = ARENA_Y_MIN + radius
	var max_y: float = minf(ARENA_Y_MAX, arena_size.y - 90.0) - radius

	var target_center := Vector2(
		clampf(raw_center.x, min_x, max_x),
		clampf(raw_center.y, min_y, max_y)
	)

	# Calculate actual eccentricity from center
	var actual_eccentricity: float = target_center.distance_to(arena_center)

	# Random pre-stimulus waiting delay
	var delay: float = rng.randf_range(lvl_data["min_delay"], lvl_data["max_delay"])

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"sector_key": sector_key,
		"sector_label": sector_info["label"],
		"target_diameter": diameter,
		"target_center": target_center,
		"target_position": target_center - Vector2(radius, radius),
		"eccentricity_px": actual_eccentricity,
		"delay_seconds": delay,
		"response_window": lvl_data["response_window"],
		"stimulus_color": COLOR_STIMULUS
	}

