extends Control
class_name MainMenu

@onready var root_margin: MarginContainer = $MarginRoot
@onready var title_label: Label = $MarginRoot/MainVBox/HeaderBox/TitleRow/TitleText/TitleLabel
@onready var subtitle_label: Label = $MarginRoot/MainVBox/HeaderBox/TitleRow/TitleText/SubtitleLabel

@onready var solo_btn: Button = $MarginRoot/MainVBox/ModePanel/ModeGrid/SoloCard/VBox/SoloBtn
@onready var solo_desc: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/SoloCard/VBox/SoloDesc
@onready var solo_best: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/SoloCard/VBox/SoloBest

@onready var endless_btn: Button = $MarginRoot/MainVBox/ModePanel/ModeGrid/EndlessCard/VBox/EndlessBtn
@onready var endless_desc: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/EndlessCard/VBox/EndlessDesc
@onready var endless_best: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/EndlessCard/VBox/EndlessBest

@onready var team_btn: Button = $MarginRoot/MainVBox/ModePanel/ModeGrid/TeamCard/VBox/TeamBtn
@onready var team_desc: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/TeamCard/VBox/TeamDesc
@onready var team_best: Label = $MarginRoot/MainVBox/ModePanel/ModeGrid/TeamCard/VBox/TeamBest

@onready var stats_label: Label = $MarginRoot/MainVBox/FooterRow/StatsLabel
@onready var locker_btn: Button = $MarginRoot/MainVBox/FooterRow/LockerBtn
@onready var tutorial_btn: Button = $MarginRoot/MainVBox/FooterRow/TutorialBtn
@onready var settings_btn: Button = $MarginRoot/MainVBox/FooterRow/SettingsBtn

@onready var route_modal: CanvasLayer = $RouteSelectModal
@onready var route_title: Label = $RouteSelectModal/MarginRoot/Center/Panel/VBox/TitleLabel
@onready var route_map_btn_neigh: Button = $RouteSelectModal/MarginRoot/Center/Panel/VBox/MapSwitchRow/MapBtnNeighborhood
@onready var route_map_btn_monsoon: Button = $RouteSelectModal/MarginRoot/Center/Panel/VBox/MapSwitchRow/MapBtnMonsoon
@onready var route_back_btn: Button = $RouteSelectModal/MarginRoot/Center/Panel/VBox/BackBtn
@onready var route_buttons: Array[Button] = [
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route1/Btn,
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route2/Btn,
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route3/Btn,
]
@onready var route_descs: Array[Label] = [
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route1/Desc,
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route2/Desc,
	$RouteSelectModal/MarginRoot/Center/Panel/VBox/Route3/Desc,
]

@onready var map_modal: CanvasLayer = $MapSelectModal
@onready var map_modal_title: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/TitleLabel
@onready var neigh_name_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/NeighborhoodCard/VBox/NameLabel
@onready var neigh_badge_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/NeighborhoodCard/VBox/BadgeLabel
@onready var neigh_desc_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/NeighborhoodCard/VBox/DescLabel
@onready var neigh_play_btn: Button = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/NeighborhoodCard/VBox/PlayBtn
@onready var monsoon_name_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/MonsoonCard/VBox/NameLabel
@onready var monsoon_badge_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/MonsoonCard/VBox/BadgeLabel
@onready var monsoon_desc_lbl: Label = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/MonsoonCard/VBox/DescLabel
@onready var monsoon_play_btn: Button = $MapSelectModal/MarginRoot/Center/Panel/VBox/MapsRow/MonsoonCard/VBox/PlayBtn
@onready var map_back_btn: Button = $MapSelectModal/MarginRoot/Center/Panel/VBox/BackBtn

@onready var tutorial_modal: CanvasLayer = $TutorialModal
@onready var tutorial_title: Label = $TutorialModal/MarginRoot/Center/Panel/VBox/TitleLabel
@onready var tutorial_body: Label = $TutorialModal/MarginRoot/Center/Panel/VBox/BodyLabel
@onready var tutorial_close_btn: Button = $TutorialModal/MarginRoot/Center/Panel/VBox/CloseBtn
@onready var zone_legend_labels: Array[Label] = [
	$TutorialModal/MarginRoot/Center/Panel/VBox/CodeLegend/Z1/Label,
	$TutorialModal/MarginRoot/Center/Panel/VBox/CodeLegend/Z2/Label,
	$TutorialModal/MarginRoot/Center/Panel/VBox/CodeLegend/Z3/Label,
	$TutorialModal/MarginRoot/Center/Panel/VBox/CodeLegend/Z4/Label,
]

@onready var locker_modal: LockerModal = $LockerModal
@onready var settings_modal: SettingsModal = $SettingsModal

func _ready() -> void:
	PillowfortGamepad.clear_controls()
	theme = UITheme.get_theme()
	if route_modal.has_node("MarginRoot"):
		route_modal.get_node("MarginRoot").theme = UITheme.get_theme()
	if map_modal.has_node("MarginRoot"):
		map_modal.get_node("MarginRoot").theme = UITheme.get_theme()
	if tutorial_modal.has_node("MarginRoot"):
		tutorial_modal.get_node("MarginRoot").theme = UITheme.get_theme()

	solo_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_refresh_route_modal()
		route_modal.visible = true
	)
	endless_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.current_mode = GameState.GameMode.ENDLESS
		map_modal.visible = true
	)
	team_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.current_mode = GameState.GameMode.TEAM_EXPRESS
		map_modal.visible = true
	)

	route_map_btn_neigh.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.selected_map_id = "neighborhood"
		_refresh_route_modal()
	)
	route_map_btn_monsoon.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.selected_map_id = "monsoon_market"
		_refresh_route_modal()
	)

	for i in range(3):
		var rid := i + 1
		route_buttons[i].pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.current_mode = GameState.GameMode.SOLO
			GameState.current_solo_route_id = rid
			get_tree().change_scene_to_file("res://scenes/game_match.tscn")
		)

	route_back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		route_modal.visible = false
	)

	neigh_play_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.selected_map_id = "neighborhood"
		get_tree().change_scene_to_file("res://scenes/game_match.tscn")
	)
	monsoon_play_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.selected_map_id = "monsoon_market"
		get_tree().change_scene_to_file("res://scenes/game_match.tscn")
	)
	map_back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		map_modal.visible = false
	)

	locker_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		locker_modal.open_modal()
	)
	tutorial_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		tutorial_modal.visible = true
	)
	tutorial_close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		tutorial_modal.visible = false
	)
	settings_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		settings_modal.open_modal()
	)

	Localization.language_changed.connect(_refresh_texts)
	GameState.stats_updated.connect(_refresh_texts)
	GameState.cosmetics_changed.connect(_refresh_texts)
	_refresh_texts()

func _refresh_route_modal() -> void:
	var active_sb := UITheme.make_card_style(Color(0.92, 0.46, 0.12, 1.0), Color(1.0, 0.88, 0.42, 1.0), 10)
	var inactive_sb := UITheme.make_card_style(Color(0.20, 0.16, 0.14, 0.92), Color(0.55, 0.45, 0.36, 0.8), 10)
	var is_neigh := (GameState.selected_map_id == "neighborhood")
	route_map_btn_neigh.add_theme_stylebox_override("normal", active_sb if is_neigh else inactive_sb)
	route_map_btn_monsoon.add_theme_stylebox_override("normal", active_sb if not is_neigh else inactive_sb)

	for i in range(3):
		var cfg := GameState.get_solo_route_config(i + 1)
		var stars := GameState.get_map_solo_stars(GameState.selected_map_id, i + 1)
		var star_str := ""
		for s in range(3):
			star_str += "★" if s < stars else "☆"
		route_buttons[i].text = "%s  %s" % [Localization.tr_key(cfg["name_key"]), star_str]
		route_descs[i].text = Localization.tr_key(cfg["desc_key"])

func _refresh_texts(_lang: String = "") -> void:
	title_label.text = Localization.tr_key("game_title")
	subtitle_label.text = Localization.tr_key("game_subtitle")

	solo_btn.text = Localization.tr_key("play_solo")
	solo_desc.text = Localization.tr_key("play_solo_desc")
	solo_best.text = "%s: %d" % [Localization.tr_key("best_score"), GameState.best_solo_score]

	endless_btn.text = Localization.tr_key("play_endless")
	endless_desc.text = Localization.tr_key("play_endless_desc")
	endless_best.text = "%s: %d" % [Localization.tr_key("best_score"), GameState.best_endless_score]

	team_btn.text = Localization.tr_key("play_team")
	team_desc.text = Localization.tr_key("play_team_desc")
	team_best.text = "%s: %d" % [Localization.tr_key("best_score"), GameState.best_team_score]

	stats_label.text = "%s: %d  |  ★ %s: %d  |  %s: x%d" % [
		Localization.tr_key("total_deliveries"), GameState.total_deliveries,
		Localization.tr_key("total_stars"), GameState.total_stars,
		Localization.tr_key("best_chain"), GameState.best_chain
	]

	var unlocked_cnt := GameState.get_unlocked_cosmetic_count()
	var total_cnt := GameState.get_total_cosmetic_count()
	if GameState.has_any_unlockable_cosmetic():
		locker_btn.text = "%s (%d/%d) NEW!" % [Localization.tr_key("locker_btn"), unlocked_cnt, total_cnt]
		locker_btn.add_theme_stylebox_override("normal", UITheme.make_card_style(Color(0.95, 0.58, 0.08, 1.0), Color(1.0, 0.94, 0.50, 1.0), 12))
	else:
		locker_btn.text = "%s (%d/%d)" % [Localization.tr_key("locker_btn"), unlocked_cnt, total_cnt]
		locker_btn.add_theme_stylebox_override("normal", UITheme.make_card_style(Color(0.10, 0.56, 0.56, 1.0), Color(0.65, 0.96, 0.92, 1.0), 12))

	tutorial_btn.text = Localization.tr_key("how_to_play")
	settings_btn.text = Localization.tr_key("settings")

	route_title.text = Localization.tr_key("route_select_title")
	route_map_btn_neigh.text = Localization.tr_key("map_neighborhood_name")
	route_map_btn_monsoon.text = Localization.tr_key("map_monsoon_name")
	route_back_btn.text = Localization.tr_key("back")
	_refresh_route_modal()

	map_modal_title.text = Localization.tr_key("map_select_title")
	neigh_name_lbl.text = Localization.tr_key("map_neighborhood_name")
	neigh_badge_lbl.text = Localization.tr_key("map_neighborhood_badge")
	neigh_desc_lbl.text = Localization.tr_key("map_neighborhood_desc")
	neigh_play_btn.text = Localization.tr_key("play_on_map")
	monsoon_name_lbl.text = Localization.tr_key("map_monsoon_name")
	monsoon_badge_lbl.text = Localization.tr_key("map_monsoon_badge")
	monsoon_desc_lbl.text = Localization.tr_key("map_monsoon_desc")
	monsoon_play_btn.text = Localization.tr_key("play_on_map")
	map_back_btn.text = Localization.tr_key("back")

	tutorial_title.text = Localization.tr_key("tutorial_title")
	tutorial_body.text = Localization.tr_key("tutorial_body")
	tutorial_close_btn.text = Localization.tr_key("close")
	for z in range(4):
		zone_legend_labels[z].text = Localization.tr_key("zone_%d" % (z + 1))
