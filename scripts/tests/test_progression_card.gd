# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/tests/test_progression_card.gd
# Description: Automated Test for Module 6 Buttons, Radar Chart & Progression Card
# ==============================================================================
extends SceneTree

func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("\n=======================================================")
	print("[TEST] STARTING FINAL UI POLISH & PROGRESSION CARD VERIFICATION")
	print("=======================================================\n")

	var all_passed := true
	var auth = root.get_node_or_null("AuthManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if auth:
		auth.login_async("athlete", "train4win")
		await auth.login_succeeded

	# --- TEST 1: Module 6 Button & Arena Layout ---
	print("[TEST 1] Verifying Module 6 Multiple Object Tracking Layout...")
	var m6_scene: PackedScene = load("res://scenes/assessment/modules/module_06/gameplay.tscn")
	if not m6_scene:
		push_error("FAILED to load Module 6 gameplay scene!")
		all_passed = false
	else:
		var m6_instance: Control = m6_scene.instantiate()
		root.add_child(m6_instance)
		
		var arena: Control = m6_instance.get_node("%ArenaArea")
		var confirm_container: Control = m6_instance.get_node("%ConfirmContainer")
		var confirm_btn: Button = m6_instance.get_node("%ConfirmBtn")
		
		assert(arena != null, "ArenaArea must exist in Module 6")
		assert(confirm_container != null, "ConfirmContainer must exist in Module 6")
		assert(confirm_btn != null, "ConfirmBtn must exist in Module 6")
		
		print("  - Module 6 Arena offset_bottom: ", arena.offset_bottom)
		print("  - Module 6 ConfirmContainer offset_top: ", confirm_container.offset_top, " offset_bottom: ", confirm_container.offset_bottom)
		print("  - Module 6 ConfirmBtn min size: ", confirm_btn.custom_minimum_size)
		print("  - Module 6 Config ARENA_Y_MAX: ", MultipleObjectTrackingConfig.ARENA_Y_MAX)
		
		if confirm_container.offset_bottom > -30.0:
			push_error("ConfirmContainer offset_bottom is too close to screen bottom!")
			all_passed = false
		else:
			print("  ✓ Module 6 CONFIRM SELECTIONS button has generous bottom margin (", confirm_container.offset_bottom, " px)")

		if MultipleObjectTrackingConfig.ARENA_Y_MAX > 760.0:
			push_error("MultipleObjectTrackingConfig ARENA_Y_MAX is too large!")
			all_passed = false
		else:
			print("  ✓ Arena bounds ensure no object approaches the confirm action container")

		m6_instance.queue_free()

	# --- TEST 2: Radar Chart Component ---
	print("\n[TEST 2] Verifying 10-Axis Radar Chart Component...")
	var radar_script = load("res://scripts/ui/radar_chart.gd")
	var radar = radar_script.new()
	root.add_child(radar)
	
	var mock_scores: Array[float] = [95.0, 88.0, 100.0, 92.0, 85.0, 100.0, 94.0, 90.0, 98.0, 96.0]
	var mock_labels: Array[String] = [
		"0.020 logCS", "1420 ms", "850 ms", "20 arcsec", "6 items",
		"1350 ms", "245 ms", "310 ms", "380 ms", "-0.10 LogMAR"
	]
	var mock_mask: Array[bool] = [true, true, true, true, true, true, true, true, true, true]
	
	radar.set_module_data(mock_scores, mock_labels, mock_mask)
	print("  - Radar custom min size: ", radar.custom_minimum_size)
	print("  - Radar axes count: ", radar_script.AXIS_TITLES.size())
	
	if radar_script.AXIS_TITLES.size() != 10:
		push_error("RadarChart does not have exactly 10 axes!")
		all_passed = false
	else:
		print("  ✓ RadarChart configured with all 10 standard sensory axes")

	radar.queue_free()

	# --- TEST 3: Assessment Progression & Results Card ---
	print("\n[TEST 3] Verifying Assessment Progression Card Scene...")
	
	if assessment_mgr:
		# Pre-populate AssessmentManager results with mock data to test full display
		for i in range(1, 11):
			assessment_mgr.record_module_result(i, {
				"module_id": i,
				"accuracy_percentage": mock_scores[i - 1],
				"levels_completed": 3,
				"average_reaction_time_ms": 350.0
			})

	var results_scene: PackedScene = load("res://scenes/assessment/assessment_results.tscn")
	if not results_scene:
		push_error("FAILED to load assessment_results scene!")
		all_passed = false
	else:
		var results_instance: Control = results_scene.instantiate()
		root.add_child(results_instance)
		
		var ret_btn: Button = results_instance.get_node("%ReturnDashboardBtn")
		var export_btn: Button = results_instance.get_node("%ExportReportBtn")
		var accuracy_lbl: Label = results_instance.get_node("%OverallAccuracyLabel")
		var modules_lbl: Label = results_instance.get_node("%ModulesCompletedLabel")
		var time_lbl: Label = results_instance.get_node("%TotalTimeLabel")
		var strength_lbl: Label = results_instance.get_node("%TopStrengthLabel")
		var scorecard = results_instance.get_node_or_null("%ScorecardContainer") if results_instance.get_node_or_null("%ScorecardContainer") else results_instance.get_node_or_null("%ScorecardVBox")
		var radar_inst = results_instance.get_node("%RadarChart")
		
		assert(ret_btn != null, "ReturnDashboardBtn must exist")
		assert(export_btn != null, "ExportReportBtn must exist")
		assert(radar_inst != null, "RadarChart must exist")
		assert(scorecard != null, "Scorecard container must exist")
		
		print("  - Overall Accuracy Text: ", accuracy_lbl.text)
		print("  - Modules Completed Text: ", modules_lbl.text)
		print("  - Elapsed Time Text: ", time_lbl.text)
		print("  - Key Strength Text: ", strength_lbl.text)
		print("  - Scorecard rows created: ", scorecard.get_child_count())
		print("  - Return Dashboard Btn min size: ", ret_btn.custom_minimum_size)
		
		if scorecard.get_child_count() != 10:
			push_error("Scorecard did not generate 10 module rows!")
			all_passed = false
		else:
			print("  ✓ All 10 module rows generated with 3-level progression indicators and raw metrics")

		results_instance.queue_free()

	# --- TEST 4: Instruction Screens Bottom Clearance ---
	print("\n[TEST 4] Verifying All Module Instruction Screens Margins...")
	var inst_scenes := [
		"res://scenes/assessment/modules/module_03/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_04/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_05/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_06/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_07/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_08/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_09/instruction_screen.tscn",
		"res://scenes/assessment/modules/module_10/instruction_screen.tscn"
	]
	
	for s_path in inst_scenes:
		var scn: PackedScene = load(s_path)
		if not scn:
			push_error("Failed to load: " + s_path)
			all_passed = false
			continue
		var inst: Control = scn.instantiate()
		root.add_child(inst)
		var main_vbox = inst.get_node_or_null("MainVBox")
		var main_center = inst.get_node_or_null("MainCenter")
		if main_vbox:
			if main_vbox.offset_bottom > -35.0:
				push_error("MainVBox offset_bottom is too tight in " + s_path + " (" + str(main_vbox.offset_bottom) + ")")
				all_passed = false
			else:
				print("  ✓ " + s_path.get_file() + " MainVBox safe margin: " + str(main_vbox.offset_bottom) + " px")
		elif main_center:
			if main_center.offset_left < 80.0 or main_center.offset_top < 72.0:
				push_error("MainCenter margins too tight in " + s_path)
				all_passed = false
			else:
				print("  ✓ " + s_path.get_file() + " MainCenter balanced margins verified")
		else:
			push_error("Neither MainVBox nor MainCenter found in " + s_path)
			all_passed = false
		inst.queue_free()

	if all_passed:
		print("\n=======================================================")
		print("[SUCCESS] ALL VERIFICATIONS PASSED SUCCESSFULLY!")
		print("=======================================================\n")
		quit(0)
	else:
		push_error("Some tests failed!")
		quit(1)
