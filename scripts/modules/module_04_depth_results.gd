# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_04_depth_results.gd
# Description: Results Screen for Module 4: Near-Far Quickness (11-Level Protocol)
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var highest_level_val: Label = %HighestLevelValue
@onready var accuracy_val: Label = %AccuracyValue
@onready var reaction_val: Label = %ReactionValue
@onready var errors_val: Label = %ErrorsValue
@onready var duration_val: Label = %DurationValue
@onready var method_note_lbl: Label = %MethodNoteLabel
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(3)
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
		"NEAR-FAR QUICKNESS HELP",
		"Summary of your recorded 11-level Near-Far Quickness performance. Assessment stops after two consecutive failures at any level."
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
	var res: Dictionary = AssessmentManager.get_module_result(4)
	if res.is_empty():
		if highest_level_val:
			highest_level_val.text = "No formal data recorded"
		return

	var hi_lvl := int(res.get("highest_completed_level", 0))
	var max_lvl := int(res.get("max_levels", 11))
	var acc_pct := float(res.get("accuracy_percentage", 0.0))
	var correct_cnt := int(res.get("correct_responses", 0))
	var total_sw := int(res.get("total_trials", 0))
	var avg_rt := float(res.get("average_response_time_ms", 0.0))
	var fastest_rt := float(res.get("fastest_response_time_ms", 0.0))
	var slowest_rt := float(res.get("slowest_response_time_ms", 0.0))
	var incorrect_cnt := int(res.get("incorrect_responses", 0))
	var missed_cnt := int(res.get("missed_responses", 0))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))
	var stop_reason := str(res.get("stopping_reason", ""))

	if highest_level_val:
		highest_level_val.text = "Level %d / %d" % [hi_lvl, max_lvl]
	if accuracy_val:
		accuracy_val.text = "%.1f%%  (%d / %d switches)" % [acc_pct, correct_cnt, total_sw]
	if reaction_val:
		if correct_cnt > 0:
			reaction_val.text = "%d ms avg  (Fastest %d ms • Slowest %d ms)" % [int(roundf(avg_rt)), int(roundf(fastest_rt)), int(roundf(slowest_rt))]
		else:
			reaction_val.text = "N/A"
	if errors_val:
		errors_val.text = "%d total  (%d wrong target • %d timed out)" % [incorrect_cnt + missed_cnt, incorrect_cnt, missed_cnt]
	if duration_val:
		var mins := int(formal_sec) / 60
		var secs := fmod(formal_sec, 60.0)
		duration_val.text = "%d:%04.1f  (%.1f s formal test)" % [mins, secs, formal_sec]
	if method_note_lbl and not stop_reason.is_empty():
		method_note_lbl.text = "%s  •  3 unscored practice switches excluded." % stop_reason


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_4_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_5_instruction()
