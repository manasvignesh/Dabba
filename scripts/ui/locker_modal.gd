extends CanvasLayer
class_name LockerModal

signal closed

@onready var root_margin: MarginContainer = $MarginRoot
@onready var title_label: Label = $MarginRoot/Center/Panel/VBox/HeaderRow/TitleLabel
@onready var deliveries_val: Label = $MarginRoot/Center/Panel/VBox/HeaderRow/ProgressBox/DeliveriesVal
@onready var stars_val: Label = $MarginRoot/Center/Panel/VBox/HeaderRow/ProgressBox/StarsVal
@onready var close_btn: Button = $MarginRoot/Center/Panel/VBox/HeaderRow/CloseBtn

@onready var viewport_container: SubViewportContainer = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/ViewportContainer
@onready var sub_viewport: SubViewport = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/ViewportContainer/SubViewport
@onready var preview_stage: Node3D = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/ViewportContainer/SubViewport/PreviewStage
@onready var preview_courier: Node3D = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/ViewportContainer/SubViewport/PreviewStage/CourierModel
@onready var preview_stack: Node3D = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/ViewportContainer/SubViewport/PreviewStage/StackPreview
@onready var outfit_label: Label = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/OutfitLabel
@onready var skin_label: Label = $MarginRoot/Center/Panel/VBox/BodyHBox/PreviewPanel/VBox/SkinLabel

@onready var outfits_tab_btn: Button = $MarginRoot/Center/Panel/VBox/BodyHBox/RightVBox/TabsRow/OutfitsTabBtn
@onready var skins_tab_btn: Button = $MarginRoot/Center/Panel/VBox/BodyHBox/RightVBox/TabsRow/SkinsTabBtn
@onready var items_grid: GridContainer = $MarginRoot/Center/Panel/VBox/BodyHBox/RightVBox/Scroll/ItemsGrid

var _active_tab: String = "outfits"
var _preview_outfit_id: String = "classic_saffron"
var _preview_skin_id: String = "steel_classic"

func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	if root_margin != null:
		root_margin.theme = UITheme.get_theme()
	if viewport_container != null:
		viewport_container.visible = false
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	# Pose preview courier arms holding stack
	var arm_l := preview_courier.find_child("ArmL", true, false) as Node3D
	var arm_r := preview_courier.find_child("ArmR", true, false) as Node3D
	if arm_l != null:
		arm_l.rotation.x = -2.65
	if arm_r != null:
		arm_r.rotation.x = -2.65

	outfits_tab_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_active_tab = "outfits"
		_rebuild_grid()
	)
	skins_tab_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_active_tab = "skins"
		_rebuild_grid()
	)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if viewport_container != null:
			viewport_container.visible = false
		if sub_viewport != null:
			sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		visible = false
		closed.emit()
	)

	GameState.stats_updated.connect(_refresh_header)
	GameState.cosmetics_changed.connect(_on_cosmetics_changed)

func open_modal() -> void:
	_preview_outfit_id = GameState.equipped_outfit
	_preview_skin_id = GameState.equipped_skin
	_refresh_header()
	_update_3d_preview()
	_rebuild_grid()
	if viewport_container != null:
		viewport_container.visible = true
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true

func _process(delta: float) -> void:
	if visible and preview_stage != null:
		preview_stage.rotate_y(delta * 0.75)

func _on_cosmetics_changed() -> void:
	_preview_outfit_id = GameState.equipped_outfit
	_preview_skin_id = GameState.equipped_skin
	_update_3d_preview()
	if visible:
		_rebuild_grid()

func _refresh_header() -> void:
	title_label.text = Localization.tr_key("locker_title")
	deliveries_val.text = "%d" % GameState.total_deliveries
	stars_val.text = "%d" % GameState.total_stars
	outfits_tab_btn.text = Localization.tr_key("locker_tab_outfits")
	skins_tab_btn.text = Localization.tr_key("locker_tab_skins")
	close_btn.text = Localization.tr_key("close")

func _update_3d_preview() -> void:
	var o_cfg := GameState.get_outfit_config(_preview_outfit_id)
	var tunic: Color = o_cfg.get("tunic", Color(0.96, 0.52, 0.10))
	var cap: Color = o_cfg.get("cap", Color(0.98, 0.96, 0.90))
	var accent: Color = o_cfg.get("accent", Color(0.08, 0.56, 0.58))
	var pants: Color = o_cfg.get("pants", Color(0.18, 0.20, 0.26))
	var met := float(o_cfg.get("metallic", 0.0))
	var em := float(o_cfg.get("emission", 0.0))

	_tint_mesh(preview_courier, "MatTunic", tunic, met, em)
	_tint_mesh(preview_courier, "MatCap", cap, met * 0.5, 0.0)
	_tint_mesh(preview_courier, "MatAccent", accent, met * 0.5, em * 0.5)
	_tint_mesh(preview_courier, "MatPants", pants, 0.0, 0.0)

	var s_cfg := GameState.get_skin_config(_preview_skin_id)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = s_cfg.get("body_color", Color(0.92, 0.90, 0.86))
	body_mat.metallic = float(s_cfg.get("metallic", 0.32))
	body_mat.roughness = float(s_cfg.get("roughness", 0.32))
	var tex_path := str(s_cfg.get("texture_path", ""))
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		body_mat.albedo_texture = load(tex_path)
		body_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = s_cfg.get("trim_color", Color(0.26, 0.29, 0.34))
	trim_mat.metallic = float(s_cfg.get("metallic", 0.32))
	trim_mat.roughness = float(s_cfg.get("roughness", 0.34))
	var em_e := float(s_cfg.get("emission_energy", 0.0))
	if em_e > 0.01:
		trim_mat.emission_enabled = true
		trim_mat.emission = s_cfg.get("emission_color", Color(0.14, 0.88, 0.96))
		trim_mat.emission_energy_multiplier = em_e

	for idx in range(preview_stack.get_child_count()):
		var d_node := preview_stack.get_child(idx)
		var info := GameState.get_dest_info(idx + 1)
		var band_mat := StandardMaterial3D.new()
		band_mat.albedo_color = info["color"]
		band_mat.roughness = 0.30
		for part_name in ["DabbaBand", "DabbaLid"]:
			var p := d_node.find_child(part_name, true, false) as MeshInstance3D
			if p != null:
				p.set_surface_override_material(0, band_mat)
		var b_mi := d_node.find_child("DabbaBody", true, false) as MeshInstance3D
		if b_mi != null:
			b_mi.set_surface_override_material(0, body_mat)
		for t_name in ["DabbaRimBottom", "ClaspL", "ClaspR", "HandleTop", "HandleL", "HandleR"]:
			var t_mi := d_node.find_child(t_name, true, false) as MeshInstance3D
			if t_mi != null:
				t_mi.set_surface_override_material(0, trim_mat)

	outfit_label.text = "Outfit: %s" % str(o_cfg.get("name", ""))
	skin_label.text = "Lunchbox: %s" % str(s_cfg.get("name", ""))

func _tint_mesh(node: Node, target_mat_name: String, col: Color, metallic: float, emission_strength: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.mesh.surface_get_material(s)
				if sm != null and sm.resource_name.begins_with(target_mat_name):
					var nmat := StandardMaterial3D.new()
					nmat.albedo_color = col
					nmat.roughness = 0.65 if metallic <= 0.05 else 0.35
					nmat.metallic = metallic
					if emission_strength > 0.01:
						nmat.emission_enabled = true
						nmat.emission = col
						nmat.emission_energy_multiplier = emission_strength
					mi.set_surface_override_material(s, nmat)
	for ch in node.get_children():
		_tint_mesh(ch, target_mat_name, col, metallic, emission_strength)

func _style_tabs() -> void:
	var active_sb := UITheme.make_card_style(Color(0.92, 0.46, 0.12, 1.0), Color(1.0, 0.88, 0.42, 1.0), 10)
	var inactive_sb := UITheme.make_card_style(Color(0.20, 0.16, 0.14, 0.92), Color(0.55, 0.45, 0.36, 0.8), 10)
	outfits_tab_btn.add_theme_stylebox_override("normal", active_sb if _active_tab == "outfits" else inactive_sb)
	skins_tab_btn.add_theme_stylebox_override("normal", active_sb if _active_tab == "skins" else inactive_sb)

func _rebuild_grid() -> void:
	_style_tabs()
	for ch in items_grid.get_children():
		ch.queue_free()

	if _active_tab == "outfits":
		for cfg in GameState.OUTFITS:
			items_grid.add_child(_make_item_card(cfg, true))
	else:
		for cfg in GameState.DABBA_SKINS:
			items_grid.add_child(_make_item_card(cfg, false))

func _make_item_card(cfg: Dictionary, is_outfit: bool) -> PanelContainer:
	var id := str(cfg["id"])
	var unlocked := GameState.is_outfit_unlocked(id) if is_outfit else GameState.is_skin_unlocked(id)
	var equipped := (GameState.equipped_outfit == id) if is_outfit else (GameState.equipped_skin == id)
	var can_unlock := GameState.can_unlock_outfit(id) if is_outfit else GameState.can_unlock_skin(id)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col := Color(0.26, 0.92, 0.56, 1.0) if equipped else (Color(1.0, 0.86, 0.24, 1.0) if can_unlock else Color(0.45, 0.36, 0.28, 0.85))
	var bg_col := Color(0.18, 0.14, 0.11, 0.94) if unlocked or can_unlock else Color(0.12, 0.10, 0.09, 0.88)
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(bg_col, border_col, 12))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)

	# Color swatch(es)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(30, 30)
	swatch.color = cfg.get("tunic", cfg.get("body_color", Color.WHITE)) if is_outfit else cfg.get("body_color", Color.WHITE)
	top.add_child(swatch)

	var accent_swatch := ColorRect.new()
	accent_swatch.custom_minimum_size = Vector2(12, 30)
	accent_swatch.color = cfg.get("cap", Color.WHITE) if is_outfit else cfg.get("trim_color", Color.GRAY)
	top.add_child(accent_swatch)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_override("font", load(UITheme.FONT_DISPLAY_PATH))
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	name_lbl.text = str(cfg.get("name", ""))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.80, 0.74))
	desc_lbl.text = str(cfg.get("tagline", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc_lbl)

	var req_d := int(cfg.get("req_deliveries", 0))
	var req_s := int(cfg.get("req_stars", 0))
	var req_parts: Array[String] = []
	if req_d > 0:
		req_parts.append("%d/%d Deliveries" % [mini(GameState.total_deliveries, req_d), req_d])
	if req_s > 0:
		req_parts.append("%d/%d Stars" % [mini(GameState.total_stars, req_s), req_s])

	var req_lbl := Label.new()
	req_lbl.add_theme_font_size_override("font_size", 13)
	if unlocked:
		req_lbl.text = "Unlocked"
		req_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.58))
	elif can_unlock:
		req_lbl.text = "Ready to unlock!"
		req_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	else:
		req_lbl.text = "Needs: " + " & ".join(req_parts)
		req_lbl.add_theme_color_override("font_color", Color(0.96, 0.62, 0.42))
	vb.add_child(req_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)

	var preview_btn := Button.new()
	preview_btn.text = "VIEW"
	preview_btn.add_theme_font_size_override("font_size", 14)
	preview_btn.focus_mode = Control.FOCUS_NONE
	preview_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if is_outfit:
			_preview_outfit_id = id
		else:
			_preview_skin_id = id
		_update_3d_preview()
	)
	btn_row.add_child(preview_btn)

	var action_btn := Button.new()
	action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_btn.add_theme_font_size_override("font_size", 15)
	action_btn.focus_mode = Control.FOCUS_NONE
	if equipped:
		action_btn.text = Localization.tr_key("locker_equipped")
		action_btn.disabled = true
	elif unlocked:
		action_btn.text = Localization.tr_key("locker_equip")
		var equip_sb := UITheme.make_card_style(Color(0.08, 0.58, 0.54, 1.0), Color(0.60, 0.98, 0.90, 1.0), 10)
		action_btn.add_theme_stylebox_override("normal", equip_sb)
		action_btn.pressed.connect(func():
			AudioManager.play_sfx("stack")
			if is_outfit:
				GameState.equip_outfit(id)
			else:
				GameState.equip_skin(id)
		)
	elif can_unlock:
		action_btn.text = Localization.tr_key("locker_unlock")
		var unlock_sb := UITheme.make_card_style(Color(0.95, 0.62, 0.08, 1.0), Color(1.0, 0.94, 0.52, 1.0), 10)
		action_btn.add_theme_stylebox_override("normal", unlock_sb)
		action_btn.pressed.connect(func():
			AudioManager.play_sfx("chain")
			if is_outfit:
				GameState.unlock_outfit(id)
			else:
				GameState.unlock_skin(id)
		)
	else:
		action_btn.text = Localization.tr_key("locker_locked")
		action_btn.disabled = true

	btn_row.add_child(action_btn)
	return card
