# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_clarity_config.gd
# Description: Configurable Adaptive Landolt C Procedure for Module 1: Visual Clarity
# Limitation:  Implements an unvalidated configurable 2-down / 1-up adaptive
#              staircase (ORIVA project measurement prototype). Estimates visual
#              angle against a nominal 55-inch 16:9 4K reference display (1218mm width)
#              at a nominal 1500mm viewing distance; without physical ruler/distance
#              calibration in clinic, values remain ORIVA project measurements.
# ==============================================================================
class_name Module1ClarityConfig
extends RefCounted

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

# Phase target budgets (seconds) within the 25-minute battery target (~2:30 total)
const BUDGET_DEMO_SEC := 20.0
const BUDGET_PRACTICE_SEC := 25.0
const BUDGET_FORMAL_SEC := 105.0 # 1 minute 45 seconds
const PRACTICE_TRIAL_COUNT := 3
const PRACTICE_DIAMETER_PX := 140.0

# Formal test adaptive parameters (no arbitrary fixed trial count)
const INITIAL_FORMAL_STEP := 2          # 80 px diameter brisk entry
const REVERSALS_TARGET := 6             # Stopping rule: 6 staircase reversals
const MIN_FORMAL_TRIALS := 10           # Minimum trials before stopping on reversals
const MAX_FORMAL_TRIALS := 36           # Sufficient headroom to descend to 5 px resolution limit

# Reference 55-inch 16:9 display & viewing distance constants for nominal angle reporting
const REF_CANVAS_WIDTH_PX := 1920.0
const REF_DISPLAY_WIDTH_MM := 1218.0
const REF_VIEW_DIST_MM := 1500.0

# Genuine 5:1 Landolt C staircase (stroke = D / 5, gap = D / 5) descending to resolution limit.
# ~0.12 logMAR equivalent steps from 140 px down to dot-like 5.0 px (1.0 px gap in 1920x1080 canvas = 2.0 px at 4K).
const SIZE_STEPS_PX: Array[float] = [
	140.0, # Step 0 (easiest)
	106.0, # Step 1
	80.0,  # Step 2 (formal start)
	60.0,  # Step 3
	45.0,  # Step 4
	34.0,  # Step 5
	25.5,  # Step 6
	19.0,  # Step 7
	14.5,  # Step 8
	11.0,  # Step 9
	8.5,   # Step 10
	6.5,   # Step 11
	5.0    # Step 12 (tiny dot-like resolution limit; 1.0 px genuine Landolt gap)
]

# Measurement-calibrated neutral dark optotype on Nugent Cream (#F1E5CE) field
const COLOR_ARENA_CREAM := Color(0.945098, 0.898039, 0.807843, 1.0) # #F1E5CE
const COLOR_SRIRACHA_RED := Color(0.85098, 0.294118, 0.207843, 1.0) # #D94B35
const COLOR_JUNIPER_INK := Color(0.207843, 0.282353, 0.239216, 1.0) # #35483D
const COLOR_OPTOTYPE := Color(0.05, 0.05, 0.05, 1.0) # High-contrast sharp near-black


static func get_step_spec(step_index: int) -> Dictionary:
	var idx := clampi(step_index, 0, SIZE_STEPS_PX.size() - 1)
	var diam: float = SIZE_STEPS_PX[idx]
	var gap := diam / 5.0
	return {
		"step_index": idx,
		"difficulty_level": idx + 1,
		"total_steps": SIZE_STEPS_PX.size(),
		"diameter_px": diam,
		"stroke_px": diam / 5.0,
		"gap_px": gap,
		"nominal_gap_arcmin": estimate_nominal_arcmin(gap)
	}


static func get_practice_spec() -> Dictionary:
	var gap := PRACTICE_DIAMETER_PX / 5.0
	return {
		"step_index": -1,
		"difficulty_level": 0,
		"diameter_px": PRACTICE_DIAMETER_PX,
		"stroke_px": PRACTICE_DIAMETER_PX / 5.0,
		"gap_px": gap,
		"nominal_gap_arcmin": estimate_nominal_arcmin(gap)
	}


static func estimate_nominal_arcmin(gap_canvas_px: float) -> float:
	if gap_canvas_px <= 0.0:
		return 0.0
	var mm_per_canvas_px := REF_DISPLAY_WIDTH_MM / REF_CANVAS_WIDTH_PX
	var gap_mm := gap_canvas_px * mm_per_canvas_px
	return rad_to_deg(atan2(gap_mm, REF_VIEW_DIST_MM)) * 60.0


static func pick_random_orientation(rng: RandomNumberGenerator, prev_orientation: String, streak_count: int) -> String:
	# Randomize among UP, DOWN, LEFT, RIGHT while avoiding >2 consecutive identical directions
	var pool: Array[String] = ALL_ORIENTATIONS.duplicate()
	if streak_count >= 2 and not prev_orientation.is_empty():
		pool.erase(prev_orientation)
	elif not prev_orientation.is_empty() and pool.size() > 1 and rng.randf() < 0.75:
		pool.erase(prev_orientation)
	return pool[rng.randi_range(0, pool.size() - 1)]
