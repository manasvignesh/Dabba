extends Node3D
class_name DabbaBox

enum State { ON_RACK, CARRIED, AIRBORNE, ON_GROUND }

@export var dest_code: int = 1
@export var is_hot: bool = false

var state: State = State.ON_RACK
var carrier: Node3D = null
var rack_ref: Node3D = null
var team_id: int = 0
var pass_chain: int = 0
var thrower: Node3D = null
var intended_target: Node3D = null
var pickup_cooldown: float = 0.0
var is_nearest_highlight: bool = false
var custom_skin_id: String = ""

var _air_start: Vector3
var _air_end: Vector3
var _air_height: float = 2.4
var _air_time: float = 0.0
var _air_duration: float = 0.55
var _bob_phase: float = 0.0

@onready var model: Node3D = $DabbaModel
@onready var icon_sprite: Sprite3D = $IconSprite
@onready var hot_ring: MeshInstance3D = $HotRing
@onready var ground_ring: MeshInstance3D = $GroundRing

static var _band_materials: Dictionary = {}
static var _skin_body_materials: Dictionary = {}
static var _skin_trim_materials: Dictionary = {}

func _ready() -> void:
	_bob_phase = randf() * TAU
	if not GameState.cosmetics_changed.is_connected(_on_cosmetics_changed):
		GameState.cosmetics_changed.connect(_on_cosmetics_changed)
	apply_code_visuals()

func _on_cosmetics_changed() -> void:
	if is_inside_tree():
		apply_code_visuals()

func setup(code: int, hot: bool = false) -> void:
	dest_code = clampi(code, 1, 4)
	is_hot = hot
	if is_inside_tree():
		apply_code_visuals()

func set_custom_skin(skin_id: String) -> void:
	custom_skin_id = skin_id
	if is_inside_tree():
		apply_code_visuals()

func get_air_end() -> Vector3:
	return _air_end

func set_nearest_highlight(on: bool) -> void:
	is_nearest_highlight = on

func _get_body_mat(skin_id: String) -> StandardMaterial3D:
	if _skin_body_materials.has(skin_id):
		return _skin_body_materials[skin_id]
	var cfg := GameState.get_skin_config(skin_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg.get("body_color", Color(0.92, 0.90, 0.86))
	mat.metallic = float(cfg.get("metallic", 0.32))
	mat.roughness = float(cfg.get("roughness", 0.32))
	var tex_path := str(cfg.get("texture_path", ""))
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
		mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	var em_energy := float(cfg.get("emission_energy", 0.0))
	if em_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = cfg.get("emission_color", Color(1, 1, 1))
		mat.emission_energy_multiplier = em_energy * 0.35
	_skin_body_materials[skin_id] = mat
	return mat

func _get_trim_mat(skin_id: String) -> StandardMaterial3D:
	if _skin_trim_materials.has(skin_id):
		return _skin_trim_materials[skin_id]
	var cfg := GameState.get_skin_config(skin_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg.get("trim_color", Color(0.26, 0.29, 0.34))
	mat.metallic = float(cfg.get("metallic", 0.32))
	mat.roughness = float(cfg.get("roughness", 0.34))
	var em_energy := float(cfg.get("emission_energy", 0.0))
	if em_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = cfg.get("emission_color", Color(0.14, 0.88, 0.96))
		mat.emission_energy_multiplier = em_energy
	_skin_trim_materials[skin_id] = mat
	return mat

func apply_code_visuals() -> void:
	var info: Dictionary = GameState.get_dest_info(dest_code)
	var col: Color = info["color"]
	if not _band_materials.has(dest_code):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.30
		mat.metallic = 0.12
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.25
		_band_materials[dest_code] = mat

	var skin_id := custom_skin_id if not custom_skin_id.is_empty() else GameState.equipped_skin
	var body_mat := _get_body_mat(skin_id)
	var trim_mat := _get_trim_mat(skin_id)

	if model != null:
		var apply_mat: StandardMaterial3D = _band_materials[dest_code]
		if is_hot:
			var hot_mat := apply_mat.duplicate() as StandardMaterial3D
			hot_mat.emission_enabled = true
			hot_mat.emission = Color(1.0, 0.85, 0.25)
			hot_mat.emission_energy_multiplier = 0.72
			apply_mat = hot_mat

		for part_name in ["DabbaBand", "DabbaLid"]:
			var part := model.find_child(part_name, true, false) as MeshInstance3D
			if part != null:
				part.set_surface_override_material(0, apply_mat)

		var body_mi := model.find_child("DabbaBody", true, false) as MeshInstance3D
		if body_mi != null:
			body_mi.set_surface_override_material(0, body_mat)

		for trim_name in ["DabbaRimBottom", "ClaspL", "ClaspR", "HandleTop", "HandleL", "HandleR"]:
			var t_mi := model.find_child(trim_name, true, false) as MeshInstance3D
			if t_mi != null:
				t_mi.set_surface_override_material(0, trim_mat)

	if icon_sprite != null:
		var icon_path: String = info["icon_path"]
		if ResourceLoader.exists(icon_path):
			icon_sprite.texture = load(icon_path)
		icon_sprite.pixel_size = 0.0052
		icon_sprite.render_priority = 4

	if hot_ring != null:
		hot_ring.visible = is_hot
	if ground_ring != null:
		var g_mat := ground_ring.get_active_material(0)
		if g_mat is StandardMaterial3D:
			var gm := g_mat.duplicate() as StandardMaterial3D
			gm.albedo_color = Color(col.r, col.g, col.b, 0.88)
			gm.emission = col
			gm.emission_energy_multiplier = 1.25
			ground_ring.set_surface_override_material(0, gm)

func _process(delta: float) -> void:
	_bob_phase += delta * 3.4
	if pickup_cooldown > 0.0:
		pickup_cooldown = maxf(0.0, pickup_cooldown - delta)

	if hot_ring != null and hot_ring.visible:
		hot_ring.rotate_y(delta * 2.5)

	match state:
		State.ON_RACK:
			if model != null:
				model.position.y = sin(_bob_phase) * 0.04
				model.rotation.y += delta * 0.9
			if icon_sprite != null:
				icon_sprite.position = Vector3(0, 0.56, 0)
				icon_sprite.pixel_size = 0.0052
				icon_sprite.no_depth_test = false
			if ground_ring != null:
				ground_ring.visible = false
		State.CARRIED:
			if model != null:
				model.position.y = 0.0
				model.rotation = Vector3.ZERO
			if icon_sprite != null:
				var cam := get_viewport().get_camera_3d()
				if cam != null:
					var to_cam := (cam.global_position - global_position)
					to_cam.y = 0.0
					if to_cam.length() > 0.01:
						to_cam = to_cam.normalized()
					icon_sprite.global_position = global_position + Vector3(0, 0.18, 0) + to_cam * 0.34
				else:
					icon_sprite.position = Vector3(0, 0.18, 0.34)
				icon_sprite.pixel_size = 0.0044
				icon_sprite.no_depth_test = true
			if ground_ring != null:
				ground_ring.visible = false
		State.ON_GROUND:
			if model != null:
				model.position.y = absf(sin(_bob_phase * 0.8)) * 0.06
				model.rotation.y += delta * 1.2
			if icon_sprite != null:
				icon_sprite.position = Vector3(0, 0.62, 0)
				icon_sprite.pixel_size = 0.0056
				icon_sprite.no_depth_test = false
			if ground_ring != null:
				ground_ring.visible = true
				var base_s := 1.42 if is_nearest_highlight else 1.0
				var s := base_s + 0.14 * sin(_bob_phase * 1.8)
				ground_ring.scale = Vector3(s, 1.0, s)
		State.AIRBORNE:
			if ground_ring != null:
				ground_ring.visible = false
			if icon_sprite != null:
				icon_sprite.position = Vector3(0, 0.52, 0)
				icon_sprite.pixel_size = 0.0056
				icon_sprite.no_depth_test = true
			_air_time += delta
			var t := clampf(_air_time / _air_duration, 0.0, 1.0)
			var pos := _air_start.lerp(_air_end, t)
			pos.y += 4.0 * _air_height * t * (1.0 - t)
			global_position = pos
			if model != null:
				model.rotation.x += delta * 5.0
				model.rotation.y += delta * 3.0
			if _air_time >= 0.08:
				if _check_air_catch():
					return
			if t >= 1.0:
				_on_flight_landed()

func launch_arc(start_pos: Vector3, target_pos: Vector3, arc_height: float, duration: float, p_thrower: Node3D, p_target: Node3D, p_team: int, p_chain: int) -> void:
	state = State.AIRBORNE
	carrier = null
	rack_ref = null
	is_nearest_highlight = false
	thrower = p_thrower
	intended_target = p_target
	team_id = p_team
	pass_chain = p_chain
	_air_start = start_pos
	_air_end = target_pos
	_air_height = arc_height
	_air_duration = maxf(0.25, duration)
	_air_time = 0.0
	pickup_cooldown = 0.0
	global_position = start_pos

func drop_scatter(start_pos: Vector3, landing_pos: Vector3) -> void:
	state = State.AIRBORNE
	carrier = null
	rack_ref = null
	is_nearest_highlight = false
	thrower = null
	intended_target = null
	pass_chain = 0
	_air_start = start_pos
	_air_end = landing_pos
	_air_height = 0.9
	_air_duration = 0.42
	_air_time = 0.0
	pickup_cooldown = 0.55
	global_position = start_pos

func _check_air_catch() -> bool:
	var couriers := get_tree().get_nodes_in_group("couriers")
	for c in couriers:
		if not is_instance_valid(c):
			continue
		if c == thrower and _air_time < 0.35:
			continue
		if not c.has_method("can_catch_dabba"):
			continue
		var catch_center: Vector3 = c.global_position + Vector3(0, 1.35, 0)
		var dist := global_position.distance_to(catch_center)
		var catch_rad := 2.85 if (c == intended_target or (thrower != null and c.team_id == team_id)) else 1.35
		if dist <= catch_rad and c.can_catch_dabba():
			c.catch_dabba(self, thrower != null and c != thrower and c.team_id == team_id)
			return true
	if thrower != null:
		var zones := get_tree().get_nodes_in_group("delivery_zones")
		for z in zones:
			if not is_instance_valid(z):
				continue
			if z is DeliveryZone and not (z as DeliveryZone).is_active:
				continue
			if z.dest_code == dest_code:
				var z_pos: Vector3 = z.global_position + Vector3(0, 0.85, 0)
				if global_position.distance_to(z_pos) <= 2.55:
					z.accept_thrown_dabba(self, thrower)
					return true
	return false

func _on_flight_landed() -> void:
	if _check_air_catch():
		return
	state = State.ON_GROUND
	global_position = Vector3(_air_end.x, maxf(0.05, _air_end.y), _air_end.z)
	if model != null:
		model.rotation = Vector3.ZERO
	pass_chain = 0
	thrower = null
	intended_target = null
	if pickup_cooldown <= 0.0:
		pickup_cooldown = 0.20
	AudioManager.play_sfx("pickup", randf_range(0.85, 1.05), -6.0)
