# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_05_span_results.gd
# Description: Results Screen for Module 5: Perception Span (3x3 -> 9x9 Protocol)
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var accuracy_val: Label = %AccuracyValue
@onready var items_val: Label = %ItemsValue
@onready var span_perf_val: Label = %LevelBreakdownValue
@onready var avg_rt_val: Label = %AvgRtValue
@onready var duration_val: Label = %DurationValue
@onready var method_note_lbl: Label = %MethodNoteLabel
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(4)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_populate_results()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"PERCEPTION SPAN HELP",
		"Summary of your recorded Perception Span metrics across expanding 3x3 to 9x9 grids (up to 81 positions)."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _populate_results() -> void:
	var res: Dictionary = AssessmentManager.get_module_result(5)
	if res.is_empty():
		if accuracy_val:
			accuracy_val.text = "No formal data recorded"
		return

	var acc_pct := float(res.get("accuracy_percentage", 0.0))
	var hits := int(res.get("correct_recalled", 0))
	var total_items := int(res.get("total_target_items", 0))
	var fa := int(res.get("incorrect_recalled", 0))
	var omissions := int(res.get("omitted_items", 0))
	var avg_rt := float(res.get("average_response_time_ms", 0.0))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))
	var peak_lvl := int(res.get("peak_level_reached", 1))
	var peak_dim := int(res.get("peak_grid_dimension", 3))
	var peak_pos := int(res.get("peak_possible_positions", 9))
	var max_span := int(res.get("max_span_recalled", 0))
	var total_trials := int(res.get("total_trials", 7))
	var extra_trials := int(res.get("additional_trials_added", 0))

	if accuracy_val:
		accuracy_val.text = "%d / %d positions  (%.1f%%)" % [hits, total_items, acc_pct]
	if items_val:
		items_val.text = "%d False Alarms  •  %d Omissions" % [fa, omissions]
	if span_perf_val:
		span_perf_val.text = "Level %d / 7 (%dx%d = %d pos)  •  Max Exact Span: %d" % [peak_lvl, peak_dim, peak_dim, peak_pos, max_span]
	if avg_rt_val:
		avg_rt_val.text = "%d ms per trial" % int(roundf(avg_rt)) if total_trials > 0 else "N/A"
	if duration_val:
		var mins := int(formal_sec) / 60
		var secs := fmod(formal_sec, 60.0)
		duration_val.text = "%d:%04.1f  (%d formal trials)" % [mins, secs, total_trials]
	if method_note_lbl:
		var ext_txt := "7 base + %d slower-than-mean extension trial(s)" % extra_trials if extra_trials > 0 else "7 base formal trials (slower-than-mean extension not triggered)"
		method_note_lbl.text = "%s  •  3 unscored practice trials excluded." % ext_txt


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_5_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_6_instruction()
