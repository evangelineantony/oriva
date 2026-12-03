# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_06_mot_results.gd
# Description: Results Screen for Module 6: Multiple Object Tracking
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var accuracy_val: Label = %AccuracyValue
@onready var tracked_val: Label = %TrackedValue
@onready var incorrect_val: Label = %IncorrectValue
@onready var level_val: Label = %LevelValue
@onready var avg_rt_val: Label = %AvgRtValue
@onready var duration_val: Label = %DurationValue
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(5)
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
		"MULTIPLE OBJECT TRACKING HELP",
		"Summary of your recorded Multiple Object Tracking performance across adaptive Levels 1-6. Select Continue to proceed to Module 7."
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
	var res: Dictionary = AssessmentManager.get_module_result(6)
	if res.is_empty():
		if accuracy_val:
			accuracy_val.text = "No formal data recorded"
		return

	var acc_pct := float(res.get("accuracy_percentage", 0.0))
	var hits := int(res.get("correct_tracked", 0))
	var total_t := int(res.get("total_target_items", 0))
	var fa := int(res.get("incorrect_selected", 0))
	var om := int(res.get("omitted_targets", 0))
	var lvl_reached := int(res.get("difficulty_level_reached", 1))
	var avg_rt := float(res.get("average_response_time_ms", 0.0))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))

	if accuracy_val:
		accuracy_val.text = "%.1f%%" % acc_pct
	if tracked_val:
		tracked_val.text = "%d of %d objects" % [hits, total_t]
	if incorrect_val:
		incorrect_val.text = "%d incorrect selections  •  %d missed" % [fa, om]
	var max_lvl := int(res.get("max_possible_level", MultipleObjectTrackingConfig.MAX_LEVEL))
	var final_lvl := int(res.get("final_level", lvl_reached))
	if level_val:
		level_val.text = "Peak Level %d / %d  (Final: L%d)" % [lvl_reached, max_lvl, final_lvl]
	if avg_rt_val:
		avg_rt_val.text = "%d ms per trial" % int(roundf(avg_rt)) if int(res.get("total_trials", 0)) > 0 else "N/A"
	if duration_val:
		var mins := int(formal_sec) / 60
		var secs := fmod(formal_sec, 60.0)
		duration_val.text = "%d:%04.1f  (%.1f s formal test)" % [mins, secs, formal_sec]


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_6_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_7_instruction()
