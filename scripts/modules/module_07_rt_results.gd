# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_07_rt_results.gd
# Description: Results Screen for Module 7: Reaction Time
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var avg_rt_val: Label = %AvgRtValue
@onready var trial1_val: Label = %Trial1Value
@onready var trial2_val: Label = %Trial2Value
@onready var trial3_val: Label = %Trial3Value
@onready var errors_val: Label = %ErrorsValue
@onready var duration_val: Label = %DurationValue
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(6)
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
		"REACTION TIME HELP",
		"Summary of your measured Reaction Time across the 3 formal trials. Practice responses are excluded. Select Continue to proceed to Module 8."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _format_trial_rt(val: float, log: Array, idx: int) -> String:
	if val >= 0.0:
		return "%d ms" % int(roundf(val))
	if idx < log.size():
		var code := str(log[idx].get("outcome", ""))
		if code == "MISS_TIMEOUT":
			return "Missed (Timeout)"
		return "Incorrect Ring"
	return "N/A"


func _populate_results() -> void:
	var res: Dictionary = AssessmentManager.get_module_result(7)
	if res.is_empty():
		if avg_rt_val:
			avg_rt_val.text = "No formal data recorded"
		return

	var valid_cnt := int(res.get("valid_responses", 0))
	var avg_rt := float(res.get("average_reaction_time_ms", 0.0))
	var t1 := float(res.get("trial_1_rt_ms", -1.0))
	var t2 := float(res.get("trial_2_rt_ms", -1.0))
	var t3 := float(res.get("trial_3_rt_ms", -1.0))
	var log: Array = res.get("trial_log", [])
	var early := int(res.get("early_lifts", 0))
	var wrong := int(res.get("wrong_ring_taps", 0))
	var missed := int(res.get("missed_responses", 0))
	var total_err := int(res.get("total_errors_and_misses", early + wrong + missed))
	var formal_sec := float(res.get("formal_duration_sec", 0.0))

	if avg_rt_val:
		avg_rt_val.text = "%d ms" % int(roundf(avg_rt)) if valid_cnt > 0 else "N/A"
	if trial1_val:
		trial1_val.text = _format_trial_rt(t1, log, 0)
	if trial2_val:
		trial2_val.text = _format_trial_rt(t2, log, 1)
	if trial3_val:
		trial3_val.text = _format_trial_rt(t3, log, 2)
	if errors_val:
		errors_val.text = "%d total  (%d early/wrong • %d missed)" % [total_err, early + wrong, missed]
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
	SceneManager.goto_module_7_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_8_instruction()
