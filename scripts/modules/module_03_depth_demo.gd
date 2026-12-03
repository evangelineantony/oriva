# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_03_depth_demo.gd
# Description: Phase 1 – Animated Demonstration for Module 3: Depth Perception
# ==============================================================================
extends Control

const DEMO_STEPS := [
	{"slot": 1, "cue": "CLOSER", "disp": 24.0, "caption": "Target appears CLOSER (+24% depth scale)"},
	{"slot": 2, "cue": "FARTHER", "disp": 14.0, "caption": "Target appears FARTHER (14% depth offset)"},
	{"slot": 3, "cue": "CLOSER", "disp": 5.0, "caption": "Subtle depth difference (5% offset)"}
]

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

@onready var d0: DepthTargetButton = %DemoTarget0
@onready var d1: DepthTargetButton = %DemoTarget1
@onready var d2: DepthTargetButton = %DemoTarget2
@onready var d3: DepthTargetButton = %DemoTarget3

var _demo_budget: float = Module3DepthConfig.BUDGET_DEMO_SEC
var _step_idx: int = 0
var _elapsed: float = 0.0
var _is_navigating: bool = false
var _cap: Dictionary = {}
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(2)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_cap = Module3DepthConfig.detect_stereoscopic_capability()
	_connect_signals()
	_update_timer_display()
	_apply_demo_step(0, false)

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"DEPTH PERCEPTION HELP",
		"Observe how one target appears closer or farther in depth, then select Continue for practice.\n\n" + str(_cap.get("note", ""))
	)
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
	var cue: String = str(cfg["cue"])
	var disp: float = float(cfg["disp"])
	var mode: int = int(_cap.get("mode", Module3DepthConfig.DepthDisplayMode.SIMULATED_2D_PICTORIAL))
	var nodes := [d0, d1, d2, d3]

	for i in range(nodes.size()):
		var btn: DepthTargetButton = nodes[i]
		if not btn:
			continue
		var is_odd := (i == target_slot)
		btn.configure_target(is_odd, cue, 118.0, disp, mode)
		if selected_feedback and is_odd:
			btn.set_feedback(DepthTargetButton.FeedbackState.INCORRECT) # Sriracha Red selection ring

	if demo_caption:
		demo_caption.text = str(cfg["caption"]) + ("  •  Selected!" if selected_feedback else "")


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_3_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "LOADING PRACTICE..."
	SceneManager.goto_module_3_game()
