# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_contrast_demo.gd
# Description: Phase 1 – Animated Demonstration for Module 2: Contrast Sensitivity
# ==============================================================================
extends Control

const DEMO_STEPS := [
	{"slot": 1, "delta": 0.195, "dist_delta": 0.022, "caption": "Clear ring contrast vs. faint distractors"},
	{"slot": 0, "delta": 0.070, "dist_delta": 0.022, "caption": "Medium ring contrast • inspect carefully"},
	{"slot": 3, "delta": 0.022, "dist_delta": 0.010, "caption": "Subtle threshold contrast difference"}
]

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

@onready var c_top: ContrastCircleButton = %DemoTop
@onready var c_right: ContrastCircleButton = %DemoRight
@onready var c_bottom: ContrastCircleButton = %DemoBottom
@onready var c_left: ContrastCircleButton = %DemoLeft

var _demo_budget: float = Module2ContrastConfig.BUDGET_DEMO_SEC
var _step_idx: int = 0
var _elapsed: float = 0.0
var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(1)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_connect_signals()
	_update_timer_display()
	_apply_demo_step(0, false)

	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "CONTRAST SENSITIVITY HELP", "Inspect all four concentric patterns and select the circle with clearer ring contrast.")
	continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _process(delta: float) -> void:
	if _is_navigating:
		return
	_demo_budget = maxf(0.0, _demo_budget - delta)
	if demo_budget_label:
		demo_budget_label.text = "0:%02d" % int(ceilf(_demo_budget))

	_elapsed += delta
	if _elapsed >= 2.4:
		_elapsed = 0.0
		_step_idx = (_step_idx + 1) % DEMO_STEPS.size()
		_apply_demo_step(_step_idx, false)
	elif _elapsed >= 0.95:
		_apply_demo_step(_step_idx, true)


func _apply_demo_step(idx: int, selected_feedback: bool) -> void:
	var cfg: Dictionary = DEMO_STEPS[idx]
	var target_slot: int = int(cfg["slot"])
	var d: float = float(cfg["delta"])
	var d_dist: float = float(cfg["dist_delta"])
	var circles := [c_top, c_right, c_bottom, c_left]

	for i in range(circles.size()):
		var btn: ContrastCircleButton = circles[i]
		if not btn:
			continue
		var is_tgt := (i == target_slot)
		btn.configure_stimulus(is_tgt, Module2ContrastConfig.BASE_DISC_LUMINANCE, d if is_tgt else d_dist)
		if selected_feedback and is_tgt:
			btn.set_feedback(ContrastCircleButton.FeedbackState.INCORRECT) # Sriracha Red highlight ring

	if demo_caption:
		demo_caption.text = str(cfg["caption"]) + ("  •  Selected!" if selected_feedback else "")


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_2_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "LOADING PRACTICE..."
	SceneManager.goto_module_2_game()
