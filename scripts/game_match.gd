extends Node3D
class_name GameMatch

const COURIER_SCENE := preload("res://scenes/entities/courier.tscn")

@onready var camera: Camera3D = $Camera3D
@onready var hud: GameHUD = $HUD
@onready var pause_layer: CanvasLayer = $PauseOverlay
@onready var pause_title: Label = $PauseOverlay/MarginRoot/Center/Panel/VBox/TitleLabel
@onready var resume_btn: Button = $PauseOverlay/MarginRoot/Center/Panel/VBox/ResumeBtn
@onready var pause_settings_btn: Button = $PauseOverlay/MarginRoot/Center/Panel/VBox/SettingsBtn
@onready var restart_btn: Button = $PauseOverlay/MarginRoot/Center/Panel/VBox/RestartBtn
@onready var pause_menu_btn: Button = $PauseOverlay/MarginRoot/Center/Panel/VBox/MenuBtn
@onready var settings_modal: SettingsModal = $SettingsModal
@onready var results_overlay: ResultsOverlay = $ResultsOverlay

var map: GameMap
var player: Courier
var _active_codes: Array = [1, 2, 3, 4]
var _target_deliveries: int = 0
var _time_left: float = 120.0
var _is_overtime: bool = false
var _match_ended: bool = false

var _saffron_score: int = 0
var _monsoon_score: int = 0
var _saffron_deliveries: int = 0
var _best_chain: int = 0
var _current_chain: int = 0
var _team_catches: int = 0
var _player_topples: int = 0

var _base_pts: int = 0
var _hot_chain_pts: int = 0
var _bonus_pts: int = 0

var _spawn_timer: float = 0.5
var _last_tick_sec: int = -1
var _cam_shake: float = 0.0
var _last_prompt_key: String = ""

func _ready() -> void:
	_load_selected_map()
	_setup_pause_ui()
	_configure_match()
	_spawn_couriers()
	_seed_initial_dabbas()
	_configure_mobile_gamepad()

	hud.pause_requested.connect(_toggle_pause)
	hud.joystick_moved.connect(func(v: Vector2):
		if player != null:
			player.virtual_move_vec = v
	)
	hud.interact_pressed.connect(func():
		if player != null and not get_tree().paused:
			player.trigger_interact()
	)
	hud.pass_pressed.connect(func():
		if player != null and not get_tree().paused:
			player.trigger_pass()
	)
	hud.jump_pressed.connect(func():
		if player != null and not get_tree().paused:
			player.trigger_jump()
	)

	results_overlay.play_again_requested.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	results_overlay.main_menu_requested.connect(func():
		get_tree().paused = false
		PillowfortGamepad.clear_controls()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)

	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone:
			(z as DeliveryZone).dabba_delivered.connect(_on_zone_accepted_throw)

	_update_hud_all()

func _load_selected_map() -> void:
	var map_cfg := GameState.get_map_info()
	var scene_path := str(map_cfg.get("scene_path", "res://scenes/maps/neighborhood_express.tscn"))
	if not ResourceLoader.exists(scene_path):
		scene_path = "res://scenes/maps/neighborhood_express.tscn"
	var packed := load(scene_path) as PackedScene
	if packed != null:
		map = packed.instantiate() as GameMap
		add_child(map)
		move_child(map, 0)

func _exit_tree() -> void:
	get_tree().paused = false
	PillowfortGamepad.clear_controls()

func _setup_pause_ui() -> void:
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_layer.has_node("MarginRoot"):
		pause_layer.get_node("MarginRoot").theme = UITheme.get_theme()
	resume_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_set_paused(false)
	)
	pause_settings_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		settings_modal.open_modal()
	)
	restart_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	pause_menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().paused = false
		PillowfortGamepad.clear_controls()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	Localization.language_changed.connect(_refresh_pause_texts)
	_refresh_pause_texts()

func _refresh_pause_texts(_lang: String = "") -> void:
	pause_title.text = Localization.tr_key("paused")
	resume_btn.text = Localization.tr_key("resume")
	pause_settings_btn.text = Localization.tr_key("settings")
	restart_btn.text = Localization.tr_key("restart")
	pause_menu_btn.text = Localization.tr_key("main_menu")

func _configure_mobile_gamepad() -> void:
	PillowfortGamepad.set_controls({
		"dpad": "wasd",
		"a": {"label": "JUMP", "key": "Space"},
		"b": {"label": "GRAB", "key": "E"},
		"x": {"label": "PASS", "key": "F"},
	})

func _configure_match() -> void:
	var mode := GameState.current_mode
	hud.configure_mode(mode)
	match mode:
		GameState.GameMode.SOLO:
			var cfg := GameState.get_solo_route_config(GameState.current_solo_route_id)
			_active_codes = cfg["active_codes"]
			_target_deliveries = int(cfg["target_deliveries"])
			_time_left = float(cfg["time_limit"])
			if map != null:
				map.set_puddles_enabled(bool(cfg["puddles"]))
		GameState.GameMode.ENDLESS:
			_active_codes = [1, 2, 3, 4]
			_target_deliveries = 0
			_time_left = 95.0
			if map != null:
				map.set_puddles_enabled(false)
		GameState.GameMode.TEAM_EXPRESS:
			_active_codes = [1, 2, 3, 4]
			_target_deliveries = 0
			_time_left = 180.0
			if map != null:
				map.set_puddles_enabled(true)

	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone:
			var dz := z as DeliveryZone
			dz.set_active(dz.dest_code in _active_codes)

func _spawn_couriers() -> void:
	if map == null:
		return
	var spawns := map.get_node("SpawnPoints")
	player = COURIER_SCENE.instantiate() as Courier
	player.is_player = true
	player.team_id = 1
	player.courier_name = "Player"
	player.play_bounds_x = map.bounds_x
	player.play_bounds_z = map.bounds_z
	add_child(player)
	player.global_position = (spawns.get_node("PlayerSpawn") as Marker3D).global_position
	_wire_courier_signals(player)

	var mate_count := 2
	if GameState.current_mode == GameState.GameMode.SOLO:
		mate_count = int(GameState.get_solo_route_config(GameState.current_solo_route_id)["teammate_bots"])
	for i in range(mate_count):
		var mate := COURIER_SCENE.instantiate() as Courier
		mate.is_player = false
		mate.team_id = 1
		mate.courier_name = "Saffron %d" % (i + 1)
		mate.play_bounds_x = map.bounds_x
		mate.play_bounds_z = map.bounds_z
		add_child(mate)
		var sp := spawns.get_node("MateSpawn%d" % (i + 1)) as Marker3D
		mate.global_position = sp.global_position
		_wire_courier_signals(mate)

	if GameState.current_mode == GameState.GameMode.TEAM_EXPRESS:
		for i in range(3):
			var rival := COURIER_SCENE.instantiate() as Courier
			rival.is_player = false
			rival.team_id = 2
			rival.courier_name = "Monsoon %d" % (i + 1)
			rival.play_bounds_x = map.bounds_x
			rival.play_bounds_z = map.bounds_z
			add_child(rival)
			var sp := spawns.get_node("RivalSpawn%d" % (i + 1)) as Marker3D
			rival.global_position = sp.global_position
			_wire_courier_signals(rival)

func _wire_courier_signals(c: Courier) -> void:
	c.delivered_dabba.connect(_on_courier_delivered)
	c.caught_pass.connect(_on_courier_caught)
	c.stack_toppled.connect(_on_courier_toppled)
	if c.is_player:
		c.stack_changed.connect(func(_cr: Courier):
			hud.update_player_stack(player.stack, player.stability)
		)
		c.stability_changed.connect(func(_cr: Courier, _val: float):
			hud.update_player_stack(player.stack, player.stability)
		)
		c.context_prompt_changed.connect(func(key: String):
			_last_prompt_key = key
			hud.set_context_prompt(key)
		)

func _seed_initial_dabbas() -> void:
	for r in get_tree().get_nodes_in_group("pickup_racks"):
		if r is PickupRack:
			for _i in range(2):
				var code := int(_active_codes[randi() % _active_codes.size()])
				(r as PickupRack).spawn_dabba(code, false)

func _input(event: InputEvent) -> void:
	if _match_ended:
		return
	if event.is_action_pressed("pause"):
		_toggle_pause()

func _toggle_pause() -> void:
	if _match_ended:
		return
	_set_paused(not get_tree().paused)

func _set_paused(p: bool) -> void:
	get_tree().paused = p
	pause_layer.visible = p
	if p:
		PillowfortGamepad.clear_controls()
	else:
		_configure_mobile_gamepad()

func _process(delta: float) -> void:
	if _match_ended or get_tree().paused:
		return

	if player != null and camera != null:
		var vel_lead := Vector3(player.velocity.x * 0.18, 0.0, player.velocity.z * 0.16)
		var stack_zoom := minf(2.0, float(player.stack.size()) * 0.42)
		var target_cam := Vector3(
			clampf(player.global_position.x * 0.48 + vel_lead.x, -7.8, 7.8),
			18.0 + stack_zoom,
			clampf(player.global_position.z * 0.52 + 15.2 + stack_zoom * 0.75 + vel_lead.z, 5.5, 22.8)
		)
		if _cam_shake > 0.0:
			_cam_shake = maxf(0.0, _cam_shake - delta * 3.5)
			target_cam += Vector3(randf_range(-0.22, 0.22), randf_range(-0.14, 0.14), 0.0) * _cam_shake
		camera.global_position = camera.global_position.lerp(target_cam, clampf(7.5 * delta, 0.0, 1.0))
		var look_pt := Vector3(
			clampf(player.global_position.x * 0.45, -7.2, 7.2),
			0.7,
			clampf(player.global_position.z * 0.45, -6.5, 6.5)
		)
		camera.look_at(look_pt, Vector3.UP)

		var routing := _compute_player_routing()
		hud.update_live_hint(
			player.stack,
			_last_prompt_key,
			player.get_pass_target_info(),
			int(routing["nearest_code"]),
			float(routing["nearest_dist"])
		)
		hud.update_stack_destinations(
			player.stack,
			player.global_position,
			routing["zone_positions"],
			int(routing["nearest_code"]),
			int(routing["at_zone_code"])
		)
		_push_minimap_update()
		hud.update_waypoints(camera, _collect_waypoint_targets())

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var interval := 2.2 if GameState.current_mode != GameState.GameMode.ENDLESS else maxf(1.25, 2.4 - float(_saffron_deliveries) * 0.03)
		_spawn_timer = interval
		_spawn_one_dabba()

	if GameState.current_mode == GameState.GameMode.ENDLESS and _saffron_deliveries >= 10 and map != null:
		map.set_puddles_enabled(true)

	if not _is_overtime:
		_time_left = maxf(0.0, _time_left - delta)
		var sec_ceil := int(ceilf(_time_left))
		if sec_ceil <= 10 and sec_ceil > 0 and sec_ceil != _last_tick_sec:
			_last_tick_sec = sec_ceil
			AudioManager.play_sfx("tick", 1.0, -4.0)
		hud.update_timer(_time_left, false)
		if _time_left <= 0.0:
			if GameState.current_mode == GameState.GameMode.TEAM_EXPRESS and _saffron_score == _monsoon_score:
				_is_overtime = true
				hud.update_timer(0.0, true)
				hud.show_callout(Localization.tr_key("hud_overtime"), Color(1.0, 0.4, 0.3))
				AudioManager.play_sfx("whistle", 1.15, -2.0)
			else:
				_end_match(GameState.current_mode != GameState.GameMode.SOLO)

func _compute_player_routing() -> Dictionary:
	var zone_positions: Dictionary = {}
	var nearest_code: int = 0
	var nearest_dist: float = 99999.0
	var at_zone_code: int = 0
	if player == null:
		return {
			"zone_positions": zone_positions,
			"nearest_code": 0,
			"nearest_dist": -1.0,
			"at_zone_code": 0,
		}

	var p_pos := player.global_position
	var carried_codes: Dictionary = {}
	for d in player.stack:
		if is_instance_valid(d):
			carried_codes[d.dest_code] = true

	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone:
			var dz := z as DeliveryZone
			if not dz.is_active:
				continue
			zone_positions[dz.dest_code] = dz.global_position
			var dist := Vector2(p_pos.x - dz.global_position.x, p_pos.z - dz.global_position.z).length()
			if dist <= dz.zone_radius + 0.75:
				at_zone_code = dz.dest_code
			if carried_codes.has(dz.dest_code) and dist < nearest_dist:
				nearest_dist = dist
				nearest_code = dz.dest_code

	return {
		"zone_positions": zone_positions,
		"nearest_code": nearest_code,
		"nearest_dist": nearest_dist if nearest_code > 0 else -1.0,
		"at_zone_code": at_zone_code,
	}

func _push_minimap_update() -> void:
	var bx := map.bounds_x if map != null else 18.5
	var bz := map.bounds_z if map != null else 13.5
	var rack_list: Array = []
	for r in get_tree().get_nodes_in_group("pickup_racks"):
		if r is PickupRack:
			var pr := r as PickupRack
			rack_list.append({
				"pos": pr.global_position,
				"count": pr.get_available_dabbas().size(),
			})

	var zone_list: Array = []
	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone:
			var dz := z as DeliveryZone
			var info := GameState.get_dest_info(dz.dest_code)
			zone_list.append({
				"pos": dz.global_position,
				"code": dz.dest_code,
				"color": info["color"],
				"active": dz.is_active,
			})

	var mate_list: Array = []
	var rival_list: Array = []
	for c in get_tree().get_nodes_in_group("couriers"):
		if c is Courier and c != player:
			var cr := c as Courier
			if cr.team_id == 1:
				mate_list.append(cr.global_position)
			else:
				rival_list.append(cr.global_position)

	hud.update_minimap(bx, bz, GameState.selected_map_id, player, rack_list, zone_list, mate_list, rival_list)

func _collect_waypoint_targets() -> Array:
	var targets: Array = []
	if player == null:
		return targets
	var p_pos := player.global_position
	if not player.stack.is_empty():
		var seen_codes: Dictionary = {}
		for d in player.stack:
			if is_instance_valid(d) and not seen_codes.has(d.dest_code):
				seen_codes[d.dest_code] = true
				for z in get_tree().get_nodes_in_group("delivery_zones"):
					if z is DeliveryZone:
						var dz := z as DeliveryZone
						if dz.is_active and dz.dest_code == d.dest_code:
							var info := GameState.get_dest_info(dz.dest_code)
							var dist := Vector2(p_pos.x - dz.global_position.x, p_pos.z - dz.global_position.z).length()
							targets.append({
								"world_pos": dz.global_position + Vector3(0, 2.8, 0),
								"code": dz.dest_code,
								"color": info["color"],
								"distance": dist,
							})
		targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["distance"]) < float(b["distance"])
		)
	else:
		var best_rack: PickupRack = null
		var best_d := 999.0
		for r in get_tree().get_nodes_in_group("pickup_racks"):
			if r is PickupRack and not (r as PickupRack).get_available_dabbas().is_empty():
				var dist := Vector2(p_pos.x - (r as PickupRack).global_position.x, p_pos.z - (r as PickupRack).global_position.z).length()
				if dist < best_d:
					best_d = dist
					best_rack = r as PickupRack
		if best_rack != null:
			targets.append({
				"world_pos": best_rack.global_position + Vector3(0, 2.0, 0),
				"code": 0,
				"color": Color(1.0, 0.85, 0.25),
				"distance": best_d,
			})
	return targets

func _spawn_one_dabba() -> void:
	var racks: Array[PickupRack] = []
	for node in get_tree().get_nodes_in_group("pickup_racks"):
		if node is PickupRack and (node as PickupRack).has_empty_slot():
			racks.append(node as PickupRack)
	if racks.is_empty():
		return
	var chosen_rack := racks[randi() % racks.size()]
	var code := int(_active_codes[randi() % _active_codes.size()])
	var hot_chance := 0.22 if (GameState.current_mode == GameState.GameMode.ENDLESS or GameState.current_solo_route_id == 3) else 0.12
	chosen_rack.spawn_dabba(code, randf() < hot_chance)

func _on_zone_accepted_throw(zone: DeliveryZone, dabba: DabbaBox, thrower: Node3D) -> void:
	if thrower is Courier:
		_score_delivery(thrower as Courier, dabba, zone, true)

func _on_courier_delivered(c: Courier, dabba: DabbaBox, zone: DeliveryZone) -> void:
	_score_delivery(c, dabba, zone, false)

func _score_delivery(c: Courier, dabba: DabbaBox, zone: DeliveryZone, is_alley_oop: bool) -> void:
	if _match_ended:
		return
	var base := 100
	var hot_bonus := 75 if dabba.is_hot else 0
	var chain_bonus := dabba.pass_chain * 50 if dabba.pass_chain > 0 else 0
	var alley_bonus := 40 if is_alley_oop else 0
	var pts := base + hot_bonus + chain_bonus + alley_bonus

	if c.team_id == 1:
		_base_pts += base
		_hot_chain_pts += hot_bonus + chain_bonus + alley_bonus
		_saffron_score += pts
		_saffron_deliveries += 1

		var popup_pos := zone.global_position + Vector3(0, 2.5, 0)
		if dabba.pass_chain > 0:
			_current_chain = dabba.pass_chain
			_best_chain = maxi(_best_chain, _current_chain)
			AudioManager.play_sfx("chain", 1.0 + 0.05 * float(_current_chain), -2.0)
			var msg := "+%d! CHAIN x%d!" % [pts, _current_chain]
			hud.show_callout(msg, Color(1.0, 0.92, 0.30))
			if map != null:
				map.spawn_floating_popup(popup_pos, msg, Color(1.0, 0.92, 0.30))
		elif dabba.is_hot:
			var msg := "+%d! HOT!" % pts
			hud.show_callout("%s +%d" % [Localization.tr_key("callout_hot"), pts], Color(1.0, 0.72, 0.20))
			if map != null:
				map.spawn_floating_popup(popup_pos, msg, Color(1.0, 0.72, 0.22))
		else:
			var msg := "+%d!" % pts
			if c.is_player:
				hud.show_callout("%s +%d" % [Localization.tr_key("callout_delivered"), pts], Color(0.45, 1.0, 0.55))
			if map != null:
				map.spawn_floating_popup(popup_pos, msg, Color(0.48, 1.0, 0.56))

		if GameState.current_mode == GameState.GameMode.ENDLESS:
			var add_t := 10.0 if dabba.is_hot else 5.0
			_time_left = minf(120.0, _time_left + add_t)
			if map != null:
				map.spawn_floating_popup(popup_pos + Vector3(0.5, 0.7, 0), "+%ds!" % int(add_t), Color(0.42, 0.94, 1.0))
	else:
		_monsoon_score += pts

	_update_hud_all()

	if _is_overtime and _saffron_score != _monsoon_score:
		_end_match(_saffron_score > _monsoon_score)
		return

	if GameState.current_mode == GameState.GameMode.SOLO and _saffron_deliveries >= _target_deliveries:
		var time_bonus := int(_time_left) * 10
		_bonus_pts += time_bonus
		_saffron_score += time_bonus
		_end_match(true)

func _on_courier_caught(c: Courier, dabba: DabbaBox, is_team_pass: bool) -> void:
	if _match_ended:
		return
	if c.team_id == 1 and is_team_pass:
		_team_catches += 1
		var catch_pts := 25 * maxi(1, dabba.pass_chain)
		_bonus_pts += catch_pts
		_saffron_score += catch_pts
		_best_chain = maxi(_best_chain, dabba.pass_chain)
		hud.show_callout(Localization.tr_key("callout_catch"), Color(0.35, 0.95, 1.0))
		if map != null:
			map.spawn_floating_popup(c.global_position + Vector3(0, 2.7, 0), "CATCH! +%d" % catch_pts, Color(0.35, 0.96, 1.0))
		_update_hud_all()

func _on_courier_toppled(c: Courier, _count: int) -> void:
	if c.is_player:
		_player_topples += 1
		_cam_shake = 0.85
		hud.show_callout(Localization.tr_key("callout_topple"), Color(1.0, 0.38, 0.30))

func _update_hud_all() -> void:
	hud.update_score(_saffron_score, _saffron_deliveries, _target_deliveries, _current_chain)
	hud.update_team_scores(_saffron_score, _monsoon_score)
	if player != null:
		hud.update_player_stack(player.stack, player.stability)

func _end_match(won: bool) -> void:
	if _match_ended:
		return
	_match_ended = true
	AudioManager.play_sfx("whistle", 1.0, -2.0)
	PillowfortGamepad.clear_controls()
	get_tree().paused = true

	var title_key := "results_title_win" if won else "results_title_lose"
	var stars := 0
	if GameState.current_mode == GameState.GameMode.SOLO:
		if not won:
			stars = 0
		elif _time_left >= 35.0 and _player_topples == 0:
			stars = 3
		elif _time_left >= 15.0:
			stars = 2
		else:
			stars = 1
	elif GameState.current_mode == GameState.GameMode.ENDLESS:
		if _saffron_deliveries >= 15:
			stars = 3
		elif _saffron_deliveries >= 9:
			stars = 2
		elif _saffron_deliveries >= 4:
			stars = 1
		else:
			stars = 0
	elif GameState.current_mode == GameState.GameMode.TEAM_EXPRESS:
		if _saffron_score > _monsoon_score:
			title_key = "results_team_win"
			stars = 3 if (_saffron_score - _monsoon_score >= 250 or _best_chain >= 2) else 2
		elif _monsoon_score > _saffron_score:
			title_key = "results_team_lose"
			stars = 1 if _saffron_deliveries >= 6 else 0
		else:
			title_key = "results_team_tie"
			stars = 1

	var res := {
		"mode": GameState.current_mode,
		"map_id": GameState.selected_map_id,
		"route_id": GameState.current_solo_route_id,
		"title_key": title_key,
		"score": _saffron_score,
		"base_pts": _base_pts,
		"hot_chain_pts": _hot_chain_pts,
		"bonus_pts": _bonus_pts,
		"deliveries": _saffron_deliveries,
		"best_chain": _best_chain,
		"catches": _team_catches,
		"topples": _player_topples,
		"stars": stars,
	}
	GameState.record_match_result(res)
	res["new_unlock_ready"] = GameState.has_any_unlockable_cosmetic()
	results_overlay.show_results(res)
