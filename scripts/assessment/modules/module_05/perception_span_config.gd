# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_05/perception_span_config.gd
# Description: Configuration & Trial Management for Module 05: Perception Span
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Reticles)
# ==============================================================================
class_name PerceptionSpanConfig
extends RefCounted

# Accent Colors
const COLOR_STIMULUS := Color(0.0, 0.898, 1.0, 1.0)        # Electric Cyan #00E5FF
const COLOR_SELECTED := Color(0.224, 1.0, 0.533, 1.0)       # Neon Green #39FF88
const COLOR_CELL_BG := Color(0.03, 0.05, 0.09, 0.95)       # Deep Black/Navy
const COLOR_CELL_BORDER := Color(0.12, 0.18, 0.28, 1.0)     # Subtle Border
const COLOR_INCORRECT := Color(1.0, 0.235, 0.675, 1.0)      # Neon Pink/Red #FF3CAC

const RETENTION_INTERVAL := 0.40 # Blank interval between presentation & recall


static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "3x3 spatial grid (9 cells) with 3 target symbols. Comfortable presentation timing.",
				"grid_dimension": 3,
				"target_count": 3,
				"trials_count": 4,
				"presentation_duration": 1.40,
				"response_window": 10.0,
				"inter_trial_interval": 0.60
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "4x4 spatial grid (16 cells) with 4 target symbols. Moderate retention demand.",
				"grid_dimension": 4,
				"target_count": 4,
				"trials_count": 5,
				"presentation_duration": 1.00,
				"response_window": 10.0,
				"inter_trial_interval": 0.50
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "4x4 spatial grid (16 cells) with 5 target symbols. Rapid presentation timing.",
				"grid_dimension": 4,
				"target_count": 5,
				"trials_count": 6,
				"presentation_duration": 0.70,
				"response_window": 10.0,
				"inter_trial_interval": 0.40
			}
		_:
			return get_level_data(1)


## Generates trial specification with unique random target cell indices
static func get_trial_spec(
	level: int,
	trial_idx: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var dim: int = lvl_data["grid_dimension"]
	var total_cells: int = dim * dim
	var count: int = lvl_data["target_count"]

	# Generate random unique cell indices
	var available_indices: Array[int] = []
	for i in range(total_cells):
		available_indices.append(i)

	var target_indices: Array[int] = []
	for c in range(count):
		var pick_idx := rng.randi_range(0, available_indices.size() - 1)
		target_indices.append(available_indices[pick_idx])
		available_indices.remove_at(pick_idx)

	target_indices.sort()

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"grid_dimension": dim,
		"total_cells": total_cells,
		"target_indices": target_indices,
		"target_count": count,
		"presentation_duration": lvl_data["presentation_duration"],
		"retention_duration": RETENTION_INTERVAL,
		"response_window": lvl_data["response_window"],
		"inter_trial_interval": lvl_data["inter_trial_interval"]
	}

