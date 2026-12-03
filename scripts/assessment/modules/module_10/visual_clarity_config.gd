# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_10/visual_clarity_config.gd
# Description: Configuration & Landolt C Orientation Battery for Module 10: Visual Clarity
# Standard: ORIVA 60:30:10 Nugent Cream (#F1E5CE), Juniper Velvet (#35483D), Sriracha Red (#D94B35)
# Note: Configurable visual discrimination prototype. Does not claim to reproduce
#       proprietary Senaptec algorithms or clinical visual acuity measurements.
# ==============================================================================
class_name VisualClarityConfig
extends RefCounted

# Landolt C Gap Orientations
const ORIENTATION_UP := "UP"
const ORIENTATION_RIGHT := "RIGHT"
const ORIENTATION_DOWN := "DOWN"
const ORIENTATION_LEFT := "LEFT"

const ALL_ORIENTATIONS: Array[String] = [
	ORIENTATION_UP,
	ORIENTATION_RIGHT,
	ORIENTATION_DOWN,
	ORIENTATION_LEFT
]

# Visual Palette (ORIVA 60:30:10 + High-Contrast Calibrated Landolt C Optotype)
const COLOR_BG := Color(0.945098, 0.898039, 0.807843, 1.0)       # Nugent Cream #F1E5CE
const COLOR_STIMULUS := Color(0.05, 0.05, 0.05, 1.0)             # High-Contrast Optotype Ink
const COLOR_RETICLE := Color(0.141176, 0.196078, 0.164706, 0.85) # Deep Juniper Fixation Reticle
const COLOR_SELECTED := Color(0.85098, 0.294118, 0.207843, 1.0)  # Sriracha Red #D94B35
const COLOR_CORRECT := Color(0.207843, 0.282353, 0.239216, 1.0)  # Juniper Velvet #35483D
const COLOR_INCORRECT := Color(0.85098, 0.294118, 0.207843, 1.0) # Sriracha Red #D94B35

# Usable Arena Bounds (Local to ArenaArea, 1920x868)
const ARENA_X_MIN := 60.0
const ARENA_X_MAX := 1860.0
const ARENA_Y_MIN := 40.0
const ARENA_Y_MAX := 820.0


static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Large symbols (160px diameter) with clear contrast and comfortable 2.5s response window.",
				"symbol_diameter": 160.0,
				"stroke_width": 32.0, # Standard Landolt C: stroke = diameter / 5
				"gap_size": 32.0,     # Standard Landolt C: gap = diameter / 5
				"response_window": 2.5,
				"inter_trial_interval": 0.60,
				"trials_count": 6
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Moderately sized symbols (90px diameter) with demanding 2.0s response window.",
				"symbol_diameter": 90.0,
				"stroke_width": 18.0,
				"gap_size": 18.0,
				"response_window": 2.0,
				"inter_trial_interval": 0.50,
				"trials_count": 8
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Compact symbols (48px diameter) with rapid 1.5s response window testing fine discrimination.",
				"symbol_diameter": 48.0,
				"stroke_width": 9.6,
				"gap_size": 9.6,
				"response_window": 1.5,
				"inter_trial_interval": 0.40,
				"trials_count": 10
			}
		_:
			return get_level_data(1)


## Generates a randomized, balanced trial sequence for the level
static func generate_level_sequence(level: int, rng: RandomNumberGenerator = null) -> Array[String]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var trials_cnt: int = lvl_data["trials_count"]
	var sequence: Array[String] = []

	# Ensure balanced representation of all 4 orientations
	var orientations := [ORIENTATION_UP, ORIENTATION_RIGHT, ORIENTATION_DOWN, ORIENTATION_LEFT]
	for i in range(trials_cnt):
		var base_idx := i % orientations.size()
		sequence.append(orientations[base_idx])

	# Shuffle
	for i in range(sequence.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = sequence[i]
		sequence[i] = sequence[j]
		sequence[j] = tmp

	return sequence


## Builds specification for a single trial
static func generate_trial_spec(
	level: int,
	trial_idx: int,
	sequence: Array[String] = [],
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var orientation: String = ORIENTATION_UP
	if trial_idx < sequence.size():
		orientation = sequence[trial_idx]
	else:
		orientation = ALL_ORIENTATIONS[rng.randi_range(0, ALL_ORIENTATIONS.size() - 1)]

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"orientation": orientation,
		"symbol_diameter": lvl_data["symbol_diameter"],
		"stroke_width": lvl_data["stroke_width"],
		"gap_size": lvl_data["gap_size"],
		"response_window": lvl_data["response_window"],
		"inter_trial_interval": lvl_data["inter_trial_interval"]
	}

