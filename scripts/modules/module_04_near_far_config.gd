# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_04_near_far_config.gd
# Description: 11-Level Progressive Configuration for Module 4: Near-Far Quickness
#              Distinct dual-plane focal switching task (FAR upper horizon plane
#              with distance-scaled optotypes vs NEAR lower foreground plane).
#              Enforces accuracy-gated advancement & 2-consecutive-failures stop.
# ==============================================================================
class_name OrivaNearFarConfig
extends RefCounted

const TOTAL_LEVELS := 11
const PRACTICE_TRIAL_COUNT := 3
const MAX_CONSECUTIVE_FAILURES := 2

const PLANE_FAR := "FAR"
const PLANE_NEAR := "NEAR"
const OPTOTYPES := ["E", "H", "V", "N", "C", "T"]


static func get_level_data(level: int) -> Dictionary:
	var lvl := clampi(level, 1, TOTAL_LEVELS)
	var slots_per_plane := 3 if lvl <= 2 else (4 if lvl <= 6 else 5)
	var switches_count := 4 if lvl <= 3 else (5 if lvl <= 7 else 6)
	var response_windows := [1.70, 1.50, 1.32, 1.18, 1.05, 0.94, 0.84, 0.75, 0.67, 0.60, 0.54]
	var iti_values := [0.55, 0.50, 0.45, 0.40, 0.36, 0.32, 0.28, 0.25, 0.22, 0.20, 0.18]
	var far_sizes := [84.0, 78.0, 72.0, 66.0, 62.0, 58.0, 54.0, 50.0, 46.0, 44.0, 42.0]
	var near_sizes := [152.0, 148.0, 146.0, 144.0, 142.0, 140.0, 138.0, 136.0, 134.0, 132.0, 130.0]
	var jitter_px := [0.0, 8.0, 14.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 42.0, 44.0]

	var tier := "Foundation" if lvl <= 3 else ("Intermediate" if lvl <= 7 else "Elite")
	var req_correct := switches_count if switches_count <= 4 else (switches_count - 1)

	return {
		"level": lvl,
		"tier": tier,
		"slots_per_plane": slots_per_plane,
		"switches_count": switches_count,
		"required_correct": req_correct,
		"response_window": response_windows[lvl - 1],
		"inter_trial_interval": iti_values[lvl - 1],
		"far_tile_px": far_sizes[lvl - 1],
		"near_tile_px": near_sizes[lvl - 1],
		"y_jitter_px": jitter_px[lvl - 1]
	}


static func generate_level_sequence(level: int, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var cfg := get_level_data(level)
	var slots: int = int(cfg["slots_per_plane"])
	var switches: int = int(cfg["switches_count"])

	# Build unpredictable Near/Far plane sequence ensuring genuine cross-plane focal shifts
	var planes: Array[String] = []
	var cur_plane := PLANE_NEAR if rng.randi_range(0, 1) == 0 else PLANE_FAR
	var near_cnt := 0
	var far_cnt := 0

	for i in range(switches):
		if i == 0:
			planes.append(cur_plane)
		else:
			# Favor plane switch (~70% chance) unless repeating would unbalance
			var switch_prob := 0.72
			if planes.size() >= 2 and planes[i - 1] == planes[i - 2]:
				switch_prob = 1.0 # Never 3 identical planes consecutively
			if rng.randf() < switch_prob:
				cur_plane = PLANE_FAR if cur_plane == PLANE_NEAR else PLANE_NEAR
			planes.append(cur_plane)
		if cur_plane == PLANE_NEAR:
			near_cnt += 1
		else:
			far_cnt += 1

	# Guarantee both planes appear at least once
	if near_cnt == 0:
		planes[rng.randi_range(0, switches - 1)] = PLANE_NEAR
	elif far_cnt == 0:
		planes[rng.randi_range(0, switches - 1)] = PLANE_FAR

	var seq: Array[Dictionary] = []
	var prev_key := ""
	for i in range(switches):
		var p: String = planes[i]
		var slot_idx := rng.randi_range(0, slots - 1)
		var key := "%s_%d" % [p, slot_idx]
		var guard := 0
		while key == prev_key and guard < 12:
			slot_idx = rng.randi_range(0, slots - 1)
			key = "%s_%d" % [p, slot_idx]
			guard += 1
		prev_key = key

		var glyph: String = OPTOTYPES[rng.randi_range(0, OPTOTYPES.size() - 1)]
		seq.append({
			"switch_index": i,
			"plane": p,
			"slot_index": slot_idx,
			"glyph": glyph,
			"is_far": (p == PLANE_FAR)
		})

	return seq
