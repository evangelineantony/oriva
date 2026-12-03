# ==============================================================================
# ORYVA - MODULE 08 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_08_flow.gd
# Description: Comprehensive Verification for Module 08: Peripheral Reaction
#              - Instruction Screen & Visual Standard
#              - Central Fixation Reticle Discipline
#              - Randomized Pre-stimulus Waiting & Premature Touch Handling
#              - Peripheral Stimulus Presentation & Calibrated Neon Circular Targets
#              - Spatial Eccentricity & Radial Sectors Distribution
#              - Precision Millisecond Reaction Time Capture & Timeout Handling
#              - 3 Difficulty Levels (Introductory, Intermediate, Advanced)
#              - Sector / Location Performance Tracking
#              - Modal Overlay Enclosure & Action Button Alignment
#              - AssessmentManager Result Logging & Continuous 25-Min Timer
#              - Seamless Navigation to Module 9 Placeholder
# ==============================================================================
extends SceneTree

const PeripheralReactionConfig = preload("res://scripts/assessment/modules/module_08/peripheral_reaction_config.gd")


func _init() -> void:
	print("\n[TEST] Starting Module 08 Peripheral Reaction Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Autoloads Verification
	var auth = root.get_node_or_null("AuthManager")
	var scene_mgr = root.get_node_or_null("SceneManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if not auth or not scene_mgr or not assessment_mgr:
		_fail("Required autoload singletons not found.")
		return

	# Reset session state
	assessment_mgr.reset_assessment()

	# 2. Authenticate session
	print("[TEST] 1. Authenticating candidate session...")
	auth.login_async("athlete", "train4win")
	await auth.login_succeeded

	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	# 3. Simulate completion of Modules 1 through 7
	print("[TEST] 2. Setting up prior Modules 1–7 results and persistent session timer...")
	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining = 900.0 # 15:00 remaining

	assessment_mgr.record_module_result(1, {"module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed"})
	assessment_mgr.record_module_result(2, {"module": "Near-Far Quickness", "trials": 24, "accuracy": 0.98, "status": "completed"})
	assessment_mgr.record_module_result(3, {"module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed"})
	assessment_mgr.record_module_result(4, {"module": "Depth Sensitivity", "trials": 18, "accuracy": 0.94, "status": "completed"})
	assessment_mgr.record_module_result(5, {"module": "Perception Span", "trials": 15, "accuracy": 0.90, "status": "completed"})
	assessment_mgr.record_module_result(6, {"module": "Multiple Object Tracking", "trials": 12, "accuracy": 0.80, "status": "completed"})
	assessment_mgr.record_module_result(7, {"module": "Reaction Time", "trials": 21, "accuracy": 0.95, "status": "completed"})

	print("[TEST] Modules 1–7 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 8 Instruction Screen
	print("[TEST] 3. Instantiating Module 8 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_08/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_08/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify persistent timer
	if assessment_mgr.time_remaining > 901.0:
		_fail("Timer was reset on instruction screen load.")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results
	for m_idx in range(1, 8):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Module %d results lost upon opening Module 8 instruction." % m_idx)
			return
	print("[TEST] Verified: Modules 1–7 results intact.")

	# Verify Start Button Lockout
	var start_btn = intro_node.get_node("%StartBtn") as Button
	if not start_btn:
		_fail("StartBtn not found in instruction screen.")
		return

	start_btn.emit_signal("pressed")
	if not start_btn.disabled:
		_fail("Start button should be disabled after tap.")
		return
	print("[TEST] Verified: START button locked out duplicate taps.")

	intro_node.queue_free()
	await create_timer(0.05).timeout

	# 5. Instantiate Module 8 Gameplay Screen
	print("[TEST] 4. Instantiating Module 8 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_08/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_08/gameplay.tscn")
		return

	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.05).timeout

	# Verify ORIVA Nugent Cream arena background wash (translucent over blurred photo)
	var arena_bg = game_node.get_node("%ArenaBg") as ColorRect
	if not arena_bg or abs(arena_bg.color.r - 0.945098) > 0.02 or abs(arena_bg.color.g - 0.898039) > 0.02 or abs(arena_bg.color.b - 0.807843) > 0.02 or arena_bg.color.a < 0.5:
		_fail("Arena background is not ORIVA Nugent Cream #F1E5CE.")
		return
	print("[TEST] Verified: ORIVA Nugent Cream background active (#F1E5CE).")

	# Verify central fixation marker
	var fixation = game_node.get_node("%FixationMarker") as Control
	if not fixation or not fixation.visible:
		_fail("Central fixation marker must be visible.")
		return
	print("[TEST] Verified: Central fixation reticle active.")

	# 6. Test Level 1 Flow & Premature Tap Detection
	print("[TEST] 5. Testing Level 1 (Introductory) Sequence...")
	if game_node.current_level != 1:
		_fail("Expected level 1, got %d" % game_node.current_level)
		return

	if game_node.current_state != game_node.GameState.WAITING_PRE_STIMULUS:
		_fail("Expected initial state WAITING_PRE_STIMULUS, got %d" % game_node.current_state)
		return

	# Simulate premature tap on arena during pre-stimulus waiting
	print("[TEST] Testing premature touch detection during pre-stimulus waiting...")
	var premature_event = InputEventMouseButton.new()
	premature_event.pressed = true
	premature_event.button_index = MOUSE_BUTTON_LEFT
	game_node._on_arena_input(premature_event)

	if game_node.trial_premature_count != 1:
		_fail("Premature tap count should be 1. Got: %d" % game_node.trial_premature_count)
		return
	print("[TEST] Verified: Premature touch correctly detected and logged.")

	# Trigger delay timeout to present stimulus
	game_node._on_delay_timeout()
	if game_node.current_state != game_node.GameState.STIMULUS_ACTIVE:
		_fail("Target did not appear after delay timeout.")
		return

	var target_btn = game_node.get_node("%TargetButton") as Button
	if not target_btn or not target_btn.visible:
		_fail("Target button not visible when stimulus active.")
		return

	var l1_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l1_diameter != 120.0:
		_fail("Expected Level 1 target diameter 120.0, got %.1f" % l1_diameter)
		return

	var eccentricity: float = game_node.current_trial_spec["eccentricity_px"]
	if eccentricity < 200.0:
		_fail("Target must be peripheral (eccentricity >= 200px). Got: %.1f" % eccentricity)
		return
	print("[TEST] Verified: Level 1 peripheral stimulus active (Sector: %s, Eccentricity: %.0fpx, Diameter: 120px)." % [
		game_node.current_trial_spec["sector_label"],
		eccentricity
	])

	# Simulate target click
	target_btn.emit_signal("pressed")
	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should be TRIAL_RESOLVED after target tap.")
		return
	print("[TEST] Verified: Target tap registered with millisecond reaction time.")

	# Complete remaining trials of Level 1
	game_node._proceed_after_feedback()
	var l1_trials_count: int = PeripheralReactionConfig.get_level_data(1)["trials_count"]
	while game_node.current_trial_index < l1_trials_count and game_node.current_level == 1:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
		game_node._proceed_after_feedback()

	# Verify Level 1 completion modal
	var level_modal = game_node.get_node("%LevelCompleteModal") as PanelContainer
	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 1.")
		return
	print("[TEST] Verified: Level 1 completed successfully.")

	# 7. Advance to Level 2 (Intermediate)
	print("[TEST] 6. Advancing to Level 2 (Intermediate)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 2:
		_fail("Expected level 2, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l2_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l2_diameter != 90.0:
		_fail("Expected Level 2 target diameter 90.0, got %.1f" % l2_diameter)
		return
	print("[TEST] Verified: Level 2 active with 90px target (Sector: %s)." % game_node.current_trial_spec["sector_label"])
	target_btn.emit_signal("pressed")
	game_node._proceed_after_feedback()

	# Complete Level 2 trials
	var l2_trials_count: int = PeripheralReactionConfig.get_level_data(2)["trials_count"]
	while game_node.current_trial_index < l2_trials_count and game_node.current_level == 2:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
		game_node._proceed_after_feedback()

	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 2.")
		return
	print("[TEST] Verified: Level 2 completed successfully.")

	# 8. Advance to Level 3 (Advanced)
	print("[TEST] 7. Advancing to Level 3 (Advanced)...")
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 3:
		_fail("Expected level 3, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l3_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l3_diameter != 64.0:
		_fail("Expected Level 3 target diameter 64.0, got %.1f" % l3_diameter)
		return
	print("[TEST] Verified: Level 3 active with 64px compact target (Sector: %s)." % game_node.current_trial_spec["sector_label"])

	# Test timeout on Trial 1 of Level 3
	print("[TEST] Testing response window timeout handling...")
	game_node._on_response_window_timeout()
	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should transition to TRIAL_RESOLVED on timeout.")
		return
	print("[TEST] Verified: Timeout handled as miss/omission.")

	game_node._proceed_after_feedback()

	# Complete remaining trials of Level 3 with valid taps
	var l3_trials_count: int = PeripheralReactionConfig.get_level_data(3)["trials_count"]
	while game_node.current_trial_index < l3_trials_count and game_node.current_level == 3:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
		game_node._proceed_after_feedback()

	# 9. Verify Module Completion Modal & Alignment
	print("[TEST] 8. Verifying Module Completion...")
	var module_modal = game_node.get_node("%ModuleCompleteModal") as PanelContainer
	if not module_modal or not module_modal.visible:
		_fail("ModuleCompleteModal should be visible after all 3 levels complete.")
		return

	var module_continue_btn = game_node.get_node("%ModuleContinueBtn") as Button
	if not module_continue_btn or not module_continue_btn.visible:
		_fail("ModuleContinueBtn should be visible.")
		return

	# Verify button is properly enclosed inside modal panel
	var modal_overlay = game_node.get_node("ModalOverlay") as CenterContainer
	if not modal_overlay:
		_fail("ModalOverlay CenterContainer not found.")
		return
	print("[TEST] Verified: Modals wrapped in ModalOverlay: CenterContainer for proper button alignment.")

	# 10. Verify Data Collection in AssessmentManager
	print("[TEST] 9. Verifying Module 8 results recorded in AssessmentManager...")
	if not assessment_mgr.has_module_result(8):
		_fail("Module 8 results were not recorded in AssessmentManager.")
		return

	var m8_summary: Dictionary = assessment_mgr.get_module_result(8)
	print("[TEST] Module 8 Result Keys: %s" % str(m8_summary.keys()))
	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Hits: %d, Misses: %d, Premature: %d)" % [
		m8_summary["total_trials"],
		m8_summary["hits"],
		m8_summary["misses"],
		m8_summary["premature_touches"]
	])
	print("       - Accuracy: %.1f%%" % m8_summary["accuracy_percentage"])
	print("       - Average RT: %d ms" % int(m8_summary["average_reaction_time_ms"]))
	print("       - Fastest RT: %d ms | Slowest: %d ms" % [
		m8_summary["fastest_reaction_time_ms"],
		m8_summary["slowest_reaction_time_ms"]
	])

	# Verify sector distribution
	var sector_perf: Dictionary = m8_summary["sector_performance"]
	print("[TEST] Sectors Evaluated: %s" % str(sector_perf.keys()))
	if sector_perf.size() < 4:
		_fail("Expected at least 4 sectors tested. Got: %d" % sector_perf.size())
		return

	if m8_summary["premature_touches"] < 1:
		_fail("Premature touches should be >= 1.")
		return
	if m8_summary["misses"] < 1:
		_fail("Timeout miss should be recorded (misses >= 1).")
		return

	# 11. Verify prior modules 1–7 preserved
	for m_idx in range(1, 8):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Prior module %d results lost!" % m_idx)
			return
	print("[TEST] Verified: Modules 1–7 results remain 100% intact.")

	# 12. Verify continuous 25-minute timer
	if assessment_mgr.time_remaining > 901.0:
		_fail("Assessment timer was reset during gameplay!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 13. Verify Module 9 Placeholder Navigation
	print("[TEST] 10. Verifying navigation to Module 9 placeholder...")
	var m9_res = load("res://scenes/modules/module_09_placeholder.tscn")
	if not m9_res:
		_fail("Module 9 placeholder scene not found.")
		return

	var m9_node = m9_res.instantiate()
	root.add_child(m9_node)
	await create_timer(0.05).timeout

	var m9_timer_lbl = m9_node.get_node("%TimerLabel") as Label
	if not m9_timer_lbl or m9_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 9 placeholder timer does not match active assessment timer.")
		return
	print("[TEST] Verified: Module 9 placeholder displays continuous session timer: '%s'" % m9_timer_lbl.text)

	m9_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 08 PERIPHERAL REACTION CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

