# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_03_depth_config.gd
# Description: Configurable Adaptive Depth-Discrimination Procedure for Module 3
# Hardware Check: Inspects XRServer / stereo output availability. Because a
#              standard 2D monitor cannot render calibrated binocular disparity
#              (left/right eye separation), runtime falls back transparently to
#              a simulated 2D pictorial relative-depth exercise and keeps the
#              renderer modular for future stereoscopic hardware integration.
# ==============================================================================
class_name Module3DepthConfig
extends RefCounted

enum DepthDisplayMode {
	SIMULATED_2D_PICTORIAL,
	CALIBRATED_STEREOSCOPIC
}

const CUE_CLOSER := "CLOSER"
const CUE_FARTHER := "FARTHER"

const BUDGET_DEMO_SEC := 20.0
const BUDGET_PRACTICE_SEC := 25.0
const BUDGET_FORMAL_SEC := 105.0 # 1 minute 45 seconds
const PRACTICE_TRIAL_COUNT := 3

const PRACTICE_DISPARITY_PCT := 24.0
const REFERENCE_DIAMETERS_PX: Array[float] = [148.0, 156.0, 164.0]

const INITIAL_FORMAL_STEP := 1
const REVERSALS_TARGET := 6
const MIN_FORMAL_TRIALS := 10
const MAX_FORMAL_TRIALS := 36

# Controlled relative optic depth disparity steps (%)
const DEPTH_STEPS: Array[Dictionary] = [
	{"disparity_pct": 26.0}, # Step 0 (easiest)
	{"disparity_pct": 20.0}, # Step 1 (formal start)
	{"disparity_pct": 15.5}, # Step 2
	{"disparity_pct": 12.0}, # Step 3
	{"disparity_pct": 9.5},  # Step 4
	{"disparity_pct": 7.5},  # Step 5
	{"disparity_pct": 6.0},  # Step 6
	{"disparity_pct": 4.8},  # Step 7
	{"disparity_pct": 3.8},  # Step 8
	{"disparity_pct": 3.0},  # Step 9
	{"disparity_pct": 2.4},  # Step 10
	{"disparity_pct": 2.0}   # Step 11 (finest 2D pictorial threshold)
]

const COLOR_CREAM_BG := Color(0.945098, 0.898039, 0.807843, 1.0) # #F1E5CE
const COLOR_SRIRACHA_RED := Color(0.85098, 0.294118, 0.207843, 1.0) # #D94B35
const COLOR_JUNIPER_INK := Color(0.207843, 0.282353, 0.239216, 1.0) # #35483D


static func detect_stereoscopic_capability() -> Dictionary:
	var xr := Engine.get_singleton("XRServer")
	var initialized_iface := ""
	if xr and xr.get_interface_count() > 0:
		for i in range(xr.get_interface_count()):
			var iface = xr.get_interface(i)
			if iface and iface.is_initialized():
				initialized_iface = str(iface.get_name())
				break

	if not initialized_iface.is_empty():
		return {
			"supported": true,
			"mode": DepthDisplayMode.CALIBRATED_STEREOSCOPIC,
			"interface_name": initialized_iface,
			"short_badge": "Stereoscopic Active (%s)" % initialized_iface,
			"note": "Stereoscopic XR interface '%s' initialized." % initialized_iface
		}

	var screen_sz := DisplayServer.screen_get_size(0)
	return {
		"supported": false,
		"mode": DepthDisplayMode.SIMULATED_2D_PICTORIAL,
		"interface_name": "Standard 2D (%dx%d)" % [screen_sz.x, screen_sz.y],
		"short_badge": "Simulated 2D Depth • No Stereoscopic Display Detected",
		"note": "No initialized stereoscopic / XR display output detected. Running simulated 2D pictorial depth discrimination (not binocular stereopsis)."
	}


static func get_step_spec(step_index: int) -> Dictionary:
	var idx := clampi(step_index, 0, DEPTH_STEPS.size() - 1)
	var disp: float = float(DEPTH_STEPS[idx]["disparity_pct"])
	return {
		"step_index": idx,
		"difficulty_level": idx + 1,
		"total_steps": DEPTH_STEPS.size(),
		"disparity_pct": disp
	}


static func pick_reference_diameter(rng: RandomNumberGenerator) -> float:
	# Rove common baseline size slightly across trials so all 3 references match
	# within each trial without memorizing an absolute pixel diameter across trials
	return REFERENCE_DIAMETERS_PX[rng.randi_range(0, REFERENCE_DIAMETERS_PX.size() - 1)]


static func pick_target_slot(rng: RandomNumberGenerator, last_slot: int) -> int:
	var pool: Array[int] = []
	for s in range(4):
		if s != last_slot:
			pool.append(s)
	return pool[rng.randi_range(0, pool.size() - 1)]


static func pick_depth_cue(rng: RandomNumberGenerator, prev_cue: String, streak: int) -> String:
	if streak >= 2 and not prev_cue.is_empty():
		return CUE_FARTHER if prev_cue == CUE_CLOSER else CUE_CLOSER
	return CUE_CLOSER if rng.randf() < 0.5 else CUE_FARTHER
