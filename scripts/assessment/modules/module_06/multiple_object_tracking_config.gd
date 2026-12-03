# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_06/multiple_object_tracking_config.gd
# Description: Configuration & Trial Management for Module 06: Multiple Object Tracking
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Reticles)
# ==============================================================================
class_name MultipleObjectTrackingConfig
extends RefCounted

# Visual Palette
const COLOR_BG := Color(0.0, 0.0, 0.0, 1.0)                        # Pure Black #000000
const COLOR_NEUTRAL_FILL := Color(0.06, 0.09, 0.14, 1.0)           # Deep Neutral Slate
const COLOR_NEUTRAL_BORDER := Color(0.32, 0.44, 0.58, 1.0)         # Crisp Slate Border
const COLOR_NEUTRAL_CORE := Color(0.78, 0.86, 0.94, 1.0)           # Core Dot

const COLOR_HIGHLIGHT := Color(0.0, 0.898, 1.0, 1.0)               # Electric Cyan #00E5FF
const COLOR_SELECTED := Color(0.224, 1.0, 0.533, 1.0)              # Neon Green #39FF88
const COLOR_ERROR := Color(1.0, 0.235, 0.675, 1.0)                 # Neon Pink #FF3CAC
const COLOR_MISSED := Color(0.0, 0.898, 1.0, 0.85)                # Cyan hollow ring for missed targets

# Arena Boundaries (Local to ArenaArea, 1920x852 with header and generous confirm container clearance)
const ARENA_X_MIN := 50.0
const ARENA_X_MAX := 1870.0
const ARENA_Y_MIN := 24.0
const ARENA_Y_MAX := 750.0

const OBJECT_RADIUS := 36.0 # 72px diameter for comfortable touch/mouse target
const MIN_INITIAL_SPACING := 120.0 # Clear spatial separation at start


const MIN_LEVEL := 1
const MAX_LEVEL := 6


static func get_level_data(level: int) -> Dictionary:
	var lvl := clampi(level, MIN_LEVEL, MAX_LEVEL)
	match lvl:
		1:
			return {
				"level": 1,
				"name": "FOUNDATION",
				"description": "6 total objects, 2 targets. Steady speed and curved trajectories.",
				"total_objects": 6,
				"target_count": 2,
				"speed_pixels_sec": 200.0,
				"curvature_gain": 1.35,
				"highlight_duration": 1.6,
				"tracking_duration": 4.0,
				"response_window": 10.0,
				"inter_trial_interval": 0.55,
				"trials_count": 2
			}
		2:
			return {
				"level": 2,
				"name": "DEVELOPING",
				"description": "8 total objects, 3 targets. Increased velocity and smooth crossing weaves.",
				"total_objects": 8,
				"target_count": 3,
				"speed_pixels_sec": 255.0,
				"curvature_gain": 1.70,
				"highlight_duration": 1.5,
				"tracking_duration": 5.0,
				"response_window": 10.0,
				"inter_trial_interval": 0.50,
				"trials_count": 2
			}
		3:
			return {
				"level": 3,
				"name": "MODERATE",
				"description": "10 total objects, 4 targets. Faster intersecting trajectories over sustained duration.",
				"total_objects": 10,
				"target_count": 4,
				"speed_pixels_sec": 310.0,
				"curvature_gain": 2.05,
				"highlight_duration": 1.4,
				"tracking_duration": 5.8,
				"response_window": 10.5,
				"inter_trial_interval": 0.45,
				"trials_count": 2
			}
		4:
			return {
				"level": 4,
				"name": "CHALLENGING",
				"description": "11 total objects, 4 targets. Rapid directional shifts and close distractor crossings.",
				"total_objects": 11,
				"target_count": 4,
				"speed_pixels_sec": 360.0,
				"curvature_gain": 2.35,
				"highlight_duration": 1.3,
				"tracking_duration": 6.5,
				"response_window": 10.5,
				"inter_trial_interval": 0.42,
				"trials_count": 2
			}
		5:
			return {
				"level": 5,
				"name": "HIGH LOAD",
				"description": "12 total objects, 5 targets. High velocity with frequent multi-directional turns.",
				"total_objects": 12,
				"target_count": 5,
				"speed_pixels_sec": 405.0,
				"curvature_gain": 2.65,
				"highlight_duration": 1.25,
				"tracking_duration": 7.0,
				"response_window": 11.0,
				"inter_trial_interval": 0.40,
				"trials_count": 3
			}
		6:
			return {
				"level": 6,
				"name": "PEAK PERFORMANCE",
				"description": "14 total objects, 5 targets. Peak attentional load, tight crossings, and rapid motion.",
				"total_objects": 14,
				"target_count": 5,
				"speed_pixels_sec": 445.0,
				"curvature_gain": 2.95,
				"highlight_duration": 1.15,
				"tracking_duration": 7.5,
				"response_window": 11.5,
				"inter_trial_interval": 0.38,
				"trials_count": 3
			}
		_:
			return get_level_data(1)


## Generates trial specification with guaranteed non-overlapping starting positions
## and randomized target object designations.
static func get_trial_spec(
	level: int,
	trial_idx: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var lvl_data := get_level_data(level)
	var total_objs: int = lvl_data["total_objects"]
	var target_cnt: int = lvl_data["target_count"]

	# Generate non-overlapping positions
	var positions: Array[Vector2] = []
	var attempts := 0
	var max_attempts := 500

	while positions.size() < total_objs and attempts < max_attempts:
		attempts += 1
		var candidate := Vector2(
			rng.randf_range(ARENA_X_MIN + OBJECT_RADIUS, ARENA_X_MAX - OBJECT_RADIUS),
			rng.randf_range(ARENA_Y_MIN + OBJECT_RADIUS, ARENA_Y_MAX - OBJECT_RADIUS)
		)

		var valid := true
		for pos in positions:
			if candidate.distance_to(pos) < MIN_INITIAL_SPACING:
				valid = false
				break

		if valid:
			positions.append(candidate)

	# If random placement was too crowded, fill remaining along a grid fallback
	while positions.size() < total_objs:
		var idx := positions.size()
		var grid_x := ARENA_X_MIN + 120.0 + (idx % 4) * 350.0
		var grid_y := ARENA_Y_MIN + 80.0 + int(idx / 4) * 180.0
		positions.append(Vector2(grid_x, grid_y))

	# Assign random initial heading angles
	var velocities: Array[Vector2] = []
	var base_speed: float = lvl_data["speed_pixels_sec"]
	for i in range(total_objs):
		var angle := rng.randf_range(0.0, TAU)
		velocities.append(Vector2(cos(angle), sin(angle)) * base_speed)

	# Designate target indices
	var available_indices: Array[int] = []
	for i in range(total_objs):
		available_indices.append(i)

	var target_indices: Array[int] = []
	for c in range(target_cnt):
		var pick_idx := rng.randi_range(0, available_indices.size() - 1)
		target_indices.append(available_indices[pick_idx])
		available_indices.remove_at(pick_idx)

	target_indices.sort()

	return {
		"level": level,
		"trial_index": trial_idx,
		"trial_number": trial_idx + 1,
		"total_trials": lvl_data["trials_count"],
		"total_objects": total_objs,
		"target_count": target_cnt,
		"target_indices": target_indices,
		"initial_positions": positions,
		"initial_velocities": velocities,
		"speed": base_speed,
		"curvature_gain": float(lvl_data.get("curvature_gain", 1.35)),
		"highlight_duration": lvl_data["highlight_duration"],
		"tracking_duration": lvl_data["tracking_duration"],
		"response_window": lvl_data["response_window"],
		"inter_trial_interval": lvl_data["inter_trial_interval"]
	}

