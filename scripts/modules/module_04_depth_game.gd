# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_04_depth_game.gd
# Description: Active Gameplay Controller for Module 4: Near-Far Quickness (11 Levels)
#              Phase 2: 3 unscored practice switches -> transition notice ->
#              Phase 3: 11-level progressive dual-plane (FAR/NEAR) switching test ->
#              Stops after two consecutive failures at any level -> Results.
# ==============================================================================
extends Control

enum Phase {
	PRACTICE,
	PRACTICE_TRANSITION,
	FORMAL_TEST,
	LEVEL_MODAL,
	COMPLETED
}

const PRACTICE_TRIAL_COUNT := 3
const PRACTICE_BUDGET_SEC := 25.0
const PRACTICE_RESPONSE_WINDOW := 2.8
const PRACTICE_ITI_SEC := 0.45
const PRACTICE_TRANSITION_SEC := 1.4
const FEEDBACK_HOLD_PRACTICE := 0.40
const FEEDBACK_HOLD_FORMAL := 0.22

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var budget_label: Label = %BudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var level_info_label: Label = %DisparityInfoLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var cue_prompt_label: Label = %CuePromptLabel
@onready var feedback_label: Label = %FeedbackLabel

@onready var far_plane_arena: Control = %FarPlaneArena
@onready var near_plane_arena: Control = %NearPlaneArena

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var level_modal: PanelContainer = %LevelModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var _rng := RandomNumberGenerator.new()

# Practice (excluded from formal score)
var _practice_completed: int = 0
var _practice_sequence: Array[Dictionary] = []
var _practice_log: Array[Dictionary] = []

# Formal 11-level progression & 2-consecutive-failures stopping rule
var current_level: int = 1
var highest_completed_level: int = 0
var _consecutive_failures_at_level: int = 0
var _level_sequence: Array[Dictionary] = []
var _switch_idx: int = 0
var _level_attempt_log: Array[Dictionary] = []
var _formal_log: Array[Dictionary] = []
var level_summaries: Dictionary = {}
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0
var _stopping_reason: String = "Completed all 11 levels"

# Active switch state
var _active_switch_spec: Dictionary = {}
var _switch_active: bool = false
var _switch_locked: bool = false
var _in_iti: bool = false
var _switch_start_msec: int = 0
var _far_buttons: Array[Button] = []
var _near_buttons: Array[Button] = []
var _pending_retry_same_level: bool = false
var _is_paused: bool = false
var _paused_by_utility: bool = false

var _iti_timer: Timer
var _response_timer: Timer
var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls

var _style_far_idle: StyleBoxFlat
var _style_near_idle: StyleBoxFlat
var _style_target_active: StyleBoxFlat
var _style_hit_correct: StyleBoxFlat
var _style_hit_error: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(3)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_build_tile_styles()
	_setup_timers()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"NEAR-FAR QUICKNESS HELP",
		"Touch each illuminated target cleanly as it switches between the upper FAR horizon plane and lower NEAR foreground plane. Two consecutive failures at any level end the assessment."
	)
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	call_deferred("_begin_practice_phase")


func _make_tile_style(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w
	s.border_color = border
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_right = radius
	s.corner_radius_bottom_left = radius
	s.shadow_size = 0
	return s


func _build_tile_styles() -> void:
	_style_far_idle = _make_tile_style(Color(0.207843, 0.282353, 0.239216, 0.14), Color(0.207843, 0.282353, 0.239216, 0.48), 2, 3)
	_style_near_idle = _make_tile_style(Color(0.207843, 0.282353, 0.239216, 0.14), Color(0.207843, 0.282353, 0.239216, 0.58), 2, 5)
	_style_target_active = _make_tile_style(Color(0.85098, 0.294118, 0.207843, 1.0), Color(0.141176, 0.196078, 0.164706, 1.0), 3, 4)
	_style_hit_correct = _make_tile_style(Color(0.207843, 0.282353, 0.239216, 1.0), Color(0.945098, 0.898039, 0.807843, 1.0), 3, 4)
	_style_hit_error = _make_tile_style(Color(0.55, 0.16, 0.12, 1.0), Color(0.945098, 0.898039, 0.807843, 0.9), 3, 4)


func _setup_timers() -> void:
	_iti_timer = Timer.new()
	_iti_timer.one_shot = true
	_iti_timer.timeout.connect(_on_iti_timeout)
	add_child(_iti_timer)

	_response_timer = Timer.new()
	_response_timer.one_shot = true
	_response_timer.timeout.connect(_on_response_window_timeout)
	add_child(_response_timer)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.timeout.connect(_on_feedback_timeout)
	add_child(_feedback_timer)

	_transition_timer = Timer.new()
	_transition_timer.one_shot = true
	_transition_timer.timeout.connect(_on_transition_timeout)
	add_child(_transition_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if far_plane_arena:
		far_plane_arena.resized.connect(_layout_plane_tiles)
	if near_plane_arena:
		near_plane_arena.resized.connect(_layout_plane_tiles)
	if back_btn:
		back_btn.pressed.connect(func(): SceneManager.goto_module_4_instruction())
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(func(): SceneManager.goto_module_4_instruction())
	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_level_modal_btn_pressed)


func _process(delta: float) -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		return
	if current_phase == Phase.PRACTICE:
		_phase_elapsed_sec += delta
		_update_budget_display()
	elif current_phase == Phase.FORMAL_TEST:
		_formal_duration_sec += delta
		_update_budget_display()


func _begin_practice_phase() -> void:
	current_phase = Phase.PRACTICE
	_practice_completed = 0
	_practice_log.clear()
	_formal_log.clear()
	_level_attempt_log.clear()
	level_summaries.clear()
	highest_completed_level = 0
	_consecutive_failures_at_level = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0

	_practice_sequence = [
		{"switch_index": 0, "plane": OrivaNearFarConfig.PLANE_FAR, "slot_index": 1, "glyph": "E", "is_far": true},
		{"switch_index": 1, "plane": OrivaNearFarConfig.PLANE_NEAR, "slot_index": 2, "glyph": "H", "is_far": false},
		{"switch_index": 2, "plane": OrivaNearFarConfig.PLANE_FAR, "slot_index": 0, "glyph": "V", "is_far": true}
	]

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	_rebuild_plane_tiles(1)
	_start_iti_for_next_switch()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	current_level = 1
	highest_completed_level = 0
	_consecutive_failures_at_level = 0
	_formal_log.clear()
	level_summaries.clear()
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_stopping_reason = "Completed all 11 levels"

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	_start_level(1)


func _start_level(level: int) -> void:
	current_level = level
	_switch_idx = 0
	_level_attempt_log.clear()
	_pending_retry_same_level = false
	_level_sequence = OrivaNearFarConfig.generate_level_sequence(level, _rng)
	_rebuild_plane_tiles(level)
	_start_iti_for_next_switch()


func _rebuild_plane_tiles(level: int) -> void:
	for b in _far_buttons:
		if is_instance_valid(b):
			b.queue_free()
	for b in _near_buttons:
		if is_instance_valid(b):
			b.queue_free()
	_far_buttons.clear()
	_near_buttons.clear()

	var cfg := OrivaNearFarConfig.get_level_data(level)
	var slots: int = int(cfg["slots_per_plane"])
	var far_px: float = float(cfg["far_tile_px"])
	var near_px: float = float(cfg["near_tile_px"])

	for i in range(slots):
		var fb := _create_plane_button(OrivaNearFarConfig.PLANE_FAR, i, far_px, true)
		far_plane_arena.add_child(fb)
		_far_buttons.append(fb)

		var nb := _create_plane_button(OrivaNearFarConfig.PLANE_NEAR, i, near_px, false)
		near_plane_arena.add_child(nb)
		_near_buttons.append(nb)

	_layout_plane_tiles()


func _create_plane_button(plane: String, slot_idx: int, tile_px: float, is_far: bool) -> Button:
	var btn := Button.new()
	btn.name = "%sTile_%d" % [plane, slot_idx]
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(tile_px, tile_px)
	btn.size = Vector2(tile_px, tile_px)
	btn.add_theme_font_size_override("font_size", int(roundf(tile_px * 0.44)))
	btn.text = OrivaNearFarConfig.OPTOTYPES[(slot_idx + (0 if is_far else 2)) % OrivaNearFarConfig.OPTOTYPES.size()]
	btn.pressed.connect(_on_tile_pressed.bind(plane, slot_idx, btn))
	_apply_tile_appearance(btn, _style_far_idle if is_far else _style_near_idle, Color(0.207843, 0.282353, 0.239216, 0.50))
	return btn


func _apply_tile_appearance(btn: Button, st: StyleBoxFlat, text_col: Color) -> void:
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("disabled", st)
	btn.add_theme_stylebox_override("focus", st)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", text_col)


func _layout_plane_tiles() -> void:
	var lvl := 1 if current_phase == Phase.PRACTICE else current_level
	var cfg := OrivaNearFarConfig.get_level_data(lvl)
	var jitter: float = 0.0 if current_phase == Phase.PRACTICE else float(cfg["y_jitter_px"])

	_layout_row(_far_buttons, far_plane_arena, jitter * 0.55)
	_layout_row(_near_buttons, near_plane_arena, jitter)


func _layout_row(buttons: Array[Button], container: Control, jitter_amp: float) -> void:
	if not container or buttons.is_empty():
		return
	var sz := container.size
	if sz.x <= 20.0 or sz.y <= 20.0:
		return

	var count := buttons.size()
	var span := minf(sz.x * 0.78, float(count - 1) * 300.0)
	var start_x := (sz.x - span) * 0.5
	var step_x := span / float(count - 1) if count > 1 else 0.0
	var cy := sz.y * 0.5

	for i in range(count):
		var b := buttons[i]
		if not is_instance_valid(b):
			continue
		var y_off := 0.0
		if jitter_amp > 0.0:
			y_off = (-jitter_amp if (i % 2 == 0) else jitter_amp)
		var cx := start_x + float(i) * step_x
		b.position = Vector2(cx - b.size.x * 0.5, cy + y_off - b.size.y * 0.5)


func _start_iti_for_next_switch() -> void:
	_stop_trial_timers()
	_switch_active = false
	_switch_locked = false
	_in_iti = true

	_reset_all_tiles_to_idle(true)
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = "Prepare eyes — next near/far focus switch incoming..."

	var iti := PRACTICE_ITI_SEC
	if current_phase == Phase.FORMAL_TEST:
		iti = float(OrivaNearFarConfig.get_level_data(current_level)["inter_trial_interval"])

	_update_hud()
	_iti_timer.start(iti)


func _reset_all_tiles_to_idle(locked: bool) -> void:
	for i in range(_far_buttons.size()):
		var b := _far_buttons[i]
		b.disabled = locked
		b.text = OrivaNearFarConfig.OPTOTYPES[(i + 1) % OrivaNearFarConfig.OPTOTYPES.size()]
		_apply_tile_appearance(b, _style_far_idle, Color(0.207843, 0.282353, 0.239216, 0.45))
	for i in range(_near_buttons.size()):
		var b := _near_buttons[i]
		b.disabled = locked
		b.text = OrivaNearFarConfig.OPTOTYPES[(i + 3) % OrivaNearFarConfig.OPTOTYPES.size()]
		_apply_tile_appearance(b, _style_near_idle, Color(0.207843, 0.282353, 0.239216, 0.48))


func _on_iti_timeout() -> void:
	_in_iti = false
	_present_current_switch()


func _present_current_switch() -> void:
	var resp_win := PRACTICE_RESPONSE_WINDOW
	if current_phase == Phase.PRACTICE:
		_active_switch_spec = _practice_sequence[_practice_completed]
	else:
		_active_switch_spec = _level_sequence[_switch_idx]
		resp_win = float(OrivaNearFarConfig.get_level_data(current_level)["response_window"])

	# Randomize subtle lateral vertical offset between attempts at higher levels
	if current_phase == Phase.FORMAL_TEST and current_level >= 3:
		_randomize_tile_vertical_offsets()

	_reset_all_tiles_to_idle(false)
	var plane := str(_active_switch_spec["plane"])
	var slot := int(_active_switch_spec["slot_index"])
	var glyph := str(_active_switch_spec["glyph"])

	var target_arr := _far_buttons if plane == OrivaNearFarConfig.PLANE_FAR else _near_buttons
	if slot >= 0 and slot < target_arr.size():
		var target_btn := target_arr[slot]
		target_btn.text = glyph
		_apply_tile_appearance(target_btn, _style_target_active, Color(0.980392, 0.956863, 0.909804, 1.0))

	if cue_prompt_label:
		cue_prompt_label.text = "TOUCH ACTIVE %s TARGET [%s]" % [plane, glyph]

	_switch_active = true
	_switch_locked = false
	_switch_start_msec = Time.get_ticks_msec()
	_response_timer.start(resp_win)
	_update_hud()


func _randomize_tile_vertical_offsets() -> void:
	var cfg := OrivaNearFarConfig.get_level_data(current_level)
	var amp := float(cfg["y_jitter_px"])
	for row_pair in [[_far_buttons, far_plane_arena, amp * 0.55], [_near_buttons, near_plane_arena, amp]]:
		var btns: Array = row_pair[0]
		var arena: Control = row_pair[1]
		var j_amp: float = float(row_pair[2])
		if not arena or arena.size.y <= 20.0:
			continue
		var cy := arena.size.y * 0.5
		for b in btns:
			if is_instance_valid(b):
				var dy := _rng.randf_range(-j_amp, j_amp)
				b.position.y = clampf(cy + dy - b.size.y * 0.5, 6.0, arena.size.y - b.size.y - 6.0)


func _on_tile_pressed(plane: String, slot_idx: int, btn: Button) -> void:
	if not _switch_active or _switch_locked or _is_paused:
		return
	if current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST:
		return

	_response_timer.stop()
	_switch_active = false
	_switch_locked = true
	var rt_ms := float(Time.get_ticks_msec() - _switch_start_msec)
	var expected_plane := str(_active_switch_spec["plane"])
	var expected_slot := int(_active_switch_spec["slot_index"])
	var is_correct := (plane == expected_plane and slot_idx == expected_slot)
	_record_switch_outcome(is_correct, false, rt_ms, "CORRECT" if is_correct else "INCORRECT_TARGET", btn)


func _on_response_window_timeout() -> void:
	if not _switch_active or _switch_locked or _is_paused:
		return
	_switch_active = false
	_switch_locked = true
	var resp_win := PRACTICE_RESPONSE_WINDOW if current_phase == Phase.PRACTICE else float(OrivaNearFarConfig.get_level_data(current_level)["response_window"])
	_record_switch_outcome(false, true, resp_win * 1000.0, "MISS_TIMEOUT", null)


func _record_switch_outcome(is_correct: bool, is_missed: bool, rt_ms: float, outcome: String, clicked_btn: Button) -> void:
	for b in _far_buttons + _near_buttons:
		b.disabled = true

	var expected_plane := str(_active_switch_spec["plane"])
	var expected_slot := int(_active_switch_spec["slot_index"])
	var target_arr := _far_buttons if expected_plane == OrivaNearFarConfig.PLANE_FAR else _near_buttons
	if expected_slot >= 0 and expected_slot < target_arr.size():
		_apply_tile_appearance(target_arr[expected_slot], _style_hit_correct, Color(0.980392, 0.956863, 0.909804, 1.0))

	if clicked_btn and not is_correct:
		_apply_tile_appearance(clicked_btn, _style_hit_error, Color(0.980392, 0.956863, 0.909804, 1.0))

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial": _practice_completed,
			"plane": expected_plane,
			"is_correct": is_correct,
			"is_missed": is_missed,
			"outcome": outcome,
			"rt_ms": rt_ms
		})
		if feedback_label:
			feedback_label.text = "Practice Good!" if is_correct else ("Time limit reached — look for the red tile" if is_missed else "Tap the highlighted Sriracha Red tile")
		_feedback_timer.start(FEEDBACK_HOLD_PRACTICE)
	else:
		var entry := {
			"level": current_level,
			"attempt": _consecutive_failures_at_level + 1,
			"switch": _switch_idx + 1,
			"plane": expected_plane,
			"is_correct": is_correct,
			"is_missed": is_missed,
			"outcome": outcome,
			"response_time_ms": rt_ms
		}
		_level_attempt_log.append(entry)
		_formal_log.append(entry)
		if feedback_label:
			if is_correct:
				feedback_label.text = "%s Hit (%d ms)" % [expected_plane, int(roundf(rt_ms))]
			elif is_missed:
				feedback_label.text = "Missed (Time Limit)"
			else:
				feedback_label.text = "Wrong Target"
		_feedback_timer.start(FEEDBACK_HOLD_FORMAL)

	_update_hud()


func _on_feedback_timeout() -> void:
	if current_phase == Phase.PRACTICE:
		if _practice_completed >= PRACTICE_TRIAL_COUNT:
			_enter_practice_transition()
		else:
			_start_iti_for_next_switch()
		return

	if current_phase == Phase.FORMAL_TEST:
		_switch_idx += 1
		if _switch_idx < _level_sequence.size():
			_start_iti_for_next_switch()
		else:
			_evaluate_level_attempt()


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	_stop_trial_timers()
	_reset_all_tiles_to_idle(true)
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = ""
	if transition_modal:
		transition_modal.visible = true
	_update_hud()
	_transition_timer.start(PRACTICE_TRANSITION_SEC)


func _on_transition_timeout() -> void:
	_begin_formal_phase()


func _evaluate_level_attempt() -> void:
	_stop_trial_timers()
	_reset_all_tiles_to_idle(true)

	var cfg := OrivaNearFarConfig.get_level_data(current_level)
	var req_correct := int(cfg["required_correct"])
	var total_sw := _level_attempt_log.size()
	var correct_cnt := 0
	var total_rt := 0.0

	for t in _level_attempt_log:
		if bool(t["is_correct"]):
			correct_cnt += 1
			total_rt += float(t["response_time_ms"])

	var passed := (correct_cnt >= req_correct)
	var acc := (float(correct_cnt) / float(total_sw) * 100.0) if total_sw > 0 else 0.0
	var avg_rt := (total_rt / float(correct_cnt)) if correct_cnt > 0 else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"passed": passed,
		"attempts_used": _consecutive_failures_at_level + 1,
		"switches": total_sw,
		"correct": correct_cnt,
		"accuracy_pct": acc,
		"avg_rt_ms": avg_rt
	}

	if passed:
		highest_completed_level = maxi(highest_completed_level, current_level)
		_consecutive_failures_at_level = 0
		if current_level >= OrivaNearFarConfig.TOTAL_LEVELS:
			_stopping_reason = "Completed all 11 levels"
			_finish_formal_assessment()
			return

		current_phase = Phase.LEVEL_MODAL
		_pending_retry_same_level = false
		var next_lvl := current_level + 1
		var next_cfg := OrivaNearFarConfig.get_level_data(next_lvl)
		if level_modal_title:
			level_modal_title.text = "LEVEL %d / %d CLEARED" % [current_level, OrivaNearFarConfig.TOTAL_LEVELS]
		if level_modal_stats:
			level_modal_stats.text = "Accuracy: %.0f%% (%d/%d switches)  •  Avg RT: %d ms\nNext: Level %d (%s)  •  %.2fs Window  •  %d Positions/Plane" % [
				acc, correct_cnt, total_sw, int(roundf(avg_rt)),
				next_lvl, str(next_cfg["tier"]), float(next_cfg["response_window"]), int(next_cfg["slots_per_plane"])
			]
		if level_modal_btn:
			level_modal_btn.text = "PROCEED TO LEVEL %d" % next_lvl
			level_modal_btn.grab_focus()
		if level_modal:
			level_modal.visible = true
	else:
		_consecutive_failures_at_level += 1
		if _consecutive_failures_at_level >= OrivaNearFarConfig.MAX_CONSECUTIVE_FAILURES:
			_stopping_reason = "Stopped after 2 consecutive failures at Level %d" % current_level
			_finish_formal_assessment()
			return

		current_phase = Phase.LEVEL_MODAL
		_pending_retry_same_level = true
		if level_modal_title:
			level_modal_title.text = "LEVEL %d INCOMPLETE (ATTEMPT 1)" % current_level
		if level_modal_stats:
			level_modal_stats.text = "Scored %d / %d correct (need %d to advance).\nYou have one remaining attempt at Level %d before the stopping rule triggers." % [
				correct_cnt, total_sw, req_correct, current_level
			]
		if level_modal_btn:
			level_modal_btn.text = "RETRY LEVEL %d" % current_level
			level_modal_btn.grab_focus()
		if level_modal:
			level_modal.visible = true


func _on_level_modal_btn_pressed() -> void:
	if current_phase != Phase.LEVEL_MODAL:
		return
	if level_modal:
		level_modal.visible = false
	current_phase = Phase.FORMAL_TEST
	if _pending_retry_same_level:
		_start_level(current_level)
	else:
		_start_level(current_level + 1)


func _finish_formal_assessment() -> void:
	current_phase = Phase.COMPLETED
	_stop_trial_timers()

	var total_switches := _formal_log.size()
	var correct_cnt := 0
	var incorrect_cnt := 0
	var missed_cnt := 0
	var total_rt := 0.0
	var fastest_rt := INF
	var slowest_rt := 0.0

	for t in _formal_log:
		if bool(t["is_correct"]):
			correct_cnt += 1
			var rt := float(t["response_time_ms"])
			total_rt += rt
			fastest_rt = minf(fastest_rt, rt)
			slowest_rt = maxf(slowest_rt, rt)
		elif bool(t["is_missed"]):
			missed_cnt += 1
		else:
			incorrect_cnt += 1

	var accuracy_pct := (float(correct_cnt) / float(total_switches) * 100.0) if total_switches > 0 else 0.0
	var avg_rt := (total_rt / float(correct_cnt)) if correct_cnt > 0 else 0.0
	if fastest_rt == INF:
		fastest_rt = 0.0

	var summary := {
		"module_id": 4,
		"module_name": "NEAR-FAR QUICKNESS",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"highest_completed_level": highest_completed_level,
		"max_levels": OrivaNearFarConfig.TOTAL_LEVELS,
		"stopping_reason": _stopping_reason,
		"total_trials": total_switches,
		"correct_responses": correct_cnt,
		"incorrect_responses": incorrect_cnt,
		"missed_responses": missed_cnt,
		"total_errors": incorrect_cnt + missed_cnt,
		"accuracy_percentage": accuracy_pct,
		"average_response_time_ms": avg_rt,
		"fastest_response_time_ms": fastest_rt,
		"slowest_response_time_ms": slowest_rt,
		"formal_duration_sec": _formal_duration_sec,
		"practice_trials_excluded": PRACTICE_TRIAL_COUNT,
		"level_summaries": level_summaries.duplicate(true),
		"trial_log": _formal_log.duplicate(true)
	}

	AssessmentManager.record_module_result(4, summary)
	SceneManager.goto_module_4_results()


func _update_hud() -> void:
	if phase_badge_lbl:
		if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
			phase_badge_lbl.text = "PRACTICE"
		else:
			phase_badge_lbl.text = "FORMAL TEST"

	if current_phase == Phase.PRACTICE:
		if trial_counter_label:
			trial_counter_label.text = "Practice Switch %d of %d" % [mini(_practice_completed + 1, PRACTICE_TRIAL_COUNT), PRACTICE_TRIAL_COUNT]
		if level_info_label:
			level_info_label.text = "FAR / NEAR Planes  •  Unscored"
		if progress_bar:
			progress_bar.max_value = PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed
	elif current_phase == Phase.FORMAL_TEST:
		var cfg := OrivaNearFarConfig.get_level_data(current_level)
		if trial_counter_label:
			trial_counter_label.text = "Level %d / %d (%s)  •  Switch %d / %d" % [
				current_level,
				OrivaNearFarConfig.TOTAL_LEVELS,
				str(cfg["tier"]),
				mini(_switch_idx + 1, _level_sequence.size()),
				_level_sequence.size()
			]
		if level_info_label:
			level_info_label.text = "%d Positions/Plane  •  %.2fs Window  •  Failures: %d/2" % [
				int(cfg["slots_per_plane"]),
				float(cfg["response_window"]),
				_consecutive_failures_at_level
			]
		if progress_bar:
			progress_bar.max_value = OrivaNearFarConfig.TOTAL_LEVELS
			progress_bar.value = current_level

	_update_budget_display()


func _update_budget_display() -> void:
	if not budget_label:
		return
	if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
		var rem := maxf(0.0, PRACTICE_BUDGET_SEC - _phase_elapsed_sec)
		budget_label.text = "0:%02d" % int(ceilf(rem))
	else:
		var mins := int(_formal_duration_sec) / 60
		var secs := int(_formal_duration_sec) % 60
		budget_label.text = "%d:%02d" % [mins, secs]


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _stop_trial_timers() -> void:
	for t in [_iti_timer, _response_timer, _feedback_timer, _transition_timer]:
		if t:
			t.stop()


func _on_pause_pressed() -> void:
	if current_phase == Phase.COMPLETED or current_phase == Phase.LEVEL_MODAL:
		return
	_is_paused = true
	_paused_by_utility = false
	AssessmentManager.pause_assessment_timer()
	_stop_trial_timers()
	if pause_modal:
		pause_modal.visible = true
	if resume_btn:
		resume_btn.grab_focus()


func _on_resume_pressed() -> void:
	if not _is_paused:
		return
	_is_paused = false
	_paused_by_utility = false
	if pause_modal:
		pause_modal.visible = false
	AssessmentManager.resume_assessment_timer()
	_resume_after_pause()


func _on_utility_opened() -> void:
	if _is_paused or current_phase == Phase.COMPLETED or current_phase == Phase.LEVEL_MODAL:
		return
	_is_paused = true
	_paused_by_utility = true
	AssessmentManager.pause_assessment_timer()
	_stop_trial_timers()


func _on_utility_closed() -> void:
	if not _paused_by_utility:
		return
	_is_paused = false
	_paused_by_utility = false
	AssessmentManager.resume_assessment_timer()
	_resume_after_pause()


func _resume_after_pause() -> void:
	if current_phase == Phase.PRACTICE_TRANSITION:
		_transition_timer.start(0.4)
	elif _switch_active:
		var win := PRACTICE_RESPONSE_WINDOW if current_phase == Phase.PRACTICE else float(OrivaNearFarConfig.get_level_data(current_level)["response_window"])
		_response_timer.start(win)
	elif _switch_locked or _in_iti:
		_start_iti_for_next_switch()
