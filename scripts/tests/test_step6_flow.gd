# ==============================================================================
# ORYVA - STEP 6 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_step6_flow.gd
# Description: Validates Module 2 (Contrast Sensitivity) Intro, Results
#              Preservation, Timer Continuity, Bluetooth/Help Controls & Flow.
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Step 6 Module 2: Contrast Sensitivity Intro Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var scene_mgr = root.get_node_or_null("SceneManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if not auth or not scene_mgr or not assessment_mgr:
		_fail("Autoload singletons not found.")
		return

	assessment_mgr.reset_assessment()

	auth.login_async("athlete", "train4win")
	await auth.login_succeeded
	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	# Simulate Module 1 Visual Clarity result & elapsed timer
	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining -= 12.0
	assessment_mgr.record_module_result(1, {
		"module_id": 1,
		"module_name": "VISUAL CLARITY",
		"trials": 16,
		"accuracy_percentage": 87.5,
		"status": "completed"
	})
	var timer_at_m1_finish: float = assessment_mgr.time_remaining

	var intro_res = load("res://scenes/modules/module_02_contrast_intro.tscn")
	if not intro_res:
		_fail("Could not load module_02_contrast_intro.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.08).timeout

	if not assessment_mgr.has_module_result(1):
		_fail("Module 1 results were lost when opening Module 2 intro!")
		return
	if assessment_mgr.time_remaining > timer_at_m1_finish + 1.0:
		_fail("Assessment timer reset back to 25:00!")
		return

	var heading = intro_node.get_node("%ModuleHeading") as Label
	var back_btn = intro_node.get_node("%BackBtn") as Button
	var start_btn = intro_node.get_node("%StartBtn") as Button
	var next_btn = intro_node.get_node("%NextModuleBtn") as Button
	var bt_btn = intro_node.get_node("%BluetoothBtn") as Button
	var help_btn = intro_node.get_node("%HelpBtn") as Button
	if not heading or heading.text != "CONTRAST SENSITIVITY":
		_fail("Module 2 title must be CONTRAST SENSITIVITY.")
		return
	if not back_btn or not start_btn or not next_btn or not next_btn.disabled or not bt_btn or not help_btn:
		_fail("Required controls missing on Module 2 intro.")
		return

	start_btn.pressed.emit()
	if not start_btn.disabled:
		_fail("START button should disable immediately on click.")
		return
	intro_node.queue_free()

	assessment_mgr.reset_assessment()
	print("[TEST] ALL STEP 6 MODULE 2 INTRO CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
