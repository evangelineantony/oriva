# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_06_mot_intro.gd
# Description: Module 6 Introduction Controller (Multiple Object Tracking)
# ==============================================================================
extends Control

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var home_btn: Button = %HomeBtn
@onready var back_btn: Button = %BackBtn
@onready var start_btn: Button = %StartBtn
@onready var next_module_btn: Button = get_node_or_null("%NextModuleBtn")
@onready var timer_label: Label = get_node_or_null("%TimerLabel")
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(5)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_setup_buttons()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"MULTIPLE OBJECT TRACKING HELP",
		"Watch the highlighted Sriracha Red target spheres, keep tracking them mentally after all spheres turn identical Juniper Velvet and move smoothly, then select the original target spheres when movement stops."
	)
	if start_btn:
		start_btn.grab_focus()


func _setup_buttons() -> void:
	if next_module_btn:
		next_module_btn.disabled = not AssessmentManager.has_module_result(6)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if next_module_btn:
		next_module_btn.pressed.connect(_on_next_module_pressed)
	if start_btn:
		start_btn.pressed.connect(_on_start_pressed)


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if back_btn:
		back_btn.disabled = true
	SceneManager.goto_module_5_results() if AssessmentManager.has_module_result(5) else SceneManager.goto_module_5_instruction()


func _on_next_module_pressed() -> void:
	if not AssessmentManager.has_module_result(6) or _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_7_instruction()


func _on_start_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if start_btn:
		start_btn.disabled = true
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()
	SceneManager.goto_module_6_demo()
