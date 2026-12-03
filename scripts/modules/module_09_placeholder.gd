# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_09_placeholder.gd
# Description: Clearly Labelled Temporary Placeholder for Module 09
# ==============================================================================
extends Control

@onready var timer_label: Label = %TimerLabel
@onready var back_btn: Button = %BackBtn
@onready var exit_btn: Button = %ExitBtn
@onready var return_welcome_btn: Button = %ReturnWelcomeBtn
@onready var back_to_m8_btn: Button = %BackToM8Btn


func _ready() -> void:
	_update_timer_display()
	AssessmentManager.timer_tick.connect(_on_timer_tick)

	if back_btn:
		back_btn.pressed.connect(_on_back_to_m8_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_return_welcome_pressed)
	if return_welcome_btn:
		return_welcome_btn.pressed.connect(_on_return_welcome_pressed)
	if back_to_m8_btn:
		back_to_m8_btn.pressed.connect(_on_back_to_m8_pressed)


func _on_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_to_m8_pressed() -> void:
	# Return to Module 8 gameplay while preserving session data
	SceneManager.goto_module_8_game()


func _on_return_welcome_pressed() -> void:
	SceneManager.goto_welcome()

