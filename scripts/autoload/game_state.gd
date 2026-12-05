extends Node
## Global game state, destination coding, maps, cosmetics progression, and PillowfortStorage persistence.

signal settings_changed
signal stats_updated
signal cosmetics_changed

enum GameMode { SOLO, ENDLESS, TEAM_EXPRESS }

const MAX_STACK_SIZE := 6

const MAPS := {
	"neighborhood": {
		"id": "neighborhood",
		"name_key": "map_neighborhood_name",
		"desc_key": "map_neighborhood_desc",
		"badge_key": "map_neighborhood_badge",
		"scene_path": "res://scenes/maps/neighborhood_express.tscn",
		"preview_path": "res://assets/textures/map_neighborhood.png",
		"accent": Color(0.98, 0.68, 0.22),
	},
	"monsoon_market": {
		"id": "monsoon_market",
		"name_key": "map_monsoon_name",
		"desc_key": "map_monsoon_desc",
		"badge_key": "map_monsoon_badge",
		"scene_path": "res://scenes/maps/monsoon_market.tscn",
		"preview_path": "res://assets/textures/map_monsoon.png",
		"accent": Color(0.24, 0.78, 0.96),
	},
}

const MAP_ORDER := ["neighborhood", "monsoon_market"]

const OUTFITS := [
	{
		"id": "classic_saffron",
		"name": "Saffron Courier",
		"tagline": "Standard issue sunlit saffron tunic & cream cap",
		"tunic": Color(0.96, 0.52, 0.10),
		"cap": Color(0.98, 0.96, 0.90),
		"accent": Color(0.08, 0.56, 0.58),
		"pants": Color(0.18, 0.20, 0.26),
		"metallic": 0.0,
		"emission": 0.0,
		"req_deliveries": 0,
		"req_stars": 0,
	},
	{
		"id": "marigold_express",
		"name": "Marigold Express",
		"tagline": "Bright marigold gold with ruby express cap",
		"tunic": Color(0.98, 0.72, 0.10),
		"cap": Color(0.86, 0.18, 0.20),
		"accent": Color(0.12, 0.26, 0.58),
		"pants": Color(0.16, 0.20, 0.30),
		"metallic": 0.05,
		"emission": 0.0,
		"req_deliveries": 4,
		"req_stars": 0,
	},
	{
		"id": "jade_breeze",
		"name": "Jade Breeze",
		"tagline": "Cool emerald tunic & sunlit mango cap",
		"tunic": Color(0.10, 0.66, 0.48),
		"cap": Color(0.99, 0.84, 0.28),
		"accent": Color(0.06, 0.35, 0.38),
		"pants": Color(0.92, 0.88, 0.80),
		"metallic": 0.0,
		"emission": 0.0,
		"req_deliveries": 0,
		"req_stars": 2,
	},
	{
		"id": "monsoon_runner",
		"name": "Monsoon Runner",
		"tagline": "Storm-ready cobalt coat with amber beacon cap",
		"tunic": Color(0.16, 0.42, 0.92),
		"cap": Color(0.98, 0.64, 0.10),
		"accent": Color(0.24, 0.82, 0.98),
		"pants": Color(0.14, 0.18, 0.26),
		"metallic": 0.08,
		"emission": 0.05,
		"req_deliveries": 10,
		"req_stars": 0,
	},
	{
		"id": "crimson_spice",
		"name": "Crimson Spice",
		"tagline": "Fiery chili red uniform with warm ivory cap",
		"tunic": Color(0.86, 0.16, 0.18),
		"cap": Color(0.98, 0.95, 0.86),
		"accent": Color(0.96, 0.62, 0.12),
		"pants": Color(0.20, 0.16, 0.17),
		"metallic": 0.0,
		"emission": 0.0,
		"req_deliveries": 0,
		"req_stars": 5,
	},
	{
		"id": "festival_gold",
		"name": "Festival Royalty",
		"tagline": "Shimmering festive gold & plum royal sash",
		"tunic": Color(0.98, 0.78, 0.18),
		"cap": Color(0.52, 0.16, 0.78),
		"accent": Color(0.94, 0.28, 0.62),
		"pants": Color(0.24, 0.12, 0.38),
		"metallic": 0.32,
		"emission": 0.14,
		"req_deliveries": 20,
		"req_stars": 8,
	},
]

const DABBA_SKINS := [
	{
		"id": "steel_classic",
		"name": "Classic Steel",
		"tagline": "Crisp brushed stainless steel canisters",
		"body_color": Color(0.92, 0.90, 0.86),
		"trim_color": Color(0.26, 0.29, 0.34),
		"metallic": 0.32,
		"roughness": 0.32,
		"texture_path": "",
		"emission_color": Color(0, 0, 0),
		"emission_energy": 0.0,
		"req_deliveries": 0,
		"req_stars": 0,
	},
	{
		"id": "classic_brass",
		"name": "Classic Brass",
		"tagline": "Heritage gleaming brass with copper clasps",
		"body_color": Color(0.92, 0.72, 0.28),
		"trim_color": Color(0.66, 0.34, 0.14),
		"metallic": 0.62,
		"roughness": 0.24,
		"texture_path": "",
		"emission_color": Color(0.95, 0.72, 0.22),
		"emission_energy": 0.08,
		"req_deliveries": 5,
		"req_stars": 0,
	},
	{
		"id": "painted_floral",
		"name": "Painted Floral",
		"tagline": "Hand-painted folk marigold & coral enamel",
		"body_color": Color(1.0, 0.98, 0.94),
		"trim_color": Color(0.92, 0.28, 0.38),
		"metallic": 0.08,
		"roughness": 0.40,
		"texture_path": "res://assets/textures/dabba_floral.png",
		"emission_color": Color(0, 0, 0),
		"emission_energy": 0.0,
		"req_deliveries": 0,
		"req_stars": 3,
	},
	{
		"id": "terracotta_craft",
		"name": "Terracotta Craft",
		"tagline": "Earthen kiln-fired clay & turquoise glaze",
		"body_color": Color(0.82, 0.40, 0.24),
		"trim_color": Color(0.10, 0.68, 0.62),
		"metallic": 0.04,
		"roughness": 0.64,
		"texture_path": "",
		"emission_color": Color(0, 0, 0),
		"emission_energy": 0.0,
		"req_deliveries": 14,
		"req_stars": 0,
	},
	{
		"id": "neon_express",
		"name": "Neon Express",
		"tagline": "Obsidian carbon finish with glowing cyan trim",
		"body_color": Color(0.14, 0.16, 0.24),
		"trim_color": Color(0.14, 0.88, 0.96),
		"metallic": 0.45,
		"roughness": 0.24,
		"texture_path": "",
		"emission_color": Color(0.14, 0.88, 0.96),
		"emission_energy": 0.75,
		"req_deliveries": 0,
		"req_stars": 7,
	},
]

# Destination coding metadata: Color + Shape + Number + Icon + Localized Name Key
const DESTINATIONS := {
	1: {
		"code": 1,
		"shape": "circle",
		"symbol": "●",
		"color": Color(0.90, 0.22, 0.21),
		"color_dark": Color(0.55, 0.08, 0.08),
		"name_key": "zone_1",
		"icon_path": "res://assets/icons/code_1.png",
	},
	2: {
		"code": 2,
		"shape": "triangle",
		"symbol": "▲",
		"color": Color(0.12, 0.53, 0.90),
		"color_dark": Color(0.05, 0.28, 0.58),
		"name_key": "zone_2",
		"icon_path": "res://assets/icons/code_2.png",
	},
	3: {
		"code": 3,
		"shape": "square",
		"symbol": "■",
		"color": Color(0.98, 0.55, 0.0),
		"color_dark": Color(0.62, 0.28, 0.0),
		"name_key": "zone_3",
		"icon_path": "res://assets/icons/code_3.png",
	},
	4: {
		"code": 4,
		"shape": "star",
		"symbol": "★",
		"color": Color(0.26, 0.63, 0.28),
		"color_dark": Color(0.10, 0.36, 0.14),
		"name_key": "zone_4",
		"icon_path": "res://assets/icons/code_4.png",
	},
}

const SOLO_ROUTES := [
	{
		"id": 1,
		"name_key": "route_1_name",
		"desc_key": "route_1_desc",
		"target_deliveries": 8,
		"time_limit": 120.0,
		"active_codes": [1, 2],
		"puddles": false,
		"teammate_bots": 1,
	},
	{
		"id": 2,
		"name_key": "route_2_name",
		"desc_key": "route_2_desc",
		"target_deliveries": 12,
		"time_limit": 150.0,
		"active_codes": [1, 2, 3, 4],
		"puddles": false,
		"teammate_bots": 1,
	},
	{
		"id": 3,
		"name_key": "route_3_name",
		"desc_key": "route_3_desc",
		"target_deliveries": 16,
		"time_limit": 165.0,
		"active_codes": [1, 2, 3, 4],
		"puddles": true,
		"teammate_bots": 2,
	},
]

# Active match selection
var current_mode: GameMode = GameMode.SOLO
var current_solo_route_id: int = 1
var selected_map_id: String = "neighborhood"

# Persistent settings
var master_volume: float = 0.85
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var show_touch_controls: bool = true

# Lifetime stats
var best_solo_score: int = 0
var best_endless_score: int = 0
var best_team_score: int = 0
var total_deliveries: int = 0
var total_stars: int = 0
var best_chain: int = 0
var solo_stars: Dictionary = {1: 0, 2: 0, 3: 0}
var map_solo_stars: Dictionary = {
	"neighborhood": {1: 0, 2: 0, 3: 0},
	"monsoon_market": {1: 0, 2: 0, 3: 0},
}

# Cosmetics progression
var unlocked_outfits: Array[String] = ["classic_saffron"]
var unlocked_skins: Array[String] = ["steel_classic"]
var equipped_outfit: String = "classic_saffron"
var equipped_skin: String = "steel_classic"

# Last match results (for Results screen)
var last_results: Dictionary = {}

var _storage_loaded := false
var _unsub_auto_save: Callable

func _ready() -> void:
	_setup_audio_buses()
	_load_persistent_data()
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {
			"settings": _serialize_settings(),
			"stats": _serialize_stats(),
			"cosmetics": _serialize_cosmetics(),
		}
	, {"intervalMs": 15000})

func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()

func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	apply_audio_volumes()

func apply_audio_volumes() -> void:
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		AudioServer.set_bus_volume_db(m_idx, linear_to_db(maxf(master_volume, 0.0001)))
		AudioServer.set_bus_mute(m_idx, master_volume <= 0.01)
	var mu_idx := AudioServer.get_bus_index("Music")
	if mu_idx >= 0:
		AudioServer.set_bus_volume_db(mu_idx, linear_to_db(maxf(music_volume, 0.0001)))
		AudioServer.set_bus_mute(mu_idx, music_volume <= 0.01)
	var sx_idx := AudioServer.get_bus_index("SFX")
	if sx_idx >= 0:
		AudioServer.set_bus_volume_db(sx_idx, linear_to_db(maxf(sfx_volume, 0.0001)))
		AudioServer.set_bus_mute(sx_idx, sfx_volume <= 0.01)

func get_solo_route_config(route_id: int) -> Dictionary:
	for r in SOLO_ROUTES:
		if int(r["id"]) == route_id:
			return r
	return SOLO_ROUTES[0]

func get_dest_info(code: int) -> Dictionary:
	return DESTINATIONS.get(code, DESTINATIONS[1])

func get_dest_display_name(code: int) -> String:
	var info := get_dest_info(code)
	return Localization.tr_key(str(info.get("name_key", "zone_1")))

func get_map_info(map_id: String = "") -> Dictionary:
	var id := selected_map_id if map_id.is_empty() else map_id
	return MAPS.get(id, MAPS["neighborhood"])

func get_map_solo_stars(map_id: String, route_id: int) -> int:
	var tbl: Dictionary = map_solo_stars.get(map_id, {})
	return int(tbl.get(route_id, 0))

func get_outfit_config(id: String = "") -> Dictionary:
	var target := equipped_outfit if id.is_empty() else id
	for o in OUTFITS:
		if str(o["id"]) == target:
			return o
	return OUTFITS[0]

func get_skin_config(id: String = "") -> Dictionary:
	var target := equipped_skin if id.is_empty() else id
	for s in DABBA_SKINS:
		if str(s["id"]) == target:
			return s
	return DABBA_SKINS[0]

func is_outfit_unlocked(id: String) -> bool:
	return id in unlocked_outfits

func is_skin_unlocked(id: String) -> bool:
	return id in unlocked_skins

func can_unlock_outfit(id: String) -> bool:
	if is_outfit_unlocked(id):
		return false
	var cfg := get_outfit_config(id)
	return total_deliveries >= int(cfg.get("req_deliveries", 0)) and total_stars >= int(cfg.get("req_stars", 0))

func can_unlock_skin(id: String) -> bool:
	if is_skin_unlocked(id):
		return false
	var cfg := get_skin_config(id)
	return total_deliveries >= int(cfg.get("req_deliveries", 0)) and total_stars >= int(cfg.get("req_stars", 0))

func unlock_outfit(id: String) -> bool:
	if not can_unlock_outfit(id):
		return false
	unlocked_outfits.append(id)
	equipped_outfit = id
	cosmetics_changed.emit()
	save_cosmetics()
	return true

func unlock_skin(id: String) -> bool:
	if not can_unlock_skin(id):
		return false
	unlocked_skins.append(id)
	equipped_skin = id
	cosmetics_changed.emit()
	save_cosmetics()
	return true

func equip_outfit(id: String) -> void:
	if not is_outfit_unlocked(id):
		return
	equipped_outfit = id
	cosmetics_changed.emit()
	save_cosmetics()

func equip_skin(id: String) -> void:
	if not is_skin_unlocked(id):
		return
	equipped_skin = id
	cosmetics_changed.emit()
	save_cosmetics()

func has_any_unlockable_cosmetic() -> bool:
	for o in OUTFITS:
		if can_unlock_outfit(str(o["id"])):
			return true
	for s in DABBA_SKINS:
		if can_unlock_skin(str(s["id"])):
			return true
	return false

func get_unlocked_cosmetic_count() -> int:
	return unlocked_outfits.size() + unlocked_skins.size()

func get_total_cosmetic_count() -> int:
	return OUTFITS.size() + DABBA_SKINS.size()

func _serialize_settings() -> Dictionary:
	return {
		"schema": 1,
		"master_volume": snappedf(master_volume, 0.01),
		"music_volume": snappedf(music_volume, 0.01),
		"sfx_volume": snappedf(sfx_volume, 0.01),
		"language": Localization.current_lang,
		"show_touch_controls": show_touch_controls,
	}

func _serialize_stats() -> Dictionary:
	var serialized_map_stars: Dictionary = {}
	for m_id in MAP_ORDER:
		var tbl: Dictionary = map_solo_stars.get(m_id, {})
		serialized_map_stars[m_id] = {
			"1": int(tbl.get(1, 0)),
			"2": int(tbl.get(2, 0)),
			"3": int(tbl.get(3, 0)),
		}
	return {
		"schema": 2,
		"best_solo_score": best_solo_score,
		"best_endless_score": best_endless_score,
		"best_team_score": best_team_score,
		"total_deliveries": total_deliveries,
		"total_stars": total_stars,
		"best_chain": best_chain,
		"solo_stars": {
			"1": int(solo_stars.get(1, 0)),
			"2": int(solo_stars.get(2, 0)),
			"3": int(solo_stars.get(3, 0)),
		},
		"map_solo_stars": serialized_map_stars,
	}

func _serialize_cosmetics() -> Dictionary:
	return {
		"schema": 1,
		"unlocked_outfits": unlocked_outfits.duplicate(),
		"unlocked_skins": unlocked_skins.duplicate(),
		"equipped_outfit": equipped_outfit,
		"equipped_skin": equipped_skin,
	}

func save_settings() -> void:
	apply_audio_volumes()
	settings_changed.emit()
	PillowfortStorage.set_value("settings", _serialize_settings())

func save_cosmetics() -> void:
	PillowfortStorage.set_value("cosmetics", _serialize_cosmetics())

func record_match_result(res: Dictionary) -> void:
	last_results = res.duplicate(true)
	var score := int(res.get("score", 0))
	var deliveries := int(res.get("deliveries", 0))
	var chain := int(res.get("best_chain", 0))
	var stars := maxi(0, int(res.get("stars", 0)))
	var map_id := str(res.get("map_id", selected_map_id))

	total_deliveries += deliveries
	total_stars += stars
	best_chain = maxi(best_chain, chain)

	var mode: int = int(res.get("mode", GameMode.SOLO))
	if mode == GameMode.SOLO:
		best_solo_score = maxi(best_solo_score, score)
		var rid := int(res.get("route_id", 1))
		if not map_solo_stars.has(map_id):
			map_solo_stars[map_id] = {1: 0, 2: 0, 3: 0}
		map_solo_stars[map_id][rid] = maxi(int(map_solo_stars[map_id].get(rid, 0)), stars)
		if map_id == "neighborhood":
			solo_stars[rid] = maxi(int(solo_stars.get(rid, 0)), stars)
	elif mode == GameMode.ENDLESS:
		best_endless_score = maxi(best_endless_score, score)
	elif mode == GameMode.TEAM_EXPRESS:
		best_team_score = maxi(best_team_score, score)

	stats_updated.emit()
	PillowfortStorage.set_value("stats", _serialize_stats())

func _finite_float(v: Variant, fallback: float, min_v: float, max_v: float) -> float:
	if v is int or v is float:
		var f := float(v)
		if not is_nan(f) and not is_inf(f):
			return clampf(f, min_v, max_v)
	return fallback

func _load_persistent_data() -> void:
	var s_res: Dictionary = await PillowfortStorage.get_value("settings", null)
	if not is_inside_tree():
		return
	if s_res.get("ok", false) and s_res.get("data") is Dictionary:
		var raw: Dictionary = s_res["data"]
		master_volume = _finite_float(raw.get("master_volume"), 0.85, 0.0, 1.0)
		music_volume = _finite_float(raw.get("music_volume"), 0.70, 0.0, 1.0)
		sfx_volume = _finite_float(raw.get("sfx_volume"), 0.85, 0.0, 1.0)
		show_touch_controls = bool(raw.get("show_touch_controls", true))
		var lang := str(raw.get("language", "en"))
		Localization.set_language(lang)
		apply_audio_volumes()
		settings_changed.emit()

	var st_res: Dictionary = await PillowfortStorage.get_value("stats", null)
	if not is_inside_tree():
		return
	if st_res.get("ok", false) and st_res.get("data") is Dictionary:
		var st: Dictionary = st_res["data"]
		best_solo_score = maxi(0, int(_finite_float(st.get("best_solo_score"), 0.0, 0.0, 9999999.0)))
		best_endless_score = maxi(0, int(_finite_float(st.get("best_endless_score"), 0.0, 0.0, 9999999.0)))
		best_team_score = maxi(0, int(_finite_float(st.get("best_team_score"), 0.0, 0.0, 9999999.0)))
		total_deliveries = maxi(0, int(_finite_float(st.get("total_deliveries"), 0.0, 0.0, 9999999.0)))
		total_stars = maxi(0, int(_finite_float(st.get("total_stars"), 0.0, 0.0, 9999999.0)))
		best_chain = maxi(0, int(_finite_float(st.get("best_chain"), 0.0, 0.0, 999.0)))
		if st.get("solo_stars") is Dictionary:
			var ss: Dictionary = st["solo_stars"]
			for k in [1, 2, 3]:
				var v := clampi(int(_finite_float(ss.get(str(k), ss.get(k, 0)), 0.0, 0.0, 3.0)), 0, 3)
				solo_stars[k] = v
				map_solo_stars["neighborhood"][k] = maxi(int(map_solo_stars["neighborhood"].get(k, 0)), v)
		if st.get("map_solo_stars") is Dictionary:
			var mss: Dictionary = st["map_solo_stars"]
			for m_id in MAP_ORDER:
				if mss.get(m_id) is Dictionary:
					var m_tbl: Dictionary = mss[m_id]
					for k in [1, 2, 3]:
						map_solo_stars[m_id][k] = clampi(int(_finite_float(m_tbl.get(str(k), m_tbl.get(k, 0)), 0.0, 0.0, 3.0)), 0, 3)
		if total_stars == 0:
			var legacy_sum := 0
			for m_id in MAP_ORDER:
				for k in [1, 2, 3]:
					legacy_sum += int(map_solo_stars[m_id].get(k, 0))
			total_stars = legacy_sum
		stats_updated.emit()

	var cos_res: Dictionary = await PillowfortStorage.get_value("cosmetics", null)
	if not is_inside_tree():
		return
	if cos_res.get("ok", false) and cos_res.get("data") is Dictionary:
		var cd: Dictionary = cos_res["data"]
		var valid_outfits := {}
		for o in OUTFITS:
			valid_outfits[str(o["id"])] = true
		var valid_skins := {}
		for s in DABBA_SKINS:
			valid_skins[str(s["id"])] = true

		if cd.get("unlocked_outfits") is Array:
			var loaded_o: Array[String] = ["classic_saffron"]
			for item in cd["unlocked_outfits"]:
				var sid := str(item)
				if valid_outfits.has(sid) and not (sid in loaded_o):
					loaded_o.append(sid)
			unlocked_outfits = loaded_o

		if cd.get("unlocked_skins") is Array:
			var loaded_s: Array[String] = ["steel_classic"]
			for item in cd["unlocked_skins"]:
				var sid := str(item)
				if valid_skins.has(sid) and not (sid in loaded_s):
					loaded_s.append(sid)
			unlocked_skins = loaded_s

		var eq_o := str(cd.get("equipped_outfit", "classic_saffron"))
		if eq_o in unlocked_outfits:
			equipped_outfit = eq_o
		var eq_s := str(cd.get("equipped_skin", "steel_classic"))
		if eq_s in unlocked_skins:
			equipped_skin = eq_s
		cosmetics_changed.emit()

	_storage_loaded = true
