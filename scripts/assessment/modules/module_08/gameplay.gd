# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_08/gameplay.gd
# Description: Gameplay Controller for Module 08: Peripheral Reaction
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Targets)
# Note: Prototype assessment measuring manual response speed to peripheral visual stimuli.
#       Does not claim to verify physiological eye fixation.
# ==============================================================================
extends Control

const PeripheralReactionConfig = preload("res://scripts/assessment/modules/module_08/peripheral_reaction_config.gd")

# State Machine
enum GameState {
	INITIALIZING,
	WAITING_PRE_STIMULUS,
	STIMULUS_ACTIVE,
	TRIAL_RESOLVED,
	LEVEL_COMPLETED,
	MODULE_COMPLETED,
	SESSION_EXPIRED
}

# Node References
@onready var timer_label: Label = %TimerLabel
@onready var level_label: Label = %LevelLabel
@onready var trials_label: Label = %TrialsLabel
@onready var cue_label: Label = %CueLabel
@onready var back_btn: Button = %BackBtn
@onready var exit_btn: Button = %ExitBtn

@onready var arena_area: Control = %ArenaArea
@onready var arena_bg: ColorRect = %ArenaBg
@onready var fixation_marker: Control = %FixationMarker
@onready var target_button: Button = %TargetButton

# Level Completion Modal Nodes
@onready var level_modal: PanelContainer = %LevelCompleteModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn

# Module Completion Modal Nodes
@onready var module_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var module_continue_btn: Button = %ModuleContinueBtn

# Timers
var _delay_timer: Timer
var _response_window_timer: Timer
var _feedback_timer: Timer

# Gameplay State
var current_level: int = 1
var current_trial_index: int = 0
var current_state: GameState = GameState.INITIALIZING
var rng: RandomNumberGenerator

var current_trial_spec: Dictionary = {}
var trial_start_ticks_msec: int = 0
var has_responded_this_trial: bool = false
var trial_premature_count: int = 0

# Data Collection & Trial Logs
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}


func _ready() -> void:
	# Set active module index in AssessmentManager without resetting persistent timer
	AssessmentManager.set_current_module(7) # Module 8 (0-indexed: 7)

	rng = RandomNumberGenerator.new()
	rng.randomize()

	_setup_timers()
	_connect_signals()
	_update_timer_display()

	# Start Level 1
	_start_level(1)


func _setup_timers() -> void:
	_delay_timer = Timer.new()
	_delay_timer.one_shot = true
	_delay_timer.timeout.connect(_on_delay_timeout)
	add_child(_delay_timer)

	_response_window_timer = Timer.new()
	_response_window_timer.one_shot = true
	_response_window_timer.timeout.connect(_on_response_window_timeout)
	add_child(_response_window_timer)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.timeout.connect(_proceed_after_feedback)
	add_child(_feedback_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(_on_assessment_timer_tick)
	AssessmentManager.timer_expired.connect(_on_assessment_timer_expired)

	if back_btn:
		back_btn.pressed.connect(_on_exit_requested)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_requested)

	if target_button:
		target_button.pressed.connect(_on_target_pressed)

	if arena_bg:
		arena_bg.gui_input.connect(_on_arena_input)

	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)

	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_9_pressed)


func _on_assessment_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_delay_timer.stop()
	_response_window_timer.stop()
	_feedback_timer.stop()
	_hide_stimulus()
	if cue_label:
		cue_label.text = "Assessment session time elapsed (25:00 limit reached)."
	SceneManager.goto_welcome()


# ==============================================================================
# LEVEL & TRIAL MANAGEMENT
# ==============================================================================

func _start_level(level: int) -> void:
	current_level = level
	current_trial_index = 0
	_update_level_header()

	if level_modal:
		level_modal.visible = false
	if module_modal:
		module_modal.visible = false

	_start_next_trial_sequence()


func _update_level_header() -> void:
	var lvl_data: Dictionary = PeripheralReactionConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [current_trial_index + 1, lvl_data["trials_count"]]
	if cue_label:
		cue_label.text = "Keep eyes on central reticle. Tap peripheral target as soon as detected."


func _start_next_trial_sequence() -> void:
	if current_state == GameState.SESSION_EXPIRED:
		return

	var lvl_data: Dictionary = PeripheralReactionConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_current_level()
		return

	var arena_sz: Vector2 = arena_area.size if arena_area and arena_area.size.x > 0 else Vector2(1920, 968)
	current_trial_spec = PeripheralReactionConfig.get_trial_spec(current_level, current_trial_index, rng, arena_sz)
	_update_level_header()

	# Begin randomized pre-stimulus waiting delay with central fixation active
	current_state = GameState.WAITING_PRE_STIMULUS
	has_responded_this_trial = false
	trial_premature_count = 0
	_hide_stimulus()
	_show_fixation(true)

	if cue_label:
		cue_label.text = "Focus on centre... (Wait for peripheral target)"
		cue_label.modulate = Color(0.141176, 0.196078, 0.164706, 1.0)

	_delay_timer.start(current_trial_spec["delay_seconds"])


func _on_delay_timeout() -> void:
	if current_state != GameState.WAITING_PRE_STIMULUS or current_state == GameState.SESSION_EXPIRED:
		return

	# Present peripheral stimulus target (fixation marker remains visible to aid gaze discipline)
	_present_stimulus(current_trial_spec)


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _present_stimulus(spec: Dictionary) -> void:
	current_state = GameState.STIMULUS_ACTIVE
	has_responded_this_trial = false

	var diameter: float = spec["target_diameter"]
	var target_pos: Vector2 = spec["target_position"]
	var color: Color = spec["stimulus_color"]

	target_button.size = Vector2(diameter, diameter)
	target_button.position = target_pos
	target_button.visible = true
	target_button.disabled = false
	target_button.mouse_filter = Control.MOUSE_FILTER_STOP

	_apply_target_style(color, diameter)

	if cue_label:
		cue_label.text = "TARGET FLASH IN %s! TAP NOW!" % spec["sector_label"].to_upper()
		cue_label.modulate = PeripheralReactionConfig.COLOR_STIMULUS

	trial_start_ticks_msec = Time.get_ticks_msec()
	_response_window_timer.start(spec["response_window"])


func _apply_target_style(color: Color, diameter: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.141176, 0.196078, 0.164706, 1.0)
	var radius := int(diameter / 2.0)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_size = 0 # STRICT NO GLOW

	target_button.add_theme_stylebox_override("normal", style)
	target_button.add_theme_stylebox_override("hover", style)
	target_button.add_theme_stylebox_override("pressed", style)
	target_button.add_theme_stylebox_override("disabled", style)


func _hide_stimulus() -> void:
	if target_button:
		target_button.visible = false
		target_button.disabled = true


# ==============================================================================
# INPUT & RESPONSE HANDLING
# ==============================================================================

func _on_arena_input(event: InputEvent) -> void:
	var is_pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		is_pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		is_pressed = true

	if not is_pressed:
		return

	if current_state == GameState.WAITING_PRE_STIMULUS:
		# Premature touch registered
		_handle_premature_touch()
	elif current_state == GameState.STIMULUS_ACTIVE and not has_responded_this_trial:
		# Spatial error outside peripheral target
		has_responded_this_trial = true
		var rt_ms: int = Time.get_ticks_msec() - trial_start_ticks_msec
		_response_window_timer.stop()
		_evaluate_response(false, false, false, rt_ms)


func _handle_premature_touch() -> void:
	trial_premature_count += 1
	if cue_label:
		cue_label.text = "Premature tap! Wait until target appears in periphery."
		cue_label.modulate = PeripheralReactionConfig.COLOR_PREMATURE

	# Restart waiting delay with a randomized interval
	var lvl_data := PeripheralReactionConfig.get_level_data(current_level)
	var new_delay: float = rng.randf_range(lvl_data["min_delay"], lvl_data["max_delay"])
	_delay_timer.stop()
	_delay_timer.start(new_delay)


func _on_target_pressed() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	var rt_ms: int = Time.get_ticks_msec() - trial_start_ticks_msec
	_response_window_timer.stop()

	_evaluate_response(true, false, false, rt_ms)


func _on_response_window_timeout() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	var rt_ms: int = int(current_trial_spec["response_window"] * 1000.0)
	_evaluate_response(false, true, true, rt_ms)


func _evaluate_response(is_hit: bool, is_miss: bool, is_timeout: bool, rt_ms: int) -> void:
	current_state = GameState.TRIAL_RESOLVED
	_hide_stimulus()

	var record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 8,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"sector_key": current_trial_spec["sector_key"],
		"sector_label": current_trial_spec["sector_label"],
		"eccentricity_px": current_trial_spec["eccentricity_px"],
		"target_diameter": current_trial_spec["target_diameter"],
		"target_position": current_trial_spec["target_position"],
		"premature_touches": trial_premature_count,
		"is_hit": is_hit,
		"is_miss": is_miss,
		"is_timeout": is_timeout,
		"response_code": "hit" if is_hit else ("timeout" if is_timeout else "spatial_miss"),
		"response_time_ms": rt_ms,
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(record)

	# Visual Feedback
	if is_hit:
		if cue_label:
			cue_label.text = "Registered %s: %d ms" % [current_trial_spec["sector_label"], rt_ms]
			cue_label.modulate = PeripheralReactionConfig.COLOR_HIT
	elif is_timeout:
		if cue_label:
			cue_label.text = "Time limit expired."
			cue_label.modulate = PeripheralReactionConfig.COLOR_TIMEOUT
	else:
		if cue_label:
			cue_label.text = "Peripheral target missed."
			cue_label.modulate = PeripheralReactionConfig.COLOR_TIMEOUT

	_feedback_timer.start(0.40)


func _proceed_after_feedback() -> void:
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE PROGRESSION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_hide_stimulus()

	# Compile level metrics
	var lvl_trials: Array[Dictionary] = []
	for r in all_trials_raw:
		if r["level"] == current_level:
			lvl_trials.append(r)

	var hit_count := 0
	var sum_rt := 0
	var fastest_rt := 999999
	var slowest_rt := 0

	for r in lvl_trials:
		if r["is_hit"]:
			hit_count += 1
			sum_rt += r["response_time_ms"]
			if r["response_time_ms"] < fastest_rt:
				fastest_rt = r["response_time_ms"]
			if r["response_time_ms"] > slowest_rt:
				slowest_rt = r["response_time_ms"]

	var avg_rt := (float(sum_rt) / float(hit_count)) if hit_count > 0 else 0.0
	var acc_pct := (float(hit_count) / float(lvl_trials.size()) * 100.0) if lvl_trials.size() > 0 else 0.0
	if fastest_rt == 999999:
		fastest_rt = 0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": lvl_trials.size(),
		"hits": hit_count,
		"accuracy_pct": acc_pct,
		"avg_reaction_time_ms": avg_rt,
		"fastest_reaction_time_ms": fastest_rt,
		"slowest_reaction_time_ms": slowest_rt
	}

	if current_level < 3:
		# Show Level Modal
		if level_modal_title:
			level_modal_title.text = "LEVEL %d COMPLETED" % current_level
		if level_modal_stats:
			level_modal_stats.text = "Accuracy: %.0f%%    •    Average RT: %d ms    •    Best: %d ms" % [
				acc_pct,
				int(avg_rt),
				fastest_rt
			]
		if level_modal_btn:
			var next_lvl_name: String = PeripheralReactionConfig.get_level_data(current_level + 1)["name"]
			level_modal_btn.text = "PROCEED TO LEVEL %d: %s" % [current_level + 1, next_lvl_name]

		if level_modal:
			level_modal.visible = true
	else:
		_finish_full_module()


func _on_proceed_next_level_pressed() -> void:
	if level_modal:
		level_modal.visible = false
	_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED

	var total_trials: int = all_trials_raw.size()
	var total_hits := 0
	var total_premature := 0
	var total_misses := 0
	var sum_rt := 0
	var overall_fastest := 999999
	var overall_slowest := 0

	# Performance by peripheral location/sector
	var sector_stats: Dictionary = {}

	for r in all_trials_raw:
		total_premature += r.get("premature_touches", 0)
		var skey: String = r.get("sector_key", "unknown")
		var slabel: String = r.get("sector_label", skey)

		if not sector_stats.has(skey):
			sector_stats[skey] = {
				"label": slabel,
				"trials": 0,
				"hits": 0,
				"sum_rt": 0,
				"avg_rt_ms": 0.0
			}

		sector_stats[skey]["trials"] += 1

		if r["is_hit"]:
			total_hits += 1
			sector_stats[skey]["hits"] += 1
			sector_stats[skey]["sum_rt"] += r["response_time_ms"]
			sum_rt += r["response_time_ms"]
			if r["response_time_ms"] < overall_fastest:
				overall_fastest = r["response_time_ms"]
			if r["response_time_ms"] > overall_slowest:
				overall_slowest = r["response_time_ms"]
		else:
			total_misses += 1

	for skey in sector_stats.keys():
		var h: int = sector_stats[skey]["hits"]
		sector_stats[skey]["avg_rt_ms"] = (float(sector_stats[skey]["sum_rt"]) / float(h)) if h > 0 else 0.0

	var overall_avg_rt := (float(sum_rt) / float(total_hits)) if total_hits > 0 else 0.0
	var overall_acc := (float(total_hits) / float(total_trials) * 100.0) if total_trials > 0 else 0.0
	if overall_fastest == 999999:
		overall_fastest = 0

	var full_summary := {
		"module_id": 8,
		"module_name": "PERIPHERAL REACTION",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"hits": total_hits,
		"premature_touches": total_premature,
		"misses": total_misses,
		"accuracy_percentage": overall_acc,
		"average_reaction_time_ms": overall_avg_rt,
		"fastest_reaction_time_ms": overall_fastest,
		"slowest_reaction_time_ms": overall_slowest,
		"sector_performance": sector_stats,
		"level_summaries": level_summaries,
		"trial_log": all_trials_raw
	}

	AssessmentManager.record_module_result(8, full_summary)

	if module_modal_summary:
		module_modal_summary.text = "Overall Accuracy: %.0f%%  •  Avg RT: %d ms  •  Best: %d ms  •  Slowest: %d ms\nHits: %d  |  Misses: %d  |  Premature: %d\nAll 3 levels completed successfully. Results saved to participant session." % [
			overall_acc,
			int(overall_avg_rt),
			overall_fastest,
			overall_slowest,
			total_hits,
			total_misses,
			total_premature
		]

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_9_pressed() -> void:
	if module_continue_btn:
		module_continue_btn.disabled = true
	SceneManager.goto_module_9()


func _on_exit_requested() -> void:
	SceneManager.goto_welcome()

