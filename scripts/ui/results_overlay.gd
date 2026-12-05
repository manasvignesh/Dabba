extends CanvasLayer
class_name ResultsOverlay

signal play_again_requested
signal main_menu_requested

@onready var root_margin: MarginContainer = $MarginRoot
@onready var title_label: Label = $MarginRoot/Center/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $MarginRoot/Center/Panel/VBox/SubtitleLabel
@onready var stars_box: HBoxContainer = $MarginRoot/Center/Panel/VBox/StarsBox
@onready var base_lbl: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/BaseLbl
@onready var base_val: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/BaseVal
@onready var hot_chain_lbl: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/HotChainLbl
@onready var hot_chain_val: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/HotChainVal
@onready var time_bonus_lbl: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/TimeBonusLbl
@onready var time_bonus_val: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/TimeBonusVal
@onready var score_lbl: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/ScoreLbl
@onready var score_val: Label = $MarginRoot/Center/Panel/VBox/BreakdownPanel/StatsGrid/ScoreVal
@onready var deliveries_val: Label = $MarginRoot/Center/Panel/VBox/SummaryStatsRow/DeliveriesVal
@onready var chain_val: Label = $MarginRoot/Center/Panel/VBox/SummaryStatsRow/ChainVal
@onready var catches_val: Label = $MarginRoot/Center/Panel/VBox/SummaryStatsRow/CatchesVal
@onready var topples_val: Label = $MarginRoot/Center/Panel/VBox/SummaryStatsRow/TopplesVal
@onready var reward_label: Label = $MarginRoot/Center/Panel/VBox/RewardBanner/RewardLabel
@onready var play_again_btn: Button = $MarginRoot/Center/Panel/VBox/Buttons/PlayAgainBtn
@onready var menu_btn: Button = $MarginRoot/Center/Panel/VBox/Buttons/MainMenuBtn

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	if root_margin != null:
		root_margin.theme = UITheme.get_theme()
	play_again_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		play_again_requested.emit()
	)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		main_menu_requested.emit()
	)

func show_results(res: Dictionary) -> void:
	title_label.text = Localization.tr_key(str(res.get("title_key", "results_title_win")))

	var map_cfg := GameState.get_map_info(str(res.get("map_id", GameState.selected_map_id)))
	var map_name := Localization.tr_key(str(map_cfg.get("name_key", "map_neighborhood_name")))
	var mode_id := int(res.get("mode", GameState.GameMode.SOLO))
	var mode_name := "Solo Route"
	if mode_id == GameState.GameMode.ENDLESS:
		mode_name = "Endless Delivery"
	elif mode_id == GameState.GameMode.TEAM_EXPRESS:
		mode_name = "Team Express (3v3)"
	subtitle_label.text = "%s • %s" % [map_name, mode_name]

	base_lbl.text = Localization.tr_key("results_base_pts")
	hot_chain_lbl.text = Localization.tr_key("results_bonus_pts")
	time_bonus_lbl.text = Localization.tr_key("results_time_pts")
	score_lbl.text = Localization.tr_key("results_score")

	var deliv := int(res.get("deliveries", 0))
	var base_pts := int(res.get("base_pts", deliv * 100))
	var hc_pts := int(res.get("hot_chain_pts", 0))
	var bonus_pts := int(res.get("bonus_pts", 0))
	var total_score := int(res.get("score", 0))

	base_val.text = "%d (%d × 100)" % [base_pts, deliv]
	hot_chain_val.text = "+%d" % hc_pts
	time_bonus_val.text = "+%d" % bonus_pts
	score_val.text = str(total_score)

	deliveries_val.text = "%s: %d" % [Localization.tr_key("results_deliveries"), deliv]
	chain_val.text = "Chain: x%d" % int(res.get("best_chain", 0))
	catches_val.text = "Catches: %d" % int(res.get("catches", 0))
	topples_val.text = "Topples: %d" % int(res.get("topples", 0))

	var stars := maxi(0, int(res.get("stars", 0)))
	if bool(res.get("new_unlock_ready", false)):
		reward_label.text = "+%d Deliveries & +%d Stars!   ★ %s" % [deliv, stars, Localization.tr_key("locker_new_ready")]
	else:
		reward_label.text = "+%d Deliveries  |  +%d Stars added to Locker!" % [deliv, stars]

	play_again_btn.text = Localization.tr_key("play_again")
	menu_btn.text = Localization.tr_key("main_menu")

	stars_box.visible = true
	for i in range(stars_box.get_child_count()):
		var ch := stars_box.get_child(i) as TextureRect
		if ch != null:
			ch.scale = Vector2.ONE
			ch.modulate = Color(0.35, 0.35, 0.35, 0.45)

	visible = true
	_animate_stars(stars)

func _animate_stars(earned: int) -> void:
	if earned <= 0:
		return
	var tw := create_tween()
	for i in range(mini(earned, stars_box.get_child_count())):
		var ch := stars_box.get_child(i) as TextureRect
		if ch == null:
			continue
		tw.tween_interval(0.16)
		tw.tween_callback(func():
			ch.modulate = Color(1.0, 0.90, 0.25, 1.0)
			ch.scale = Vector2(0.4, 0.4)
			AudioManager.play_sfx("catch", 0.95 + 0.12 * float(i), -2.0)
			var stw := create_tween()
			stw.tween_property(ch, "scale", Vector2(1.25, 1.25), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			stw.tween_property(ch, "scale", Vector2.ONE, 0.10)
		)
