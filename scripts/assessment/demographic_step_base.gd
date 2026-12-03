# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/demographic_step_base.gd
# Description: Shared base controller for the 4 sequential Athlete Profile steps
# ==============================================================================
class_name DemographicStepBase
extends Control

const SPORTS_LIST := [
	"American Football",
	"Baseball",
	"Basketball",
	"Boxing / Combat",
	"Esports",
	"Golf",
	"Ice Hockey",
	"Lacrosse",
	"Soccer",
	"Softball",
	"Tennis",
	"Track & Field",
	"Volleyball",
	"Other"
]

const SPORT_POSITIONS := {
	"American Football": ["Quarterback", "Running Back", "Wide Receiver", "Tight End", "Offensive Lineman", "Defensive Lineman", "Linebacker", "Cornerback", "Safety", "Special Teams", "Other"],
	"Baseball": ["Catcher", "Pitcher", "First Base", "Second Base", "Third Base", "Shortstop", "Outfielder", "Designated Hitter", "Other"],
	"Softball": ["Catcher", "Pitcher", "Infielder", "Outfielder", "Utility", "Other"],
	"Basketball": ["Point Guard", "Shooting Guard", "Small Forward", "Power Forward", "Center", "Other"],
	"Soccer": ["Goalkeeper", "Defender", "Midfielder", "Winger", "Forward / Striker", "Other"],
	"Ice Hockey": ["Goalie", "Defenseman", "Center", "Left Wing", "Right Wing", "Other"],
	"Volleyball": ["Setter", "Outside Hitter", "Middle Blocker", "Opposite Hitter", "Libero", "Other"],
	"Lacrosse": ["Attack", "Midfield", "Defense", "Goalie", "Faceoff Specialist", "Other"],
	"Tennis": ["Singles", "Doubles", "All-Court", "Other"],
	"Golf": ["Tour / Competitive", "Amateur", "Other"],
	"Boxing / Combat": ["Striker", "Grappler", "All-Around", "Other"],
	"Track & Field": ["Sprints", "Middle / Long Distance", "Jumps", "Throws", "Hurdles", "Multi-Event", "Other"],
	"Esports": ["FPS / Tactical", "MOBA / Strategy", "Sports Sim", "Support / Flex", "Other"],
	"Other": ["Primary Position", "All-Around", "Other"]
}

const COMPETITION_LEVELS := [
	"Youth / Junior",
	"High School",
	"Club / Amateur",
	"College DIII",
	"College DII",
	"College DI",
	"Semi-Professional",
	"Professional",
	"Olympic / National",
	"Recreational"
]

const HANDEDNESS_OPTIONS := ["Right", "Left", "Ambidextrous"]
const FOOTEDNESS_OPTIONS := ["Right", "Left", "Both"]
const VISION_TYPE_OPTIONS := ["Glasses", "Contact Lenses", "Both (Glasses & Contacts)"]

@onready var header_participant_lbl: Label = get_node_or_null("%HeaderParticipantLabel")
@onready var user_btn: Button = get_node_or_null("%UserBtn")
@onready var exit_btn: Button = get_node_or_null("%ExitBtn")
@onready var step_label: Label = get_node_or_null("%StepLabel")
@onready var progress_bar_hbox: HBoxContainer = get_node_or_null("%ProgressSegments")
@onready var validation_error_panel: PanelContainer = get_node_or_null("%ValidationErrorPanel")
@onready var validation_error_lbl: Label = get_node_or_null("%ValidationErrorLabel")
@onready var back_btn: Button = %BackBtn
@onready var continue_btn: Button = %ContinueBtn

var _is_navigating: bool = false
var _opt_normal: StyleBoxFlat
var _opt_hover: StyleBoxFlat
var _opt_focus: StyleBoxFlat
var _toggle_inactive: StyleBoxFlat
var _toggle_inactive_hover: StyleBoxFlat
var _toggle_active: StyleBoxFlat
var _toggle_active_focus: StyleBoxFlat


func _init_step_ui(current_step: int) -> void:
	# Assessment timer MUST stay paused across all demographic registration steps
	if AssessmentManager.is_timer_active():
		AssessmentManager.pause_assessment_timer()

	_build_shared_styles()
	_populate_header()
	_configure_progress(current_step)

	if user_btn:
		user_btn.pressed.connect(_on_header_home_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)


func _build_shared_styles() -> void:
	_opt_normal = StyleBoxFlat.new()
	_opt_normal.bg_color = Color(0.980392, 0.956863, 0.909804, 1)
	_opt_normal.border_color = Color(0.207843, 0.282353, 0.239216, 0.55)
	_opt_normal.set_border_width_all(1)
	_opt_normal.set_corner_radius_all(2)
	_opt_normal.content_margin_left = 16
	_opt_normal.content_margin_right = 16
	_opt_normal.content_margin_top = 12
	_opt_normal.content_margin_bottom = 12

	_opt_hover = _opt_normal.duplicate()
	_opt_hover.bg_color = Color(0.992157, 0.976471, 0.945098, 1)
	_opt_hover.border_color = Color(0.207843, 0.282353, 0.239216, 0.95)

	_opt_focus = _opt_normal.duplicate()
	_opt_focus.border_color = Color(0.85098, 0.294118, 0.207843, 1)
	_opt_focus.set_border_width_all(2)

	_toggle_inactive = StyleBoxFlat.new()
	_toggle_inactive.bg_color = Color(0.968627, 0.933333, 0.866667, 1)
	_toggle_inactive.border_color = Color(0.207843, 0.282353, 0.239216, 0.55)
	_toggle_inactive.set_border_width_all(1)
	_toggle_inactive.set_corner_radius_all(2)

	_toggle_inactive_hover = _toggle_inactive.duplicate()
	_toggle_inactive_hover.bg_color = Color(0.917647, 0.866667, 0.772549, 1)
	_toggle_inactive_hover.border_color = Color(0.207843, 0.282353, 0.239216, 0.95)

	_toggle_active = StyleBoxFlat.new()
	_toggle_active.bg_color = Color(0.207843, 0.282353, 0.239216, 1)
	_toggle_active.border_color = Color(0.141176, 0.196078, 0.164706, 1)
	_toggle_active.set_border_width_all(1)
	_toggle_active.set_corner_radius_all(2)

	_toggle_active_focus = _toggle_active.duplicate()
	_toggle_active_focus.border_color = Color(0.85098, 0.294118, 0.207843, 1)
	_toggle_active_focus.set_border_width_all(2)


func _populate_header() -> void:
	var user: Dictionary = AuthManager.get_current_user()
	if header_participant_lbl:
		header_participant_lbl.text = str(user.get("full_name", user.get("username", "Operator"))) if not user.is_empty() else "Operator"


func _configure_progress(current_step: int) -> void:
	if step_label:
		step_label.text = "STEP %d OF 4" % current_step
	if not progress_bar_hbox:
		return
	var segs := progress_bar_hbox.get_children()
	for idx in range(segs.size()):
		var seg := segs[idx] as ColorRect
		if not seg:
			continue
		var step_num := idx + 1
		if step_num < current_step:
			seg.color = Color(0.207843, 0.282353, 0.239216, 1) # Completed: Juniper Velvet
		elif step_num == current_step:
			seg.color = Color(0.85098, 0.294118, 0.207843, 1) # Active: Sriracha Red
		else:
			seg.color = Color(0.207843, 0.282353, 0.239216, 0.22) # Upcoming muted


func _style_option_button(opt: OptionButton) -> void:
	opt.add_theme_stylebox_override("normal", _opt_normal)
	opt.add_theme_stylebox_override("hover", _opt_hover)
	opt.add_theme_stylebox_override("pressed", _opt_hover)
	opt.add_theme_stylebox_override("focus", _opt_focus)
	opt.add_theme_stylebox_override("disabled", _opt_normal)
	opt.add_theme_color_override("font_color", Color(0.141176, 0.196078, 0.164706, 1))
	opt.add_theme_color_override("font_hover_color", Color(0.141176, 0.196078, 0.164706, 1))
	opt.add_theme_color_override("font_pressed_color", Color(0.141176, 0.196078, 0.164706, 1))
	opt.add_theme_color_override("font_focus_color", Color(0.141176, 0.196078, 0.164706, 1))
	opt.add_theme_color_override("font_disabled_color", Color(0.45098, 0.509804, 0.47451, 1))
	var popup := opt.get_popup()
	if popup:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.980392, 0.956863, 0.909804, 1)
		panel.border_color = Color(0.207843, 0.282353, 0.239216, 1)
		panel.set_border_width_all(1)
		panel.set_corner_radius_all(2)
		panel.content_margin_top = 6
		panel.content_margin_bottom = 6

		var hover := StyleBoxFlat.new()
		hover.bg_color = Color(0.207843, 0.282353, 0.239216, 1)
		hover.set_corner_radius_all(2)

		popup.add_theme_stylebox_override("panel", panel)
		popup.add_theme_stylebox_override("hover", hover)
		popup.add_theme_color_override("font_color", Color(0.141176, 0.196078, 0.164706, 1))
		popup.add_theme_color_override("font_hover_color", Color(0.980392, 0.956863, 0.909804, 1))
		popup.add_theme_font_size_override("font_size", 17)


func _apply_toggle_style(btn: Button, is_selected: bool) -> void:
	if is_selected:
		btn.add_theme_stylebox_override("normal", _toggle_active)
		btn.add_theme_stylebox_override("hover", _toggle_active)
		btn.add_theme_stylebox_override("pressed", _toggle_active)
		btn.add_theme_stylebox_override("focus", _toggle_active_focus)
		btn.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
		btn.add_theme_color_override("font_hover_color", Color(0.980392, 0.956863, 0.909804, 1))
		btn.add_theme_color_override("font_pressed_color", Color(0.980392, 0.956863, 0.909804, 1))
		btn.add_theme_color_override("font_focus_color", Color(0.980392, 0.956863, 0.909804, 1))
	else:
		btn.add_theme_stylebox_override("normal", _toggle_inactive)
		btn.add_theme_stylebox_override("hover", _toggle_inactive_hover)
		btn.add_theme_stylebox_override("pressed", _toggle_inactive_hover)
		btn.add_theme_stylebox_override("focus", _toggle_inactive_hover)
		btn.add_theme_color_override("font_color", Color(0.207843, 0.282353, 0.239216, 1))
		btn.add_theme_color_override("font_hover_color", Color(0.141176, 0.196078, 0.164706, 1))
		btn.add_theme_color_override("font_pressed_color", Color(0.141176, 0.196078, 0.164706, 1))
		btn.add_theme_color_override("font_focus_color", Color(0.141176, 0.196078, 0.164706, 1))


func _fill_option(opt: OptionButton, first_label: String, items: Array) -> void:
	opt.clear()
	opt.add_item(first_label, 0)
	for i in range(items.size()):
		opt.add_item(str(items[i]), i + 1)
	opt.select(0)


func _select_option_by_text(opt: OptionButton, target_text: String) -> void:
	if target_text.is_empty():
		opt.select(0)
		return
	for i in range(opt.item_count):
		if opt.get_item_text(i) == target_text:
			opt.select(i)
			return


func _get_draft() -> Dictionary:
	return AssessmentManager.get_draft_athlete_profile(AuthManager.get_current_session_id())


func _merge_draft(partial: Dictionary) -> Dictionary:
	var sid := AuthManager.get_current_session_id()
	var current := AssessmentManager.get_draft_athlete_profile(sid)
	for k in partial.keys():
		current[k] = partial[k]
	AssessmentManager.set_draft_athlete_profile(sid, current)
	return current


func _clear_error() -> void:
	if validation_error_panel and validation_error_panel.visible:
		validation_error_panel.visible = false
		if validation_error_lbl:
			validation_error_lbl.text = ""


func _show_error(message: String, target_ctrl: Control) -> void:
	if validation_error_lbl:
		validation_error_lbl.text = message
	if validation_error_panel:
		validation_error_panel.visible = true
	if target_ctrl and is_instance_valid(target_ctrl):
		target_ctrl.grab_focus()


func _on_header_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_exit_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	AuthManager.logout()
	SceneManager.goto_login()
