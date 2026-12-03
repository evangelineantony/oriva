# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_02/ball_sequence_config.gd
# Description: Configuration for Random White-Ball Sequence Game (Module 02)
# Standard: Sequential Visual Memory & Attention, Pure Black #000000, White Balls
# ==============================================================================
class_name BallSequenceConfig
extends RefCounted

# Visual Dimensions & Standards
const BALL_DIAMETER := 76.0
const BALL_RADIUS := BALL_DIAMETER / 2.0
const MIN_DISTANCE_BETWEEN_CENTERS := 140.0 # Non-overlapping with clear separation

# Colors
const COLOR_BALL_DEFAULT := Color(1.0, 1.0, 1.0, 1.0) # Pure White
const COLOR_BALL_CORRECT := Color(0.0, 1.0, 0.4, 1.0) # Neon Green feedback (#00FF66)
const COLOR_BALL_INCORRECT := Color(1.0, 0.24, 0.24, 1.0) # Subtle Red/Amber error flash

# Feedback Durations
const FEEDBACK_CORRECT_DURATION := 0.16
const FEEDBACK_INCORRECT_DURATION := 0.16

# Level Configurations
# Trials per level: 3 trials per level
static func get_level_data(level: int) -> Dictionary:
	match level:
		1:
			return {
				"level": 1,
				"name": "INTRODUCTORY",
				"description": "Short sequence. Comfortable presentation pace.",
				"trials_count": 3,
				"sequence_lengths": [3, 3, 4], # Balls per trial
				"appearance_interval": 0.95     # Seconds between new ball appearance
			}
		2:
			return {
				"level": 2,
				"name": "INTERMEDIATE",
				"description": "Medium sequence length. Demanding visual attention.",
				"trials_count": 3,
				"sequence_lengths": [4, 5, 5],
				"appearance_interval": 0.75
			}
		3:
			return {
				"level": 3,
				"name": "ADVANCED",
				"description": "Long sequence length. High visual memory demand.",
				"trials_count": 3,
				"sequence_lengths": [6, 7, 7],
				"appearance_interval": 0.60
			}
		_:
			return get_level_data(1)


## Generates random, non-overlapping positions within the designated arena rect
static func generate_non_overlapping_positions(
	count: int,
	arena_size: Vector2,
	margin_x: float = 90.0,
	margin_y: float = 60.0,
	rng: RandomNumberGenerator = null
) -> Array[Vector2]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var positions: Array[Vector2] = []
	var min_x := margin_x + BALL_RADIUS
	var max_x := maxf(min_x + 100.0, arena_size.x - margin_x - BALL_RADIUS)
	var min_y := margin_y + BALL_RADIUS
	var max_y := maxf(min_y + 100.0, arena_size.y - margin_y - BALL_RADIUS)

	for i in range(count):
		var found_valid := false
		var best_pos := Vector2.ZERO
		var best_dist := 0.0

		for attempt in range(250):
			var candidate := Vector2(
				rng.randf_range(min_x, max_x),
				rng.randf_range(min_y, max_y)
			)

			var min_dist_to_existing := INF
			for existing in positions:
				var d: float = candidate.distance_to(existing)
				if d < min_dist_to_existing:
					min_dist_to_existing = d

			if min_dist_to_existing >= MIN_DISTANCE_BETWEEN_CENTERS:
				positions.append(candidate)
				found_valid = true
				break
			else:
				if min_dist_to_existing > best_dist:
					best_dist = min_dist_to_existing
					best_pos = candidate

		if not found_valid:
			# Fallback with best candidate to ensure generation always completes safely
			positions.append(best_pos if best_pos != Vector2.ZERO else Vector2(
				rng.randf_range(min_x, max_x),
				rng.randf_range(min_y, max_y)
			))

	return positions

