# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_clarity_results.gd
# Description: Phase D – Results Screen for Module 1: Visual Clarity
#              Displays actual recorded ORIVA measurements only (no fabricated
#              clinical percentiles or normative population comparisons).
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel

@onready var clarity_score_val: Label = %ClarityScoreValue
@onready var smallest_size_val: Label = %SmallestSizeValue
@onready var accuracy_val: Label = %AccuracyValue
@onready var avg_rt_val: Label = %AvgRtValue
@onready var duration_val: Label = %DurationValue
@onready var method_note_lbl: Label = %MethodNoteLabel
@onready var continue_btn: Button = %ContinueBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(0)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_populate_results()
	_connect_signals()
	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "VISUAL CLARITY HELP", "Summary of your recorded Visual Clarity results. Select Continue for Module 2.")
	_update_timer_display()
	continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _populate_results() -> void:
	var res: Dictionary = AssessmentManager.get_module_result(1)
	if res.is_empty():
		if clarity_score_val:
			clarity_score_val.text = "No formal data recorded"
		return

	var clarity_idx := float(res.get("clarity_score_oriva", 0.0))
	var thresh_px := float(res.get("clarity_threshold_px", 0.0))
	var smallest_px := float(res.get("smallest_reliable_diameter_px", res.get("smallest_correct_diameter_px", -1.0)))
	var nom_arcmin := float(res.get("nominal_gap_arcmin", 0.0))
	var acc_pct := float(res.get("accuracy_percentage", 0.0))
	var correct_cnt := int(res.get("correct", 0))
	var trials_cnt := int(res.get("trials", 0))
	var avg_rt := float(res.get("average_reaction_time_ms", 0.0))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))

	if clarity_score_val:
		clarity_score_val.text = "%.0f / 100  (Threshold: %.1f px)" % [clarity_idx, thresh_px]
	if smallest_size_val:
		if smallest_px > 0.0:
			smallest_size_val.text = "%.1f px diameter (%.1f px gap • ~%.1f' nom.)" % [smallest_px, smallest_px / 5.0, nom_arcmin]
		else:
			smallest_size_val.text = "None identified"
	if accuracy_val:
		accuracy_val.text = "%.1f%%  (%d / %d trials)" % [acc_pct, correct_cnt, trials_cnt]
	if avg_rt_val:
		avg_rt_val.text = "%d ms" % int(roundf(avg_rt)) if trials_cnt > 0 else "N/A"
	if duration_val:
		var mins := int(formal_sec) / 60
		var secs := fmod(formal_sec, 60.0)
		duration_val.text = "%d:%04.1f  (%.1f s actual)" % [mins, secs, formal_sec]
	if method_note_lbl:
		method_note_lbl.text = str(res.get("measurement_note", "ORIVA project measurement (unvalidated adaptive staircase)."))


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_1_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "LOADING MODULE 2..."
	SceneManager.goto_module_2_instruction()
