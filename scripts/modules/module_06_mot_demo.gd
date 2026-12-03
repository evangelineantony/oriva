# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_06_mot_demo.gd
# Description: Phase 1 - Animated Demonstration for Module 6: MOT
# ==============================================================================
extends Control

const BUDGET_DEMO_SEC := 20.0

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var stage_arena: Control = %DemoArena
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

var _balls: Array[OrivaMotBall] = []
var _demo_budget: float = BUDGET_DEMO_SEC
var _elapsed: float = 0.0
var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(5)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_spawn_demo_balls()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"MULTIPLE OBJECT TRACKING HELP",
		"Notice how target spheres glow red briefly, then turn identical to all others during smooth motion. Track them visually without relying on static locations."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _spawn_demo_balls() -> void:
	var starts := [
		Vector2(140, 80), Vector2(360, 75), Vector2(580, 95),
		Vector2(180, 210), Vector2(400, 200), Vector2(560, 215)
	]
	var vels := [
		Vector2(125, 85), Vector2(-115, 95), Vector2(-105, -80),
		Vector2(130, -90), Vector2(95, 110), Vector2(-120, -70)
	]
	for i in range(starts.size()):
		var b := OrivaMotBall.new()
		b.ball_index = i
		b.is_designated_target = (i < 2)
		b.sphere_radius = 28.0
		b.disabled = true
		stage_arena.add_child(b)
		b.set_sphere_radius(28.0)
		b.set_center_pos(starts[i])
		b.velocity = vels[i]
		b.turn_phase = float(i) * 1.1
		_balls.append(b)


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
	var cycle_t := fmod(_elapsed, 6.2)

	if cycle_t < 1.5:
		for b in _balls:
			b.set_visual_state(OrivaMotBall.BallVisualState.HIGHLIGHTED if b.is_designated_target else OrivaMotBall.BallVisualState.NEUTRAL)
		if demo_caption:
			demo_caption.text = "1. HIGHLIGHT — Memorize the Sriracha Red target spheres"
	elif cycle_t < 4.5:
		var arena_sz := stage_arena.size
		for b in _balls:
			b.set_visual_state(OrivaMotBall.BallVisualState.NEUTRAL)
			b.velocity = b.velocity.rotated(sin(_elapsed * 1.5 + b.turn_phase) * delta * 0.9)
			var p := b.center_pos + b.velocity * delta
			var r := b.sphere_radius + 8.0
			if p.x < r or p.x > arena_sz.x - r:
				b.velocity.x = -b.velocity.x
				p.x = clampf(p.x, r, maxf(r + 1.0, arena_sz.x - r))
			if p.y < r or p.y > arena_sz.y - r:
				b.velocity.y = -b.velocity.y
				p.y = clampf(p.y, r, maxf(r + 1.0, arena_sz.y - r))
			b.set_center_pos(p)
		if demo_caption:
			demo_caption.text = "2. TRACK — Follow targets invisibly across crossing paths"
	else:
		for b in _balls:
			b.set_visual_state(OrivaMotBall.BallVisualState.SELECTED if b.is_designated_target else OrivaMotBall.BallVisualState.NEUTRAL)
		if demo_caption:
			demo_caption.text = "3. IDENTIFY — Select the original tracked spheres and confirm"


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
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
	SceneManager.goto_module_6_game()
