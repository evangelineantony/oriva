# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_09/go_no_go_config.gd
# Description: Configuration & Trial Management for Module 09: Go / No-Go
# Standard: ORIVA 60:30:10 Nugent Cream (#F1E5CE), Juniper Velvet (#35483D), Sriracha Red (#D94B35)
# Note: Prototype assessment measuring visual response execution vs. motor inhibition.
#       Does not claim to reproduce proprietary clinical algorithms.
# ==============================================================================
class_name GoNoGoConfig
extends RefCounted

# Stimulus Types
const STIMULUS_GO := "GO"
const STIMULUS_NOGO := "NO_GO"

# Visual Palette (ORIVA 60:30:10)
const COLOR_BG := Color(0.945098, 0.898039, 0.807843, 1.0)       # Nugent Cream #F1E5CE
const COLOR_GO := Color(0.207843, 0.282353, 0.239216, 1.0)       # Juniper Velvet #35483D (GO)
const COLOR_NOGO := Color(0.85098, 0.294118, 0.207843, 1.0)      # Sriracha Red #D94B35 (NO-GO)
const COLOR_PREMATURE := Color(0.85098, 0.294118, 0.207843, 1.0) # Premature Tap Warning
const COLOR_TIMEOUT := Color(0.85098, 0.294118, 0.207843, 1.0)   # Alert Red
const COLOR_RETICLE := Color(0.141176, 0.196078, 0.164706, 0.85) # Deep Juniper Fixation Crosshair

# Usable Arena Bounds (Local to ArenaArea, 1920x968)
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
				"description": "Large targets (140px) with comfortable 2.5s window. Tap the Green GO stimulus immediately; do not tap the Pink NO-GO stimulus.",
				"target_diameter": 140.0,
				"response_window": 2.5,
				"min_delay": 1.5,
				"max_delay": 2.8,
				"trials_count": 8,
				"go_count": 6,
				"nogo_count": 2,
				"jitter_radius": 80.0
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Standard targets (100px) with 1.35s response window. Rapid stimulus sequences demand sustained motor response inhibition.",
				"target_diameter": 100.0,
				"response_window": 1.35,
				"min_delay": 1.3,
				"max_delay": 3.1,
				"trials_count": 12,
				"go_count": 9,
				"nogo_count": 3,
				"jitter_radius": 210.0
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Compact targets (70px) with high-speed 0.92s response window. High visual load testing reaction speed and impulse suppression.",
				"target_diameter": 70.0,
				"response_window": 0.92,
				"min_delay": 1.05,
				"max_delay": 3.3,
				"trials_count": 16,
				"go_count": 12,
				"nogo_count": 4,
				"jitter_radius": 300.0
			}
		_:
			return get_level_data(1)


## Generates a randomized but balanced array of stimulus types for a given level
static func generate_level_sequence(level: int, rng: RandomNumberGenerator = null) -> Array[String]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var go_cnt: int = lvl_data["go_count"]
	var nogo_cnt: int = lvl_data["nogo_count"]

	var sequence: Array[String] = []
	for i in range(go_cnt):
		sequence.append(STIMULUS_GO)
	for i in range(nogo_cnt):
		sequence.append(STIMULUS_NOGO)

	# Shuffle
	for i in range(sequence.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = sequence[i]
		sequence[i] = sequence[j]
		sequence[j] = tmp

	# Guarantee first trial is GO to establish prepotent motor tendency
	if sequence.size() > 0 and sequence[0] != STIMULUS_GO:
		for i in range(1, sequence.size()):
			if sequence[i] == STIMULUS_GO:
				sequence[i] = STIMULUS_NOGO
				sequence[0] = STIMULUS_GO
				break

	return sequence


static func get_trial_spec(
	level: int,
	trial_idx: int,
	sequence: Array[String],
	rng: RandomNumberGenerator = null,
	arena_size: Vector2 = Vector2(1920, 968)
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var diameter: float = lvl_data["target_diameter"]
	var radius: float = diameter / 2.0

	var stimulus_type: String = STIMULUS_GO
	if trial_idx < sequence.size():
		stimulus_type = sequence[trial_idx]
	else:
		stimulus_type = STIMULUS_GO if rng.randf() < 0.75 else STIMULUS_NOGO

	var is_go: bool = (stimulus_type == STIMULUS_GO)

	var arena_center := arena_size * 0.5
	var jitter_r: float = lvl_data["jitter_radius"]
	var angle: float = rng.randf_range(0.0, TAU)
	var dist: float = rng.randf_range(0.0, jitter_r)
	var offset := Vector2(cos(angle), sin(angle)) * dist
	var raw_center := arena_center + offset

	# Clamp to strictly visible arena bounds
	var min_x: float = ARENA_X_MIN + radius
	var max_x: float = minf(ARENA_X_MAX, arena_size.x - ARENA_X_MIN) - radius
	var min_y: float = ARENA_Y_MIN + radius
	var max_y: float = minf(ARENA_Y_MAX, arena_size.y - 90.0) - radius

	var target_center := Vector2(
		clampf(raw_center.x, min_x, max_x),
		clampf(raw_center.y, min_y, max_y)
	)

	var delay: float = rng.randf_range(lvl_data["min_delay"], lvl_data["max_delay"])

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"stimulus_type": stimulus_type,
		"is_go": is_go,
		"target_diameter": diameter,
		"target_center": target_center,
		"target_position": target_center - Vector2(radius, radius),
		"delay_seconds": delay,
		"response_window": lvl_data["response_window"],
		"stimulus_color": COLOR_GO if is_go else COLOR_NOGO
	}

