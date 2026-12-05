extends CanvasLayer
class_name GameHUD

signal pause_requested
signal joystick_moved(vec: Vector2)
signal interact_pressed
signal pass_pressed
signal jump_pressed

@onready var root_margin: MarginContainer = $MarginRoot
@onready var waypoint_layer: Control = $MarginRoot/WaypointLayer
@onready var timer_label: Label = $MarginRoot/TopRow/TimerCard/HBox/TimerLabel
@onready var overtime_label: Label = $MarginRoot/TopRow/TimerCard/HBox/OvertimeLabel
@onready var score_label: Label = $MarginRoot/TopRow/ScoreCard/HBox/ScoreValue
@onready var deliveries_label: Label = $MarginRoot/TopRow/ScoreCard/HBox/DeliveriesValue
@onready var team_scores_box: PanelContainer = $MarginRoot/TopRow/TeamScoresCard
@onready var saffron_score_label: Label = $MarginRoot/TopRow/TeamScoresCard/HBox/SaffronScore
@onready var monsoon_score_label: Label = $MarginRoot/TopRow/TeamScoresCard/HBox/MonsoonScore
@onready var chain_badge: PanelContainer = $MarginRoot/TopRow/ChainBadge
@onready var chain_label: Label = $MarginRoot/TopRow/ChainBadge/HBox/ChainLabel
@onready var pause_btn: Button = $MarginRoot/TopRow/PauseBtn

@onready var objective_banner: PanelContainer = $MarginRoot/ObjectiveCenter/ObjectiveBanner
@onready var objective_icon: TextureRect = $MarginRoot/ObjectiveCenter/ObjectiveBanner/HBox/ObjectiveIcon
@onready var objective_label: Label = $MarginRoot/ObjectiveCenter/ObjectiveBanner/HBox/ObjectiveLabel

@onready var carried_stack_panel: PanelContainer = $MarginRoot/LeftDock/CarriedStackPanel
@onready var stack_panel_title: Label = $MarginRoot/LeftDock/CarriedStackPanel/VBox/HeaderRow/TitleLabel
@onready var stack_panel_count: Label = $MarginRoot/LeftDock/CarriedStackPanel/VBox/HeaderRow/CountLabel
@onready var stack_rows_box: VBoxContainer = $MarginRoot/LeftDock/CarriedStackPanel/VBox/StackRows

@onready var minimap_panel: PanelContainer = $MarginRoot/RightDock/MiniMapPanel
@onready var minimap_title: Label = $MarginRoot/RightDock/MiniMapPanel/VBox/HeaderRow/TitleLabel
@onready var minimap: MiniMap = $MarginRoot/RightDock/MiniMapPanel/VBox/MiniMap

@onready var balance_row: HBoxContainer = $MarginRoot/BottomCenterDock/StackCard/VBox/BalanceRow
@onready var stability_label: Label = $MarginRoot/BottomCenterDock/StackCard/VBox/BalanceRow/StabilityHeader
@onready var stability_bar: ProgressBar = $MarginRoot/BottomCenterDock/StackCard/VBox/BalanceRow/StabilityBar
@onready var stack_empty_label: Label = $MarginRoot/BottomCenterDock/StackCard/VBox/StackRow/StackEmptyLabel
@onready var stack_slots_box: HBoxContainer = $MarginRoot/BottomCenterDock/StackCard/VBox/StackRow/StackSlots

@onready var callout_label: Label = $MarginRoot/CalloutCenter/CalloutLabel

@onready var touch_dock: Control = $MarginRoot/TouchDock
@onready var joystick: VirtualJoystick = $MarginRoot/TouchDock/VirtualJoystick
@onready var grab_btn: Button = $MarginRoot/TouchDock/ActionButtons/TopRow/GrabBtn
@onready var pass_btn: Button = $MarginRoot/TouchDock/ActionButtons/TopRow/PassBtn
@onready var jump_btn: Button = $MarginRoot/TouchDock/ActionButtons/JumpBtn

var _slot_icons: Array[TextureRect] = []
var _stack_row_nodes: Array[PanelContainer] = []
var _code_textures: Dictionary = {}
var _dabba_icon_tex: Texture2D
var _callout_tween: Tween
var _current_prompt_key: String = ""
var _waypoint_nodes: Array[PanelContainer] = []

func _ready() -> void:
	layer = 10
	if root_margin != null:
		root_margin.theme = UITheme.get_theme()
	_dabba_icon_tex = load("res://assets/icons/dabba_icon.png")
	for c in [1, 2, 3, 4]:
		_code_textures[c] = load(GameState.get_dest_info(c)["icon_path"])

	for i in range(GameState.MAX_STACK_SIZE):
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(30, 30)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.visible = false
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack_slots_box.add_child(tr)
		_slot_icons.append(tr)

	_build_stack_row_pool(GameState.MAX_STACK_SIZE)
	_build_waypoint_pool(5)

	pause_btn.focus_mode = Control.FOCUS_NONE
	grab_btn.focus_mode = Control.FOCUS_NONE
	pass_btn.focus_mode = Control.FOCUS_NONE
	jump_btn.focus_mode = Control.FOCUS_NONE

	pause_btn.pressed.connect(func(): pause_requested.emit())
	joystick.vector_changed.connect(func(v: Vector2): joystick_moved.emit(v))
	grab_btn.pressed.connect(func(): interact_pressed.emit())
	pass_btn.pressed.connect(func(): pass_pressed.emit())
	jump_btn.pressed.connect(func(): jump_pressed.emit())

	Localization.language_changed.connect(_refresh_localized_labels)
	GameState.settings_changed.connect(_refresh_touch_visibility)
	get_viewport().size_changed.connect(_update_responsive_docks)

	callout_label.visible = false
	chain_badge.visible = false
	overtime_label.visible = false
	balance_row.visible = false
	carried_stack_panel.visible = false

	_refresh_localized_labels()
	_refresh_touch_visibility()
	_update_responsive_docks()

func _update_responsive_docks() -> void:
	if root_margin == null:
		return
	var vp_w := get_viewport().get_visible_rect().size.x
	var dock_top := 102.0 if vp_w < 1040.0 else 60.0
	if carried_stack_panel != null:
		carried_stack_panel.offset_top = dock_top
	if minimap_panel != null:
		minimap_panel.offset_top = dock_top
		minimap_panel.offset_bottom = dock_top + 130.0

func _build_stack_row_pool(count: int) -> void:
	var f_disp: Font = load(UITheme.FONT_DISPLAY_PATH)
	for _i in range(count):
		var row := PanelContainer.new()
		row.visible = false
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.12, 0.10, 0.85)
		sb.border_color = Color(0.45, 0.38, 0.30, 0.65)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		row.add_theme_stylebox_override("panel", sb)

		var hb := HBoxContainer.new()
		hb.name = "HBox"
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon)

		var dest_lbl := Label.new()
		dest_lbl.name = "DestLabel"
		dest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dest_lbl.add_theme_font_override("font", f_disp)
		dest_lbl.add_theme_font_size_override("font_size", 13)
		dest_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		dest_lbl.add_theme_constant_override("outline_size", 2)
		dest_lbl.text = "→ 1 • Chai Stall (12m)"
		hb.add_child(dest_lbl)

		var hot_lbl := Label.new()
		hot_lbl.name = "HotLabel"
		hot_lbl.visible = false
		hot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hot_lbl.add_theme_font_override("font", f_disp)
		hot_lbl.add_theme_font_size_override("font_size", 11)
		hot_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.18))
		hot_lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.04, 0.0, 0.95))
		hot_lbl.add_theme_constant_override("outline_size", 2)
		hot_lbl.text = "HOT"
		hb.add_child(hot_lbl)

		var next_pill := PanelContainer.new()
		next_pill.name = "NextPill"
		next_pill.visible = false
		next_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.98, 0.76, 0.16, 1.0)
		psb.set_corner_radius_all(6)
		psb.content_margin_left = 5
		psb.content_margin_right = 5
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		next_pill.add_theme_stylebox_override("panel", psb)
		hb.add_child(next_pill)

		var next_lbl := Label.new()
		next_lbl.name = "NextLabel"
		next_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		next_lbl.add_theme_font_override("font", f_disp)
		next_lbl.add_theme_font_size_override("font_size", 10)
		next_lbl.add_theme_color_override("font_color", Color(0.12, 0.06, 0.02))
		next_lbl.text = "NEXT"
		next_pill.add_child(next_lbl)

		stack_rows_box.add_child(row)
		_stack_row_nodes.append(row)

func _build_waypoint_pool(count: int) -> void:
	var f_disp: Font = load(UITheme.FONT_DISPLAY_PATH)
	for _i in range(count):
		var pc := PanelContainer.new()
		pc.visible = false
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.custom_minimum_size = Vector2(96, 36)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.08, 0.06, 0.92)
		sb.border_color = Color(1.0, 0.85, 0.25, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 7
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		pc.add_theme_stylebox_override("panel", sb)

		var hb := HBoxContainer.new()
		hb.name = "HBox"
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		pc.add_child(hb)

		var arrow := Label.new()
		arrow.name = "Arrow"
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.add_theme_font_override("font", f_disp)
		arrow.add_theme_font_size_override("font_size", 16)
		arrow.text = "▶"
		hb.add_child(arrow)

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon)

		var dist_lbl := Label.new()
		dist_lbl.name = "DistLabel"
		dist_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dist_lbl.add_theme_font_override("font", f_disp)
		dist_lbl.add_theme_font_size_override("font_size", 13)
		dist_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
		dist_lbl.add_theme_constant_override("outline_size", 2)
		dist_lbl.text = "#1 • 18m"
		hb.add_child(dist_lbl)

		waypoint_layer.add_child(pc)
		_waypoint_nodes.append(pc)

func _refresh_touch_visibility() -> void:
	if touch_dock != null:
		touch_dock.visible = GameState.show_touch_controls

func _refresh_localized_labels(_lang: String = "") -> void:
	stability_label.text = Localization.tr_key("hud_stability")
	pass_btn.text = Localization.tr_key("btn_pass")
	jump_btn.text = Localization.tr_key("btn_jump")
	overtime_label.text = Localization.tr_key("hud_overtime")
	stack_empty_label.text = Localization.tr_key("stack_empty")
	stack_panel_title.text = Localization.tr_key("stack_panel_title")
	minimap_title.text = Localization.tr_key("minimap_title")
	if _current_prompt_key == "prompt_deliver":
		grab_btn.text = Localization.tr_key("btn_drop")
	else:
		grab_btn.text = Localization.tr_key("btn_grab")

func configure_mode(mode: int) -> void:
	team_scores_box.visible = (mode == GameState.GameMode.TEAM_EXPRESS)

func update_timer(seconds_left: float, is_overtime: bool) -> void:
	var secs := maxi(0, int(ceilf(seconds_left)))
	var mins := secs / 60
	var rem := secs % 60
	timer_label.text = "%d:%02d" % [mins, rem]
	overtime_label.visible = is_overtime
	timer_label.visible = not is_overtime
	if seconds_left <= 15.0 and not is_overtime:
		timer_label.modulate = Color(1.0, 0.35, 0.30)
	else:
		timer_label.modulate = Color.WHITE

func update_score(score: int, deliveries: int, target_deliveries: int, chain: int) -> void:
	score_label.text = "%s: %d" % [Localization.tr_key("hud_score"), score]
	if target_deliveries > 0:
		deliveries_label.text = "%s: %d/%d" % [Localization.tr_key("hud_deliveries"), deliveries, target_deliveries]
	else:
		deliveries_label.text = "%s: %d" % [Localization.tr_key("hud_deliveries"), deliveries]
	chain_badge.visible = chain >= 1
	if chain >= 1:
		chain_label.text = "%s x%d" % [Localization.tr_key("hud_chain"), chain]

func update_team_scores(saffron_pts: int, monsoon_pts: int) -> void:
	saffron_score_label.text = "%s %d" % [Localization.tr_key("hud_saffron"), saffron_pts]
	monsoon_score_label.text = "%s %d" % [Localization.tr_key("hud_monsoon"), monsoon_pts]

func update_player_stack(stack: Array[DabbaBox], stability: float) -> void:
	var count := stack.size()
	balance_row.visible = (count >= 2)
	stability_bar.value = stability
	var bar_fill := stability_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if bar_fill != null:
		if stability < 35.0:
			bar_fill.bg_color = Color(0.92, 0.22, 0.20)
		elif stability < 65.0:
			bar_fill.bg_color = Color(0.98, 0.68, 0.14)
		else:
			bar_fill.bg_color = Color(0.24, 0.86, 0.42)

	stack_empty_label.visible = (count == 0)
	stack_slots_box.visible = (count > 0)
	for i in range(_slot_icons.size()):
		if i < count and is_instance_valid(stack[i]):
			var code: int = stack[i].dest_code
			_slot_icons[i].texture = _code_textures.get(code, _code_textures[1])
			_slot_icons[i].modulate = Color.WHITE
			_slot_icons[i].visible = true
		else:
			_slot_icons[i].visible = false

	pass_btn.disabled = (count == 0)

func update_stack_destinations(
	stack: Array[DabbaBox],
	player_pos: Vector3,
	zone_positions: Dictionary,
	nearest_code: int,
	at_zone_code: int
) -> void:
	if carried_stack_panel == null:
		return
	var valid_boxes: Array[DabbaBox] = []
	for d in stack:
		if is_instance_valid(d):
			valid_boxes.append(d)

	if valid_boxes.is_empty():
		carried_stack_panel.visible = false
		return

	carried_stack_panel.visible = true
	stack_panel_count.text = "%d/%d" % [valid_boxes.size(), GameState.MAX_STACK_SIZE]

	var focus_code := at_zone_code if (at_zone_code > 0 and _has_code(valid_boxes, at_zone_code)) else nearest_code
	var next_marked := false

	# List top-of-stack first so top box matches [F] PASS order and physical stack
	var n := valid_boxes.size()
	for row_idx in range(_stack_row_nodes.size()):
		var row := _stack_row_nodes[row_idx]
		if row_idx >= n:
			row.visible = false
			continue
		var dabba := valid_boxes[n - 1 - row_idx]
		var code := dabba.dest_code
		var info := GameState.get_dest_info(code)
		var col: Color = info["color"]
		var spot_name := GameState.get_dest_display_name(code)

		var dist_m := 0
		if zone_positions.has(code):
			var z_pos: Vector3 = zone_positions[code]
			dist_m = int(roundf(Vector2(player_pos.x - z_pos.x, player_pos.z - z_pos.z).length()))

		var is_at_pad := (at_zone_code > 0 and code == at_zone_code)
		var is_focus := (code == focus_code)
		var show_badge := false
		if is_at_pad:
			show_badge = true
		elif is_focus and not next_marked:
			show_badge = true
			next_marked = true

		row.visible = true
		var sb := row.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			if is_at_pad:
				sb.bg_color = Color(0.10, 0.36, 0.18, 0.96)
				sb.border_color = Color(0.45, 1.0, 0.58, 1.0)
				sb.set_border_width_all(2)
			elif show_badge:
				sb.bg_color = Color(col.r * 0.28 + 0.08, col.g * 0.28 + 0.07, col.b * 0.28 + 0.06, 0.96)
				sb.border_color = Color(1.0, 0.90, 0.32, 1.0)
				sb.set_border_width_all(2)
			elif is_focus:
				sb.bg_color = Color(col.r * 0.20 + 0.08, col.g * 0.20 + 0.07, col.b * 0.20 + 0.06, 0.90)
				sb.border_color = col
				sb.set_border_width_all(1)
			else:
				sb.bg_color = Color(0.14, 0.11, 0.09, 0.84)
				sb.border_color = Color(col.r, col.g, col.b, 0.60)
				sb.set_border_width_all(1)

		var icon := row.get_node("HBox/Icon") as TextureRect
		if icon != null:
			icon.texture = _code_textures.get(code, _dabba_icon_tex)

		var dest_lbl := row.get_node("HBox/DestLabel") as Label
		if dest_lbl != null:
			if is_at_pad:
				dest_lbl.text = "★ %s" % spot_name
				dest_lbl.modulate = Color(0.65, 1.0, 0.72)
			else:
				dest_lbl.text = "▶ %s (%dm)" % [spot_name, dist_m]
				dest_lbl.modulate = Color(1.0, 0.98, 0.86) if show_badge else Color(0.92, 0.90, 0.86)

		var hot_lbl := row.get_node("HBox/HotLabel") as Label
		if hot_lbl != null:
			hot_lbl.visible = dabba.is_hot
			hot_lbl.text = Localization.tr_key("stack_hot_badge")

		var next_pill := row.get_node("HBox/NextPill") as PanelContainer
		if next_pill != null:
			next_pill.visible = show_badge
			if show_badge:
				var psb := next_pill.get_theme_stylebox("panel") as StyleBoxFlat
				if psb != null:
					psb.bg_color = Color(0.36, 0.96, 0.50, 1.0) if is_at_pad else Color(1.0, 0.84, 0.22, 1.0)
				var nl := next_pill.get_node("NextLabel") as Label
				if nl != null:
					nl.text = Localization.tr_key("stack_drop_badge") if is_at_pad else Localization.tr_key("stack_next_badge")

func _has_code(boxes: Array[DabbaBox], code: int) -> bool:
	for b in boxes:
		if is_instance_valid(b) and b.dest_code == code:
			return true
	return false

func update_minimap(
	p_bounds_x: float,
	p_bounds_z: float,
	p_map_id: String,
	p_player: Courier,
	p_racks: Array,
	p_zones: Array,
	p_teammates: Array,
	p_rivals: Array
) -> void:
	if minimap != null:
		minimap.update_data(p_bounds_x, p_bounds_z, p_map_id, p_player, p_racks, p_zones, p_teammates, p_rivals)

func set_context_prompt(prompt_key: String) -> void:
	_current_prompt_key = prompt_key
	grab_btn.text = Localization.tr_key("btn_drop") if prompt_key == "prompt_deliver" else Localization.tr_key("btn_grab")

func update_live_hint(
	stack: Array[DabbaBox],
	prompt_key: String,
	pass_info: Dictionary,
	nearest_code: int = 0,
	nearest_dist: float = -1.0
) -> void:
	if stack.is_empty():
		objective_icon.texture = _dabba_icon_tex
		if prompt_key == "prompt_pickup":
			objective_label.text = Localization.tr_key("hint_empty_near")
			objective_label.modulate = Color(0.45, 1.0, 0.58)
		else:
			objective_label.text = Localization.tr_key("hint_empty")
			objective_label.modulate = Color(1.0, 0.94, 0.68)
		return

	var top_d := stack[stack.size() - 1]
	if not is_instance_valid(top_d):
		return
	var code := nearest_code if nearest_code > 0 else top_d.dest_code
	objective_icon.texture = _code_textures.get(code, _dabba_icon_tex)
	var zone_name := GameState.get_dest_display_name(code)
	var dist_int := maxi(0, int(roundf(nearest_dist)))

	if prompt_key == "prompt_deliver":
		objective_label.text = Localization.tr_key("prompt_deliver") % zone_name
		objective_label.modulate = Color(0.45, 1.0, 0.58)
	elif bool(pass_info.get("is_teammate", false)):
		if nearest_dist >= 0.0:
			objective_label.text = Localization.tr_key("hint_next_stop_pass") % [zone_name, dist_int]
		else:
			objective_label.text = Localization.tr_key("hint_deliver_or_pass") % zone_name
		objective_label.modulate = Color(0.75, 1.0, 0.85)
	elif stack.size() > 1:
		if nearest_dist >= 0.0:
			objective_label.text = Localization.tr_key("hint_next_stop_multi") % [zone_name, dist_int, stack.size()]
		else:
			objective_label.text = Localization.tr_key("hint_carrying_multi") % stack.size()
		objective_label.modulate = Color(1.0, 0.95, 0.72)
	else:
		if nearest_dist >= 0.0:
			objective_label.text = Localization.tr_key("hint_next_stop") % [zone_name, dist_int]
		else:
			objective_label.text = Localization.tr_key("hint_deliver") % zone_name
		objective_label.modulate = Color(1.0, 0.95, 0.72)

func update_waypoints(cam: Camera3D, targets: Array) -> void:
	if cam == null or waypoint_layer == null:
		return
	var vp_size := waypoint_layer.size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var center := vp_size * 0.5
	var pill_w := 104.0
	var pill_h := 36.0
	var min_x := 12.0
	var max_x := vp_size.x - pill_w - 12.0
	var min_y := 102.0
	var max_y := vp_size.y - pill_h - 14.0

	var used := 0
	for item in targets:
		if used >= _waypoint_nodes.size():
			break
		var world_pos: Vector3 = item["world_pos"]
		var code: int = int(item.get("code", 0))
		var dist_m: int = maxi(0, int(roundf(float(item.get("distance", 0.0)))))
		var col: Color = item.get("color", Color(1.0, 0.85, 0.25))
		var is_behind := cam.is_position_behind(world_pos)
		var screen_pos := cam.unproject_position(world_pos)
		if is_behind:
			screen_pos = center + (center - screen_pos).normalized() * 1200.0

		var on_screen := (
			not is_behind
			and screen_pos.x >= 20.0
			and screen_pos.x <= vp_size.x - 20.0
			and screen_pos.y >= 88.0
			and screen_pos.y <= vp_size.y - 42.0
		)
		if on_screen:
			continue

		var dir := (screen_pos - center)
		if dir.length() < 0.001:
			dir = Vector2.UP
		else:
			dir = dir.normalized()

		# Intersect ray from screen center with safe border rectangle
		var safe_half_x := maxf(40.0, (max_x - min_x) * 0.5)
		var safe_half_y := maxf(40.0, (max_y - min_y) * 0.5)
		var safe_center := Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)
		var tx := safe_half_x / absf(dir.x) if absf(dir.x) > 0.0001 else 99999.0
		var ty := safe_half_y / absf(dir.y) if absf(dir.y) > 0.0001 else 99999.0
		var edge_pt := safe_center + dir * minf(tx, ty)
		var clamped := Vector2(
			clampf(edge_pt.x, min_x, max_x),
			clampf(edge_pt.y, min_y, max_y)
		)

		# Keep clear of bottom touch controls when enabled
		if GameState.show_touch_controls:
			if clamped.x < 156.0 and clamped.y > vp_size.y - 160.0:
				clamped.y = vp_size.y - 160.0
			elif clamped.x + pill_w > vp_size.x - 200.0 and clamped.y > vp_size.y - 144.0:
				clamped.y = vp_size.y - 144.0

		var pc := _waypoint_nodes[used]
		used += 1
		pc.visible = true
		pc.position = clamped

		var sb := pc.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = col

		var arrow := pc.get_node("HBox/Arrow") as Label
		if arrow != null:
			arrow.modulate = col
			if absf(dir.x) > absf(dir.y):
				arrow.text = "▶" if dir.x > 0.0 else "◀"
			else:
				arrow.text = "▼" if dir.y > 0.0 else "▲"

		var icon := pc.get_node("HBox/Icon") as TextureRect
		if icon != null:
			icon.texture = _code_textures.get(code, _dabba_icon_tex) if code > 0 else _dabba_icon_tex

		var dist_lbl := pc.get_node("HBox/DistLabel") as Label
		if dist_lbl != null:
			if code > 0:
				dist_lbl.text = "#%d • %dm" % [code, dist_m]
			else:
				dist_lbl.text = "%dm" % dist_m

	for i in range(used, _waypoint_nodes.size()):
		_waypoint_nodes[i].visible = false

func show_callout(text: String, col: Color = Color(1.0, 0.88, 0.28)) -> void:
	callout_label.text = text
	callout_label.modulate = col
	callout_label.visible = true
	callout_label.scale = Vector2(0.75, 0.75)
	callout_label.pivot_offset = callout_label.size * 0.5
	if _callout_tween != null:
		_callout_tween.kill()
	_callout_tween = create_tween()
	_callout_tween.tween_property(callout_label, "scale", Vector2(1.1, 1.1), 0.14)
	_callout_tween.tween_property(callout_label, "scale", Vector2(1.0, 1.0), 0.10)
	_callout_tween.tween_interval(0.95)
	_callout_tween.tween_property(callout_label, "modulate:a", 0.0, 0.30)
	_callout_tween.tween_callback(func(): callout_label.visible = false)
