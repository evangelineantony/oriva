# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_contrast_results.gd
# Description: Results Screen for Module 2: Contrast Sensitivity
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var contrast_score_val: Label = %ContrastScoreValue
@onready var smallest_contrast_val: Label = %SmallestContrastValue
@onready var accuracy_val: Label = %AccuracyValue
@onready var avg_rt_val: Label = %AvgRtValue
@onready var duration_val: Label = %DurationValue
@onready var method_note_lbl: Label = %MethodNoteLabel
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(1)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_populate_results()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "CONTRAST SENSITIVITY HELP", "Summary of your recorded Contrast Sensitivity results. Select Continue for Module 3.")
	continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _populate_results() -> void:
	var res: Dictionary = AssessmentManager.get_module_result(2)
	if res.is_empty():
		if contrast_score_val:
			contrast_score_val.text = "No formal data recorded"
		return

	var score := float(res.get("contrast_score_oriva", 0.0))
	var thresh_log_cs := float(res.get("contrast_threshold", 0.0))
	var smallest_pct := float(res.get("smallest_correct_michelson_pct", -1.0))
	var acc_pct := float(res.get("accuracy_percentage", 0.0))
	var correct_cnt := int(res.get("correct", 0))
	var trials_cnt := int(res.get("trials", 0))
	var avg_rt := float(res.get("average_reaction_time_ms", 0.0))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))

	if contrast_score_val:
		contrast_score_val.text = "%.0f / 100  (%.2f logCS ORIVA)" % [score, thresh_log_cs]
	if smallest_contrast_val:
		smallest_contrast_val.text = "%.1f%% modulation" % smallest_pct if smallest_pct > 0.0 else "None identified"
	if accuracy_val:
		accuracy_val.text = "%.1f%%  (%d / %d trials)" % [acc_pct, correct_cnt, trials_cnt]
	if avg_rt_val:
		avg_rt_val.text = "%d ms" % int(roundf(avg_rt)) if trials_cnt > 0 else "N/A"
	if duration_val:
		var mins := int(formal_sec) / 60
		var secs := fmod(formal_sec, 60.0)
		duration_val.text = "%d:%04.1f  (%.1f s actual)" % [mins, secs, formal_sec]
	if method_note_lbl:
		method_note_lbl.text = str(res.get("measurement_note", "ORIVA project measurement (unvalidated adaptive contrast staircase)."))


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_2_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "LOADING MODULE 3..."
	SceneManager.goto_module_3_instruction()
