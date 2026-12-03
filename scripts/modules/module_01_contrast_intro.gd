# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_contrast_intro.gd
# Description: Module 1 Introduction Screen Controller (Visual Clarity)
# Sequence:    Intro -> Animated Demonstration -> Practice (3) -> Formal -> Results
# ==============================================================================
extends Control

@onready var home_btn: Button = %HomeBtn
@onready var exit_btn: Button = %ExitBtn
@onready var next_module_btn: Button = %NextModuleBtn
@onready var start_btn: Button = %StartBtn
@onready var sequence_notice_label: Label = %SequenceNoticeLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(0)
	if AssessmentManager.is_timer_active():
		AssessmentManager.pause_assessment_timer()

	_setup_buttons()
	_connect_signals()
	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "VISUAL CLARITY HELP", "Identify the direction of the gap in the dark ring (Up, Down, Left, or Right).")
	start_btn.grab_focus()


func _setup_buttons() -> void:
	# Enforce sequential completion: unlock Next Module only after Module 1 result is recorded
	var completed := AssessmentManager.has_module_result(1)
	next_module_btn.disabled = not completed
	next_module_btn.tooltip_text = "Proceed to Module 2" if completed else "Complete Module 1 before continuing."
	if sequence_notice_label:
		sequence_notice_label.visible = false


func _connect_signals() -> void:
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)
	if next_module_btn:
		next_module_btn.pressed.connect(_on_next_module_pressed)
	if start_btn:
		start_btn.pressed.connect(_on_start_pressed)


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_assessment_intro()


func _on_exit_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_next_module_pressed() -> void:
	if AssessmentManager.has_module_result(1):
		if _is_navigating:
			return
		_is_navigating = true
		SceneManager.goto_module_2_instruction()
		return

	if sequence_notice_label:
		sequence_notice_label.text = "Complete Module 1 before proceeding."
		sequence_notice_label.visible = true


func _on_start_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	start_btn.disabled = true
	start_btn.text = "STARTING..."

	# Start global 25-minute timer as Module 1 (~2:30 target budget) begins
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	SceneManager.goto_module_1_demo()
