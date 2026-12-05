extends Node3D
class_name DeliveryZone

signal dabba_delivered(zone: DeliveryZone, dabba: DabbaBox, courier: Node3D)

const CUSTOMER_SCENE := preload("res://assets/models/customer_npc.glb")
const CHEER_PHRASES := [
	"Thank you!",
	"Yum! Fresh!",
	"Right on time!",
	"Hot & tasty!",
	"Awesome!",
]

@export var dest_code: int = 1
@export var zone_radius: float = 2.65

var is_active: bool = true
var _pulse_time: float = 0.0
var _player_matches: bool = false

@onready var pad_model: Node3D = $PadModel
@onready var badge_sprite: Sprite3D = $BadgeSprite
@onready var name_label: Label3D = $NameLabel
@onready var beacon_ring: MeshInstance3D = $BeaconRing
@onready var burst_particles: CPUParticles3D = $BurstParticles

var _sign_pivot: Node3D
var _sign_bg: Sprite3D
var _sign_tex_idle: Texture2D
var _sign_tex_match: Texture2D
var _beam_mesh: MeshInstance3D
var _deliver_tag: Label3D
var _arrow_mesh: MeshInstance3D
var _pad_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D

static var _pill_tex_cache: Dictionary = {}

var _confetti_particles: CPUParticles3D
var _npc_root: Node3D
var _npc_arm_l: Node3D
var _npc_arm_r: Node3D
var _npc_head: Node3D
var _npc_speech: Label3D
var _npc_cheer_timer: float = 0.0
var _npc_speech_timer: float = 0.0
var _npc_phase: float = 0.0

func _ready() -> void:
	_npc_phase = randf() * TAU
	Localization.language_changed.connect(_update_labels)
	_build_signboard()
	_build_match_beacons()
	_build_confetti_burst()
	_build_customer_npc()
	_apply_visuals()
	_update_labels()

static func _get_pill_texture(code: int, is_match: bool, border_col: Color) -> Texture2D:
	var key := "%d_%s" % [code, "m" if is_match else "i"]
	if _pill_tex_cache.has(key):
		return _pill_tex_cache[key]
	var w := 176
	var h := 48
	var rad := 13.0
	var bw := 3.5 if is_match else 2.6
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fill_col := Color(
		0.08 + border_col.r * (0.24 if is_match else 0.06),
		0.06 + border_col.g * (0.24 if is_match else 0.06),
		0.05 + border_col.b * (0.24 if is_match else 0.06),
		0.95 if is_match else 0.90
	)
	var b_col := border_col.lerp(Color(1.0, 0.96, 0.68), 0.35) if is_match else border_col
	var half_w := float(w) * 0.5
	var half_h := float(h) * 0.5
	var inner_w := half_w - rad - 1.0
	var inner_h := half_h - rad - 1.0
	for y in range(h):
		var dy := absf(float(y) + 0.5 - half_h) - inner_h
		for x in range(w):
			var dx := absf(float(x) + 0.5 - half_w) - inner_w
			var qx := maxf(dx, 0.0)
			var qy := maxf(dy, 0.0)
			var dist := sqrt(qx * qx + qy * qy) + minf(maxf(dx, dy), 0.0) - rad
			if dist > 0.8:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif dist > -bw:
				var aa := clampf(0.8 - dist, 0.0, 1.0)
				img.set_pixel(x, y, Color(b_col.r, b_col.g, b_col.b, b_col.a * aa))
			else:
				img.set_pixel(x, y, fill_col)
	var tex := ImageTexture.create_from_image(img)
	_pill_tex_cache[key] = tex
	return tex

func _build_signboard() -> void:
	var info: Dictionary = GameState.get_dest_info(dest_code)
	var col: Color = info["color"]
	_sign_tex_idle = _get_pill_texture(dest_code, false, col)
	_sign_tex_match = _get_pill_texture(dest_code, true, col)

	_sign_pivot = Node3D.new()
	_sign_pivot.name = "SignPivot"
	_sign_pivot.position = Vector3(0, 3.05, 0.25)
	add_child(_sign_pivot)

	_sign_bg = Sprite3D.new()
	_sign_bg.name = "SignBg"
	_sign_bg.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_sign_bg.pixel_size = 0.0165
	_sign_bg.position = Vector3(0, 0.0, -0.02)
	_sign_bg.render_priority = 5
	_sign_bg.texture = _sign_tex_idle
	_sign_pivot.add_child(_sign_bg)

	if badge_sprite != null:
		badge_sprite.reparent(_sign_pivot, false)
		badge_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		badge_sprite.position = Vector3(0, 0.84, 0.02)
		badge_sprite.render_priority = 7

	if name_label != null:
		name_label.reparent(_sign_pivot, false)
		name_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		name_label.position = Vector3(0, 0.0, 0.03)
		name_label.pixel_size = 0.0068
		name_label.font_size = 52
		name_label.outline_size = 12
		name_label.render_priority = 8

func _build_match_beacons() -> void:
	var info: Dictionary = GameState.get_dest_info(dest_code)
	var col: Color = info["color"]

	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.65
	cyl.height = 5.2
	cyl.radial_segments = 24
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.mesh = cyl
	_beam_mesh.position = Vector3(0, 2.6, 0)
	_beam_mesh.visible = false
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.24)
	_beam_mesh.set_surface_override_material(0, _beam_mat)
	add_child(_beam_mesh)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.36
	cone.bottom_radius = 0.02
	cone.height = 0.54
	_arrow_mesh = MeshInstance3D.new()
	_arrow_mesh.mesh = cone
	_arrow_mesh.position = Vector3(0, 1.75, 0.0)
	_arrow_mesh.visible = false
	var amat := StandardMaterial3D.new()
	amat.albedo_color = col
	amat.emission_enabled = true
	amat.emission = col
	amat.emission_energy_multiplier = 1.5
	_arrow_mesh.set_surface_override_material(0, amat)
	add_child(_arrow_mesh)

	_deliver_tag = Label3D.new()
	_deliver_tag.position = Vector3(0, 1.56, 0.04)
	_deliver_tag.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_deliver_tag.pixel_size = 0.0072
	_deliver_tag.font = load("res://assets/fonts/font_display.tres")
	_deliver_tag.font_size = 50
	_deliver_tag.outline_size = 14
	_deliver_tag.render_priority = 9
	_deliver_tag.modulate = Color(1.0, 0.96, 0.45)
	_deliver_tag.outline_modulate = info["color_dark"]
	_deliver_tag.text = Localization.tr_key("zone_deliver_tag")
	_deliver_tag.visible = false
	if _sign_pivot != null:
		_sign_pivot.add_child(_deliver_tag)
	else:
		add_child(_deliver_tag)

func _build_confetti_burst() -> void:
	_confetti_particles = CPUParticles3D.new()
	_confetti_particles.position = Vector3(0, 0.85, 0)
	_confetti_particles.emitting = false
	_confetti_particles.amount = 28
	_confetti_particles.lifetime = 0.85
	_confetti_particles.one_shot = true
	_confetti_particles.explosiveness = 0.94
	_confetti_particles.direction = Vector3(0, 1, 0)
	_confetti_particles.spread = 75.0
	_confetti_particles.initial_velocity_min = 4.2
	_confetti_particles.initial_velocity_max = 8.2
	_confetti_particles.gravity = Vector3(0, -9.8, 0)
	_confetti_particles.scale_amount_min = 0.65
	_confetti_particles.scale_amount_max = 1.35

	var confetti_mesh := BoxMesh.new()
	confetti_mesh.size = Vector3(0.16, 0.04, 0.24)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.90, 0.45)
	mat.emission_energy_multiplier = 0.45
	confetti_mesh.material = mat
	_confetti_particles.mesh = confetti_mesh

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.86, 0.22))
	grad.add_point(0.35, Color(0.24, 0.92, 0.80))
	grad.add_point(0.7, Color(1.0, 0.36, 0.56))
	grad.set_color(1, Color(1.0, 1.0, 0.70, 0.0))
	_confetti_particles.color_ramp = grad
	add_child(_confetti_particles)

func _build_customer_npc() -> void:
	_npc_root = CUSTOMER_SCENE.instantiate() as Node3D
	_npc_root.position = Vector3(2.55, 0.0, -0.35)
	_npc_root.rotation.y = -0.55
	add_child(_npc_root)

	_npc_arm_l = _npc_root.find_child("ArmL", true, false) as Node3D
	_npc_arm_r = _npc_root.find_child("ArmR", true, false) as Node3D
	_npc_head = _npc_root.find_child("Head", true, false) as Node3D

	var npc_colors := {
		1: [Color(0.92, 0.28, 0.26), Color(0.98, 0.82, 0.24)],
		2: [Color(0.18, 0.52, 0.90), Color(0.96, 0.94, 0.88)],
		3: [Color(0.96, 0.54, 0.14), Color(0.16, 0.64, 0.60)],
		4: [Color(0.22, 0.66, 0.38), Color(0.98, 0.80, 0.24)],
	}
	var pair: Array = npc_colors.get(dest_code, npc_colors[1])
	_tint_npc_mat(_npc_root, "MatNpcTunic", pair[0])
	_tint_npc_mat(_npc_root, "MatNpcAccent", pair[1])

	_npc_speech = Label3D.new()
	_npc_speech.position = Vector3(0, 2.25, 0)
	_npc_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_npc_speech.pixel_size = 0.0062
	_npc_speech.font = load("res://assets/fonts/font_display.tres")
	_npc_speech.font_size = 38
	_npc_speech.outline_size = 12
	_npc_speech.modulate = Color(1.0, 0.98, 0.62)
	_npc_speech.outline_modulate = Color(0.12, 0.08, 0.04)
	_npc_speech.visible = false
	_npc_root.add_child(_npc_speech)

func _tint_npc_mat(node: Node, target_name: String, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.mesh.surface_get_material(s)
				if sm != null and sm.resource_name.begins_with(target_name):
					var nm := StandardMaterial3D.new()
					nm.albedo_color = col
					nm.roughness = 0.72
					mi.set_surface_override_material(s, nm)
	for ch in node.get_children():
		_tint_npc_mat(ch, target_name, col)

func _apply_visuals() -> void:
	var info: Dictionary = GameState.get_dest_info(dest_code)
	var col: Color = info["color"]
	_sign_tex_idle = _get_pill_texture(dest_code, false, col)
	_sign_tex_match = _get_pill_texture(dest_code, true, col)
	if _sign_bg != null:
		_sign_bg.texture = _sign_tex_match if _player_matches else _sign_tex_idle

	if pad_model != null:
		var core := pad_model.find_child("PadCenter", true, false) as MeshInstance3D
		if core != null:
			_pad_mat = StandardMaterial3D.new()
			_pad_mat.albedo_color = col
			_pad_mat.emission_enabled = true
			_pad_mat.emission = col
			_pad_mat.emission_energy_multiplier = 0.50
			core.set_surface_override_material(0, _pad_mat)

	if badge_sprite != null:
		var icon_path: String = info["icon_path"]
		if ResourceLoader.exists(icon_path):
			badge_sprite.texture = load(icon_path)
		badge_sprite.pixel_size = 0.0115

	if beacon_ring != null:
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
		_ring_mat.emission_enabled = true
		_ring_mat.emission = col
		_ring_mat.emission_energy_multiplier = 1.2
		beacon_ring.set_surface_override_material(0, _ring_mat)

	if burst_particles != null:
		burst_particles.color = col

func _update_labels(_lang: String = "") -> void:
	var info: Dictionary = GameState.get_dest_info(dest_code)
	if name_label != null:
		name_label.text = Localization.tr_key(info["name_key"])
		name_label.modulate = Color.WHITE
		name_label.outline_modulate = Color(0.05, 0.03, 0.02, 0.98)
	if _deliver_tag != null:
		_deliver_tag.text = Localization.tr_key("zone_deliver_tag")

func set_active(active: bool) -> void:
	is_active = active
	if _sign_pivot != null:
		_sign_pivot.visible = active
	if badge_sprite != null:
		badge_sprite.visible = active
	if name_label != null:
		name_label.visible = active
	if beacon_ring != null:
		beacon_ring.visible = active
	if _npc_root != null:
		_npc_root.visible = active
	if _pad_mat != null:
		var info: Dictionary = GameState.get_dest_info(dest_code)
		var col: Color = info["color"]
		if active:
			_pad_mat.albedo_color = col
			_pad_mat.emission_energy_multiplier = 0.50
		else:
			_pad_mat.albedo_color = Color(0.45, 0.43, 0.40)
			_pad_mat.emission_energy_multiplier = 0.0
	if not active:
		set_player_matches(false)

func set_player_matches(matches: bool) -> void:
	_player_matches = matches and is_active
	if _beam_mesh != null:
		_beam_mesh.visible = _player_matches
	if _arrow_mesh != null:
		_arrow_mesh.visible = _player_matches
	if _deliver_tag != null:
		_deliver_tag.visible = _player_matches
	if _sign_bg != null:
		_sign_bg.texture = _sign_tex_match if _player_matches else _sign_tex_idle
	if _ring_mat != null and is_active:
		var info: Dictionary = GameState.get_dest_info(dest_code)
		var col: Color = info["color"]
		_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.98 if _player_matches else 0.78)
		_ring_mat.emission_energy_multiplier = 2.1 if _player_matches else 0.95
	if _pad_mat != null and is_active:
		_pad_mat.emission_energy_multiplier = 1.45 if _player_matches else 0.50

func _process(delta: float) -> void:
	if not is_active:
		return
	_pulse_time += delta * (5.5 if _player_matches else 2.2)
	_npc_phase += delta * 3.0

	if beacon_ring != null:
		var s := (1.12 + 0.16 * sin(_pulse_time)) if _player_matches else (0.98 + 0.04 * sin(_pulse_time))
		beacon_ring.scale = Vector3(s, 1.0, s)
		beacon_ring.position.y = 0.12 + (0.10 * (0.5 + 0.5 * sin(_pulse_time)) if _player_matches else 0.0)
	if _sign_pivot != null:
		var base_y := 3.28 if _player_matches else 3.00
		var bob := 0.13 * sin(_pulse_time * 0.9) if _player_matches else 0.04 * sin(_pulse_time * 0.7)
		_sign_pivot.position.y = base_y + bob
		var sign_scale := (1.16 + 0.07 * sin(_pulse_time)) if _player_matches else 0.96
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_sign_pivot.global_basis = cam.global_basis * Basis.from_scale(Vector3.ONE * sign_scale)
		else:
			_sign_pivot.scale = Vector3.ONE * sign_scale
	if name_label != null:
		if _player_matches:
			var glow := 0.5 + 0.5 * sin(_pulse_time * 1.4)
			name_label.modulate = Color(1.0, 0.98 - 0.06 * glow, 0.72 + 0.24 * glow)
		else:
			name_label.modulate = Color.WHITE
	if _beam_mesh != null and _beam_mesh.visible and _beam_mat != null:
		var info: Dictionary = GameState.get_dest_info(dest_code)
		var col: Color = info["color"]
		_beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.18 + 0.12 * (0.5 + 0.5 * sin(_pulse_time)))
	if _arrow_mesh != null and _arrow_mesh.visible:
		_arrow_mesh.position.y = 1.65 + 0.20 * sin(_pulse_time * 1.2)
		_arrow_mesh.rotate_y(delta * 2.8)
	if _deliver_tag != null and _deliver_tag.visible:
		_deliver_tag.position.y = 1.56 + 0.06 * sin(_pulse_time * 1.4)

	# Animate customer NPC
	if _npc_root != null:
		if _npc_cheer_timer > 0.0:
			_npc_cheer_timer = maxf(0.0, _npc_cheer_timer - delta)
			_npc_root.position.y = absf(sin(_npc_cheer_timer * 14.0)) * 0.34
			if _npc_arm_l != null:
				_npc_arm_l.rotation.z = -2.6 + sin(_npc_cheer_timer * 22.0) * 0.3
			if _npc_arm_r != null:
				_npc_arm_r.rotation.z = 2.6 - sin(_npc_cheer_timer * 22.0) * 0.3
		elif _player_matches:
			_npc_root.position.y = absf(sin(_npc_phase * 2.5)) * 0.06
			if _npc_arm_r != null:
				_npc_arm_r.rotation.z = 2.3 + sin(_npc_phase * 5.0) * 0.45
			if _npc_arm_l != null:
				_npc_arm_l.rotation.z = -0.15
		else:
			_npc_root.position.y = 0.0
			if _npc_arm_l != null:
				_npc_arm_l.rotation.z = -0.12 + sin(_npc_phase) * 0.05
			if _npc_arm_r != null:
				_npc_arm_r.rotation.z = 0.12 - sin(_npc_phase) * 0.05
		if _npc_head != null:
			_npc_head.rotation.y = sin(_npc_phase * 0.7) * 0.18

	if _npc_speech != null and _npc_speech.visible:
		_npc_speech_timer -= delta
		_npc_speech.position.y = 2.25 + (1.4 - clampf(_npc_speech_timer, 0.0, 1.4)) * 0.25
		if _npc_speech_timer <= 0.0:
			_npc_speech.visible = false

func accept_thrown_dabba(dabba: DabbaBox, thrower: Node3D) -> void:
	dabba_delivered.emit(self, dabba, thrower)
	celebrate()
	dabba.queue_free()

func celebrate() -> void:
	if burst_particles != null:
		burst_particles.restart()
		burst_particles.emitting = true
	if _confetti_particles != null:
		_confetti_particles.restart()
		_confetti_particles.emitting = true
	if pad_model != null:
		var tw := create_tween()
		tw.tween_property(pad_model, "scale", Vector3(1.16, 0.88, 1.16), 0.09)
		tw.tween_property(pad_model, "scale", Vector3.ONE, 0.18)
	_npc_cheer_timer = 1.25
	if _npc_speech != null:
		_npc_speech.text = CHEER_PHRASES[randi() % CHEER_PHRASES.size()]
		_npc_speech.visible = true
		_npc_speech_timer = 1.4
