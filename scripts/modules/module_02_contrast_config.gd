# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_contrast_config.gd
# Description: Configurable Adaptive 4-AFC Contrast Sensitivity Procedure
# Limitation:  Implements an unvalidated configurable 2-down / 1-up adaptive
#              contrast staircase around neutral equal-mean disc luminance (0.24).
#              Both target and distractors render identical concentric-ring
#              geometry around identical 0.24 mean luminance; the designated target
#              is distinguished strictly by stronger ring contrast modulation
#              (target_delta vs distractor_delta). Without a photometer-calibrated
#              display LUT or clinical CSV-1000 norm, values remain ORIVA metrics.
# ==============================================================================
class_name Module2ContrastConfig
extends RefCounted

const BUDGET_DEMO_SEC := 20.0
const BUDGET_PRACTICE_SEC := 25.0
const BUDGET_FORMAL_SEC := 105.0 # 1 minute 45 seconds
const PRACTICE_TRIAL_COUNT := 3

const BASE_DISC_LUMINANCE := 0.24
const PRACTICE_CONTRAST_DELTA := 0.195
const PRACTICE_DISTRACTOR_DELTA := 0.022

const INITIAL_FORMAL_STEP := 1
const REVERSALS_TARGET := 6
const MIN_FORMAL_TRIALS := 10
const MAX_FORMAL_TRIALS := 36

# Controlled equal-mean luminance contrast modulation steps around 0.24
# Paired with structurally identical concentric-ring distractors at distractor_delta
const CONTRAST_STEPS: Array[Dictionary] = [
	{"delta": 0.195, "dist_delta": 0.022, "michelson_pct": 81.3, "log_cs": 0.09},
	{"delta": 0.155, "dist_delta": 0.024, "michelson_pct": 64.6, "log_cs": 0.19}, # Formal entry
	{"delta": 0.120, "dist_delta": 0.024, "michelson_pct": 50.0, "log_cs": 0.30},
	{"delta": 0.092, "dist_delta": 0.024, "michelson_pct": 38.3, "log_cs": 0.42},
	{"delta": 0.070, "dist_delta": 0.022, "michelson_pct": 29.2, "log_cs": 0.54},
	{"delta": 0.053, "dist_delta": 0.019, "michelson_pct": 22.1, "log_cs": 0.66},
	{"delta": 0.040, "dist_delta": 0.016, "michelson_pct": 16.7, "log_cs": 0.78},
	{"delta": 0.030, "dist_delta": 0.013, "michelson_pct": 12.5, "log_cs": 0.90},
	{"delta": 0.022, "dist_delta": 0.010, "michelson_pct": 9.2,  "log_cs": 1.04},
	{"delta": 0.016, "dist_delta": 0.008, "michelson_pct": 6.7,  "log_cs": 1.18},
	{"delta": 0.012, "dist_delta": 0.006, "michelson_pct": 5.0,  "log_cs": 1.30},
	{"delta": 0.009, "dist_delta": 0.0045, "michelson_pct": 3.8, "log_cs": 1.43},
	{"delta": 0.007, "dist_delta": 0.0035, "michelson_pct": 2.9, "log_cs": 1.54}
]

const COLOR_CREAM_BG := Color(0.945098, 0.898039, 0.807843, 1.0) # #F1E5CE
const COLOR_SRIRACHA_RED := Color(0.85098, 0.294118, 0.207843, 1.0) # #D94B35
const COLOR_JUNIPER_INK := Color(0.207843, 0.282353, 0.239216, 1.0) # #35483D


static func get_step_spec(step_index: int) -> Dictionary:
	var idx := clampi(step_index, 0, CONTRAST_STEPS.size() - 1)
	var d := CONTRAST_STEPS[idx]
	return {
		"step_index": idx,
		"difficulty_level": idx + 1,
		"total_steps": CONTRAST_STEPS.size(),
		"delta": float(d["delta"]),
		"distractor_delta": float(d["dist_delta"]),
		"michelson_pct": float(d["michelson_pct"]),
		"log_cs": float(d["log_cs"])
	}


static func get_distractor_delta_for(target_delta: float) -> float:
	# Find matching distractor contrast if called standalone (always < target_delta)
	return clampf(minf(target_delta * 0.45, 0.024), 0.003, maxf(0.003, target_delta * 0.6))


static func pick_target_slot(rng: RandomNumberGenerator, last_slot: int) -> int:
	var pool: Array[int] = []
	for s in range(4):
		if s != last_slot:
			pool.append(s)
	return pool[rng.randi_range(0, pool.size() - 1)]
