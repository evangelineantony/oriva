# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_04_depth_demo.gd
# Description: Phase 1 - Animated Demonstration for Module 4: Near-Far Quickness
# ==============================================================================
extends Control

const BUDGET_DEMO_SEC := 20.0

const DEMO_STEPS := [
	{"plane": "FAR", "slot": 1, "glyph": "E", "caption": "Step 1: Shift focus UP to the smaller FAR plane target [E]"},
	{"plane": "NEAR", "slot": 2, "glyph": "H", "caption": "Step 2: Shift focus DOWN to the larger NEAR plane target [H]"},
	{"plane": "FAR", "slot": 0, "glyph": "V", "caption": "Step 3: Levels 1-11 shrink Far targets & accelerate response speed"}
]

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

@onready var far_row: HBoxContainer = %DemoFarRow
@onready var near_row: HBoxContainer = %DemoNearRow

var _far_cards: Array[PanelContainer] = []
var _near_cards: Array[PanelContainer] = []
var _far_labels: Array[Label] = []
var _near_labels: Array[Label] = []

var _demo_budget: float = BUDGET_DEMO_SEC
var _step_idx: int = 0
var _elapsed: float = 0.0
var _is_navigating: bool = false
var _utility: ModuleUtilityControls

var _style_idle_far: StyleBoxFlat
var _style_idle_near: StyleBoxFlat
var _style_active: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(3)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_build_styles()
	_collect_demo_tiles()
	_connect_signals()
	_update_timer_display()
	_apply_demo_step(0)

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"NEAR-FAR QUICKNESS HELP",
		"Observe how targets alternate unpredictably between the upper FAR horizon plane (small optotypes) and lower NEAR foreground plane (large optotypes). Press Continue for 3 unscored practice switches."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _build_styles() -> void:
	_style_idle_far = StyleBoxFlat.new()
	_style_idle_far.bg_color = Color(0.207843, 0.282353, 0.239216, 0.14)
	_style_idle_far.border_color = Color(0.207843, 0.282353, 0.239216, 0.45)
	_style_idle_far.set_border_width_all(2)
	_style_idle_far.set_corner_radius_all(3)

	_style_idle_near = StyleBoxFlat.new()
	_style_idle_near.bg_color = Color(0.207843, 0.282353, 0.239216, 0.14)
	_style_idle_near.border_color = Color(0.207843, 0.282353, 0.239216, 0.55)
	_style_idle_near.set_border_width_all(2)
	_style_idle_near.set_corner_radius_all(5)

	_style_active = StyleBoxFlat.new()
	_style_active.bg_color = Color(0.85098, 0.294118, 0.207843, 1.0)
	_style_active.border_color = Color(0.141176, 0.196078, 0.164706, 1.0)
	_style_active.set_border_width_all(3)
	_style_active.set_corner_radius_all(4)


func _collect_demo_tiles() -> void:
	var placeholder_glyphs := ["H", "E", "V"]
	for i in range(far_row.get_child_count()):
		var card := far_row.get_child(i) as PanelContainer
		if card:
			_far_cards.append(card)
			var lbl := card.get_child(0) as Label
			if lbl:
				lbl.text = placeholder_glyphs[i % placeholder_glyphs.size()]
				_far_labels.append(lbl)
	for i in range(near_row.get_child_count()):
		var card := near_row.get_child(i) as PanelContainer
		if card:
			_near_cards.append(card)
			var lbl := card.get_child(0) as Label
			if lbl:
				lbl.text = placeholder_glyphs[(i + 1) % placeholder_glyphs.size()]
				_near_labels.append(lbl)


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
	if _elapsed >= 2.2:
		_elapsed = 0.0
		_step_idx = (_step_idx + 1) % DEMO_STEPS.size()
		_apply_demo_step(_step_idx)


func _apply_demo_step(idx: int) -> void:
	var step: Dictionary = DEMO_STEPS[idx]
	var plane: String = str(step["plane"])
	var slot: int = int(step["slot"])
	var glyph: String = str(step["glyph"])

	for i in range(_far_cards.size()):
		var is_hit := (plane == "FAR" and i == slot)
		_far_cards[i].add_theme_stylebox_override("panel", _style_active if is_hit else _style_idle_far)
		if i < _far_labels.size():
			if is_hit:
				_far_labels[i].text = glyph
				_far_labels[i].add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1))
			else:
				_far_labels[i].add_theme_color_override("font_color", Color(0.207843, 0.282353, 0.239216, 0.48))

	for i in range(_near_cards.size()):
		var is_hit := (plane == "NEAR" and i == slot)
		_near_cards[i].add_theme_stylebox_override("panel", _style_active if is_hit else _style_idle_near)
		if i < _near_labels.size():
			if is_hit:
				_near_labels[i].text = glyph
				_near_labels[i].add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1))
			else:
				_near_labels[i].add_theme_color_override("font_color", Color(0.207843, 0.282353, 0.239216, 0.48))

	if demo_caption:
		demo_caption.text = str(step["caption"])


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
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
	SceneManager.goto_module_4_game()
