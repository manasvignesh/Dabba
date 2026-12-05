extends CanvasLayer
class_name SettingsModal

signal closed

@onready var root_margin: MarginContainer = $MarginRoot
@onready var title_label: Label = $MarginRoot/Center/Panel/VBox/TitleLabel
@onready var master_label: Label = $MarginRoot/Center/Panel/VBox/MasterRow/Label
@onready var master_slider: HSlider = $MarginRoot/Center/Panel/VBox/MasterRow/Slider
@onready var music_label: Label = $MarginRoot/Center/Panel/VBox/MusicRow/Label
@onready var music_slider: HSlider = $MarginRoot/Center/Panel/VBox/MusicRow/Slider
@onready var sfx_label: Label = $MarginRoot/Center/Panel/VBox/SfxRow/Label
@onready var sfx_slider: HSlider = $MarginRoot/Center/Panel/VBox/SfxRow/Slider
@onready var lang_row: HBoxContainer = $MarginRoot/Center/Panel/VBox/LangRow
@onready var lang_label: Label = $MarginRoot/Center/Panel/VBox/LangRow/Label
@onready var lang_btn: Button = $MarginRoot/Center/Panel/VBox/LangRow/LangBtn
@onready var touch_label: Label = $MarginRoot/Center/Panel/VBox/TouchRow/Label
@onready var touch_btn: Button = $MarginRoot/Center/Panel/VBox/TouchRow/TouchBtn
@onready var close_btn: Button = $MarginRoot/Center/Panel/VBox/CloseBtn

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	if root_margin != null:
		root_margin.theme = UITheme.get_theme()
	if lang_row != null:
		lang_row.visible = false

	master_slider.value = GameState.master_volume * 100.0
	music_slider.value = GameState.music_volume * 100.0
	sfx_slider.value = GameState.sfx_volume * 100.0

	master_slider.value_changed.connect(func(v: float):
		GameState.master_volume = v / 100.0
		GameState.save_settings()
	)
	music_slider.value_changed.connect(func(v: float):
		GameState.music_volume = v / 100.0
		GameState.save_settings()
	)
	sfx_slider.value_changed.connect(func(v: float):
		GameState.sfx_volume = v / 100.0
		GameState.save_settings()
	)
	lang_btn.pressed.connect(_on_toggle_lang)
	touch_btn.pressed.connect(_on_toggle_touch)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		closed.emit()
	)

	Localization.language_changed.connect(_refresh_texts)
	_refresh_texts()

func open_modal() -> void:
	master_slider.value = GameState.master_volume * 100.0
	music_slider.value = GameState.music_volume * 100.0
	sfx_slider.value = GameState.sfx_volume * 100.0
	_refresh_texts()
	visible = true

func _on_toggle_lang() -> void:
	AudioManager.play_sfx("click")
	Localization.set_language("en")
	GameState.save_settings()
	_refresh_texts()

func _on_toggle_touch() -> void:
	AudioManager.play_sfx("click")
	GameState.show_touch_controls = not GameState.show_touch_controls
	GameState.save_settings()
	_refresh_texts()

func _refresh_texts(_lang: String = "") -> void:
	title_label.text = Localization.tr_key("settings_title")
	master_label.text = Localization.tr_key("master_vol")
	music_label.text = Localization.tr_key("music_vol")
	sfx_label.text = Localization.tr_key("sfx_vol")
	lang_label.text = Localization.tr_key("language")
	lang_btn.text = Localization.tr_key("lang_en")
	touch_label.text = Localization.tr_key("touch_controls")
	touch_btn.text = Localization.tr_key("touch_auto") if GameState.show_touch_controls else Localization.tr_key("touch_off")
	close_btn.text = Localization.tr_key("close")
