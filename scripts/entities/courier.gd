extends CharacterBody3D
class_name Courier

signal stack_changed(courier: Courier)
signal stability_changed(courier: Courier, value: float)
signal delivered_dabba(courier: Courier, dabba: DabbaBox, zone: DeliveryZone)
signal caught_pass(courier: Courier, dabba: DabbaBox, is_team_pass: bool)
signal stack_toppled(courier: Courier, count: int)
signal context_prompt_changed(prompt_key: String)

@export var is_player: bool = false
@export var team_id: int = 1 # 1 = Team Saffron, 2 = Team Monsoon
@export var courier_name: String = "Courier"

const BASE_SPEED := 8.5
const ACCEL := 62.0
const FRICTION := 56.0
const JUMP_VEL := 8.6
const GRAVITY := 23.0
const COYOTE_TIME := 0.16
const JUMP_BUFFER_TIME := 0.16
const STACK_SPACING := 0.36

var stack: Array[DabbaBox] = []
var stability: float = 100.0
var in_puddle_count: int = 0
var play_bounds_x: float = 18.5
var play_bounds_z: float = 13.5

# Input / AI control vectors
var virtual_move_vec: Vector2 = Vector2.ZERO
var bot_move_vec: Vector2 = Vector2.ZERO

var _coyote_timer: float = 0.0
var _jump_buffer: float = 0.0
var _topple_grace: float = 0.0
var _throw_anim_timer: float = 0.0
var _catch_ready_timer: float = 0.0
var _celebrate_timer: float = 0.0
var _hold_grab_timer: float = 0.0
var _step_timer: float = 0.0
var _prev_yaw: float = 0.0
var _stack_sway: Vector2 = Vector2.ZERO
var _stack_sway_vel: Vector2 = Vector2.ZERO
var _last_prompt: String = ""
var _bot_brain: Node = null
var _arc_phase: float = 0.0

@onready var model_root: Node3D = $CourierModel
@onready var stack_root: Node3D = $StackRoot
@onready var player_ring: MeshInstance3D = $PlayerRing
@onready var arc_container: Node3D = $ArcPreview

var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _walk_phase: float = 0.0
var _splash_particles: CPUParticles3D

var _arc_dots: Array[MeshInstance3D] = []
var _arc_ring: MeshInstance3D
var _pass_reticle: Node3D
var _reticle_diamond: MeshInstance3D
var _reticle_label: Label3D
var _wobble_label: Label3D
var _arc_mat_locked: StandardMaterial3D
var _arc_mat_zone: StandardMaterial3D
var _arc_mat_free: StandardMaterial3D

func _ready() -> void:
	_prev_yaw = rotation.y
	_find_limb_nodes()
	_apply_team_colors()
	_setup_splash_particles()
	_setup_arc_preview()
	_setup_wobble_indicator()
	if is_player and not GameState.cosmetics_changed.is_connected(_on_cosmetics_changed):
		GameState.cosmetics_changed.connect(_on_cosmetics_changed)
	if not is_player:
		var BrainScript := preload("res://scripts/ai/bot_brain.gd")
		_bot_brain = BrainScript.new()
		_bot_brain.name = "BotBrain"
		add_child(_bot_brain)

func _on_cosmetics_changed() -> void:
	if is_inside_tree() and is_player:
		_apply_team_colors()

func _find_limb_nodes() -> void:
	if model_root == null:
		return
	_torso = model_root.find_child("Torso", true, false) as Node3D
	_head = model_root.find_child("Head", true, false) as Node3D
	_arm_l = model_root.find_child("ArmL", true, false) as Node3D
	_arm_r = model_root.find_child("ArmR", true, false) as Node3D
	_leg_l = model_root.find_child("LegL", true, false) as Node3D
	_leg_r = model_root.find_child("LegR", true, false) as Node3D

func _setup_splash_particles() -> void:
	_splash_particles = CPUParticles3D.new()
	_splash_particles.position = Vector3(0, 0.08, 0)
	_splash_particles.emitting = false
	_splash_particles.amount = 14
	_splash_particles.lifetime = 0.35
	_splash_particles.direction = Vector3(0, 1, 0)
	_splash_particles.spread = 70.0
	_splash_particles.initial_velocity_min = 2.0
	_splash_particles.initial_velocity_max = 3.8
	_splash_particles.gravity = Vector3(0, -12, 0)
	var sph := SphereMesh.new()
	sph.radius = 0.06
	sph.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.65, 0.88, 1.0, 0.80)
	sph.material = mat
	_splash_particles.mesh = sph
	add_child(_splash_particles)

func apply_outfit_override(outfit_id: String) -> void:
	var cfg := GameState.get_outfit_config(outfit_id)
	var tunic_col: Color = cfg.get("tunic", Color(0.96, 0.52, 0.10))
	var cap_col: Color = cfg.get("cap", Color(0.98, 0.96, 0.90))
	var accent_col: Color = cfg.get("accent", Color(0.08, 0.56, 0.58))
	var pants_col: Color = cfg.get("pants", Color(0.18, 0.20, 0.26))
	var metallic := float(cfg.get("metallic", 0.0))
	var emission := float(cfg.get("emission", 0.0))
	if model_root != null:
		_tint_meshes_with_mat(model_root, "MatTunic", tunic_col, metallic, emission)
		_tint_meshes_with_mat(model_root, "MatCap", cap_col, metallic * 0.5, 0.0)
		_tint_meshes_with_mat(model_root, "MatAccent", accent_col, metallic * 0.5, emission * 0.5)
		_tint_meshes_with_mat(model_root, "MatPants", pants_col, 0.0, 0.0)

func _apply_team_colors() -> void:
	var tunic_col := Color(0.96, 0.52, 0.10) # Player Saffron
	var cap_col := Color(0.98, 0.96, 0.90)
	var accent_col := Color(0.08, 0.56, 0.58)
	var pants_col := Color(0.18, 0.20, 0.26)
	var metallic := 0.0
	var emission := 0.0
	var ring_col := Color(1.0, 0.85, 0.18, 0.92)

	if is_player:
		var cfg := GameState.get_outfit_config()
		tunic_col = cfg.get("tunic", tunic_col)
		cap_col = cfg.get("cap", cap_col)
		accent_col = cfg.get("accent", accent_col)
		pants_col = cfg.get("pants", pants_col)
		metallic = float(cfg.get("metallic", 0.0))
		emission = float(cfg.get("emission", 0.0))
	elif team_id == 1:
		tunic_col = Color(0.08, 0.58, 0.56) # Teammate Teal
		cap_col = Color(0.98, 0.84, 0.25)
		accent_col = Color(0.96, 0.52, 0.10)
		ring_col = Color(0.25, 0.92, 0.78, 0.78)
	elif team_id == 2:
		tunic_col = Color(0.38, 0.24, 0.68) # Rival Monsoon Indigo/Berry
		cap_col = Color(0.90, 0.22, 0.28)
		accent_col = Color(0.90, 0.22, 0.28)
		ring_col = Color(0.92, 0.25, 0.35, 0.80)

	if model_root != null:
		_tint_meshes_with_mat(model_root, "MatTunic", tunic_col, metallic, emission)
		_tint_meshes_with_mat(model_root, "MatCap", cap_col, metallic * 0.5, 0.0)
		_tint_meshes_with_mat(model_root, "MatAccent", accent_col, metallic * 0.5, emission * 0.5)
		_tint_meshes_with_mat(model_root, "MatPants", pants_col, 0.0, 0.0)

	if player_ring != null:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = ring_col
		mat.emission_enabled = true
		mat.emission = Color(ring_col.r, ring_col.g, ring_col.b)
		mat.emission_energy_multiplier = 1.25 if is_player else 0.65
		player_ring.set_surface_override_material(0, mat)
		player_ring.scale = Vector3(1.22, 1.0, 1.22) if is_player else Vector3(0.98, 1.0, 0.98)

func _tint_meshes_with_mat(node: Node, target_mat_name: String, col: Color, metallic: float = 0.0, emission_strength: float = 0.0) -> void:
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
		_tint_meshes_with_mat(ch, target_mat_name, col, metallic, emission_strength)

func _setup_wobble_indicator() -> void:
	if not is_player:
		return
	_wobble_label = Label3D.new()
	_wobble_label.position = Vector3(0, 2.8, 0)
	_wobble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_wobble_label.pixel_size = 0.0065
	_wobble_label.font = load("res://assets/fonts/font_display.tres")
	_wobble_label.font_size = 42
	_wobble_label.outline_size = 12
	_wobble_label.text = "!"
	_wobble_label.visible = false
	add_child(_wobble_label)

func _setup_arc_preview() -> void:
	if arc_container == null:
		return
	arc_container.top_level = true

	_arc_mat_locked = StandardMaterial3D.new()
	_arc_mat_locked.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_mat_locked.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat_locked.albedo_color = Color(0.10, 0.88, 0.38, 0.95)

	_arc_mat_zone = StandardMaterial3D.new()
	_arc_mat_zone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_mat_zone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat_zone.albedo_color = Color(0.10, 0.82, 0.98, 0.95)

	_arc_mat_free = StandardMaterial3D.new()
	_arc_mat_free.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_mat_free.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat_free.albedo_color = Color(0.85, 0.92, 1.0, 0.60)

	var sphere := SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	for i in range(12):
		var dot := MeshInstance3D.new()
		dot.mesh = sphere
		dot.visible = false
		arc_container.add_child(dot)
		_arc_dots.append(dot)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.74
	_arc_ring = MeshInstance3D.new()
	_arc_ring.mesh = torus
	_arc_ring.visible = false
	arc_container.add_child(_arc_ring)

	_pass_reticle = Node3D.new()
	_pass_reticle.visible = false
	arc_container.add_child(_pass_reticle)

	var diamond_mesh := BoxMesh.new()
	diamond_mesh.size = Vector3(0.45, 0.45, 0.45)
	_reticle_diamond = MeshInstance3D.new()
	_reticle_diamond.mesh = diamond_mesh
	_reticle_diamond.rotation = Vector3(PI * 0.25, 0.0, PI * 0.25)
	_reticle_diamond.position = Vector3(0, 2.35, 0)
	_pass_reticle.add_child(_reticle_diamond)

	_reticle_label = Label3D.new()
	_reticle_label.position = Vector3(0, 2.95, 0)
	_reticle_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_reticle_label.pixel_size = 0.0072
	_reticle_label.font = load("res://assets/fonts/font_display.tres")
	_reticle_label.font_size = 46
	_reticle_label.outline_size = 14
	_reticle_label.modulate = Color(0.28, 1.0, 0.52)
	_reticle_label.outline_modulate = Color(0.05, 0.22, 0.08)
	_reticle_label.text = Localization.tr_key("reticle_pass")
	_pass_reticle.add_child(_reticle_label)

func _physics_process(delta: float) -> void:
	if _topple_grace > 0.0:
		_topple_grace = maxf(0.0, _topple_grace - delta)
	if _throw_anim_timer > 0.0:
		_throw_anim_timer = maxf(0.0, _throw_anim_timer - delta)
	if _catch_ready_timer > 0.0:
		_catch_ready_timer = maxf(0.0, _catch_ready_timer - delta)
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
	if _hold_grab_timer > 0.0:
		_hold_grab_timer = maxf(0.0, _hold_grab_timer - delta)

	var move_input := Vector2.ZERO
	if is_player:
		var kb := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
		move_input = kb + virtual_move_vec
		if move_input.length() > 1.0:
			move_input = move_input.normalized()

		if Input.is_action_just_pressed("jump"):
			_jump_buffer = JUMP_BUFFER_TIME
		if Input.is_action_just_pressed("interact"):
			trigger_interact()
			_hold_grab_timer = 0.24
		elif Input.is_action_pressed("interact") and _hold_grab_timer <= 0.0:
			if stack.size() < GameState.MAX_STACK_SIZE:
				trigger_interact()
			_hold_grab_timer = 0.20
		if Input.is_action_just_pressed("pass_throw"):
			trigger_pass()
	else:
		move_input = bot_move_vec
		if move_input.length() > 1.0:
			move_input = move_input.normalized()

	# Coyote & Jump buffer
	if is_on_floor():
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	if _jump_buffer > 0.0:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
		if _coyote_timer > 0.0:
			velocity.y = JUMP_VEL
			_coyote_timer = 0.0
			_jump_buffer = 0.0
			if is_player:
				AudioManager.play_sfx("jump", randf_range(0.95, 1.08), -5.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Speed scaled gently by stack weight & fun hydro-boost slip/slide puddles!
	var stack_count := stack.size()
	var weight_mult := 1.0 - 0.035 * float(stack_count)
	var in_puddle := in_puddle_count > 0
	var puddle_mult := 1.28 if in_puddle else 1.0
	var max_spd := BASE_SPEED * weight_mult * puddle_mult

	var eff_accel := ACCEL * (0.58 if in_puddle else 1.0)
	var eff_friction := FRICTION * (0.28 if in_puddle else 1.0)

	var target_vel := Vector3(move_input.x, 0.0, move_input.y) * max_spd
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if move_input.length() > 0.05:
		horiz = horiz.move_toward(target_vel, eff_accel * delta)
	else:
		horiz = horiz.move_toward(Vector3.ZERO, eff_friction * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	if _splash_particles != null:
		_splash_particles.emitting = in_puddle and is_on_floor() and horiz.length() > 1.8

	var pre_speed := horiz.length()
	move_and_slide()

	if get_slide_collision_count() > 0 and pre_speed > 5.5 and stack_count >= 3:
		for c_idx in range(get_slide_collision_count()):
			var col := get_slide_collision(c_idx)
			if absf(col.get_normal().y) < 0.4:
				var impact := absf(col.get_normal().dot(horiz.normalized()))
				if impact > 0.65 and _topple_grace <= 0.0:
					_drain_stability(10.0 * delta * float(stack_count))

	var turn_rate := 18.5 * (1.0 - 0.038 * float(stack_count))
	if in_puddle:
		turn_rate *= 0.82
	if move_input.length() > 0.08:
		var target_yaw := atan2(-move_input.x, -move_input.y)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_rate * delta, 0.0, 1.0))

	if not stack.is_empty():
		var auto_zone := _find_matching_delivery_zone(0.35)
		if auto_zone != null:
			_deliver_to_zone(auto_zone)

	var yaw_delta := angle_difference(_prev_yaw, rotation.y)
	_prev_yaw = rotation.y
	var yaw_rate := yaw_delta / maxf(delta, 0.001)

	_update_stack_physics(delta, horiz, yaw_rate)
	_update_character_animation(delta, horiz.length())

	if is_player:
		_update_arc_preview(delta)
		_update_context_highlights()

func _update_stack_physics(delta: float, horiz_vel: Vector3, yaw_rate: float) -> void:
	var n := stack.size()
	var spd := horiz_vel.length()

	if n >= 2 and _topple_grace <= 0.0:
		var turn_stress := absf(yaw_rate) * (spd / BASE_SPEED) * float(n - 1) * 3.0
		if in_puddle_count > 0 and spd > 4.0:
			turn_stress *= 1.35
		if turn_stress > 15.5:
			_drain_stability((turn_stress - 13.5) * delta * 0.72)
		else:
			_recover_stability(38.0 * delta)
	else:
		_recover_stability(48.0 * delta)

	var local_vel := global_transform.basis.inverse() * horiz_vel
	var target_sway := Vector2(
		clampf(yaw_rate * 0.038 * (0.4 + 0.22 * spd), -0.34, 0.34),
		clampf(-local_vel.z * 0.022, -0.22, 0.22)
	)
	if stability < 45.0 and n >= 2:
		var wobble := sin(Time.get_ticks_msec() * 0.018) * ((45.0 - stability) / 45.0) * 0.14
		target_sway.x += wobble

	var spring_k := 46.0
	var damping := 9.2
	var force := (target_sway - _stack_sway) * spring_k - _stack_sway_vel * damping
	_stack_sway_vel += force * delta
	_stack_sway += _stack_sway_vel * delta

	if stack_root != null:
		for i in range(n):
			var d := stack[i]
			if not is_instance_valid(d):
				continue
			var bend := pow(float(i + 1) / 3.2, 1.3)
			var local_pos := Vector3(_stack_sway.x * bend, i * STACK_SPACING, _stack_sway.y * bend)
			d.position = d.position.lerp(local_pos, clampf(22.0 * delta, 0.0, 1.0))
			d.rotation = Vector3(_stack_sway.y * bend * 0.42, 0.0, -_stack_sway.x * bend * 0.42)

	if _wobble_label != null:
		if is_player and n >= 2 and stability < 68.0:
			_wobble_label.visible = true
			_wobble_label.position.y = 2.15 + float(n) * STACK_SPACING
			_wobble_label.text = "!" if stability > 35.0 else "!! STEADY !!"
			_wobble_label.modulate = Color(1.0, 0.85, 0.22) if stability > 35.0 else Color(1.0, 0.28, 0.22)
		else:
			_wobble_label.visible = false

func _drain_stability(amount: float) -> void:
	var prev := stability
	stability = maxf(0.0, stability - amount)
	if not is_equal_approx(prev, stability):
		stability_changed.emit(self, stability)
	if stability <= 0.0 and stack.size() >= 2 and _topple_grace <= 0.0:
		topple_stack()

func _recover_stability(amount: float) -> void:
	if stability >= 100.0:
		return
	stability = minf(100.0, stability + amount)
	stability_changed.emit(self, stability)

func topple_stack() -> void:
	if stack.is_empty():
		return
	var drop_count := mini(stack.size(), maxi(2, stack.size() - 1))
	_topple_grace = 1.35
	stability = 68.0
	stability_changed.emit(self, stability)
	AudioManager.play_sfx("topple", randf_range(0.92, 1.08), -1.0)

	for i in range(drop_count):
		var d := stack.pop_back() as DabbaBox
		if not is_instance_valid(d):
			continue
		var world_pos := d.global_position
		if d.get_parent() == stack_root:
			stack_root.remove_child(d)
			get_tree().current_scene.add_child(d)
		var ang := randf() * TAU
		var dist := randf_range(1.6, 2.8)
		var land := Vector3(
			clampf(global_position.x + cos(ang) * dist, -play_bounds_x, play_bounds_x),
			0.05,
			clampf(global_position.z + sin(ang) * dist, -play_bounds_z, play_bounds_z)
		)
		d.drop_scatter(world_pos, land)

	stack_changed.emit(self)
	stack_toppled.emit(self, drop_count)

func _update_character_animation(delta: float, horiz_speed: float) -> void:
	if model_root == null:
		return
	var is_moving := horiz_speed > 0.45
	if is_moving:
		_walk_phase += delta * horiz_speed * 2.1
		if is_on_floor():
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = clampf(0.32 - horiz_speed * 0.014, 0.18, 0.30)
				if is_player:
					AudioManager.play_sfx("step", randf_range(0.92, 1.12), -14.0)
	else:
		_walk_phase = lerp(_walk_phase, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	var stride := sin(_walk_phase) * 0.65 if is_moving and is_on_floor() else 0.0
	if _leg_l != null:
		_leg_l.rotation.x = stride
	if _leg_r != null:
		_leg_r.rotation.x = -stride

	if _arm_l != null and _arm_r != null:
		if _celebrate_timer > 0.0:
			var cheer := sin(_celebrate_timer * 24.0) * 0.35
			_arm_l.rotation.x = -2.85 + cheer
			_arm_r.rotation.x = -2.85 - cheer
		elif _throw_anim_timer > 0.0:
			_arm_r.rotation.x = -2.2
			_arm_l.rotation.x = -0.6
		elif _catch_ready_timer > 0.0:
			_arm_l.rotation.x = -1.65
			_arm_r.rotation.x = -1.65
		elif stack.size() > 0:
			_arm_l.rotation.x = -2.65
			_arm_r.rotation.x = -2.65
		else:
			_arm_l.rotation.x = -stride * 0.8
			_arm_r.rotation.x = stride * 0.8

	if _torso != null:
		var lean := clampf(horiz_speed * 0.025, 0.0, 0.18) if is_moving else 0.0
		_torso.rotation.x = lerp(_torso.rotation.x, lean, clampf(12.0 * delta, 0.0, 1.0))
		var bob := absf(sin(_walk_phase)) * 0.05 if is_moving and is_on_floor() else 0.0
		if _celebrate_timer > 0.0:
			bob += absf(sin(_celebrate_timer * 14.0)) * 0.18
		model_root.position.y = bob

func trigger_jump() -> void:
	_jump_buffer = JUMP_BUFFER_TIME

func trigger_interact() -> void:
	var best_zone := _find_matching_delivery_zone(0.75)
	if best_zone != null:
		_deliver_to_zone(best_zone)
		return

	if stack.size() >= GameState.MAX_STACK_SIZE:
		return

	var ground_dabba := _find_nearest_ground_dabba()
	if ground_dabba != null:
		add_dabba_to_stack(ground_dabba)
		return

	var rack := _find_nearest_pickup_rack()
	if rack != null:
		var d := rack.take_dabba()
		if d != null:
			add_dabba_to_stack(d)

func trigger_pass() -> void:
	if stack.is_empty():
		return
	var d := stack.pop_back() as DabbaBox
	if not is_instance_valid(d):
		stack_changed.emit(self)
		return

	var target_info := _compute_pass_target(d.dest_code)
	var target_pos: Vector3 = target_info["pos"]
	var target_node: Node3D = target_info["node"]
	var is_team_pass: bool = target_info["is_teammate"]

	var start_pos := d.global_position
	if d.get_parent() == stack_root:
		stack_root.remove_child(d)
		get_tree().current_scene.add_child(d)

	var dist := start_pos.distance_to(target_pos)
	var duration := clampf(0.30 + dist * 0.042, 0.32, 0.80)
	var arc_h := clampf(1.35 + dist * 0.14, 1.4, 3.4)
	var next_chain := (d.pass_chain + 1) if is_team_pass else 0

	if target_node != null and target_node is Courier:
		(target_node as Courier).notify_incoming_pass()

	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length() > 0.1:
		rotation.y = atan2(-dir.x, -dir.z)

	_throw_anim_timer = 0.25
	AudioManager.play_sfx("throw", randf_range(0.95, 1.12), -2.0)
	d.launch_arc(start_pos, target_pos, arc_h, duration, self, target_node, team_id, next_chain)
	stack_changed.emit(self)

func notify_incoming_pass() -> void:
	_catch_ready_timer = 0.95

func add_dabba_to_stack(d: DabbaBox) -> void:
	if d == null or not is_instance_valid(d):
		return
	if stack.size() >= GameState.MAX_STACK_SIZE:
		return
	d.state = DabbaBox.State.CARRIED
	d.carrier = self
	d.rack_ref = null
	d.team_id = team_id
	d.is_nearest_highlight = false
	if d.get_parent() != null:
		d.get_parent().remove_child(d)
	stack_root.add_child(d)
	d.position = Vector3(0, stack.size() * STACK_SPACING, 0)
	d.rotation = Vector3.ZERO
	stack.append(d)
	AudioManager.play_sfx("stack" if stack.size() > 1 else "pickup", 0.92 + 0.07 * float(stack.size()), -2.0)
	stack_changed.emit(self)

func can_catch_dabba() -> bool:
	return stack.size() < GameState.MAX_STACK_SIZE and _topple_grace <= 0.5

func catch_dabba(d: DabbaBox, is_team_pass: bool) -> void:
	_catch_ready_timer = 0.30
	add_dabba_to_stack(d)
	if is_team_pass:
		AudioManager.play_sfx("catch", 1.0 + 0.06 * float(d.pass_chain), -1.0)
	else:
		AudioManager.play_sfx("pickup", 1.05, -2.0)
	caught_pass.emit(self, d, is_team_pass)

func has_code_in_stack(code: int) -> bool:
	for d in stack:
		if is_instance_valid(d) and d.dest_code == code:
			return true
	return false

func _deliver_to_zone(zone: DeliveryZone) -> void:
	var delivered_any := false
	var remaining: Array[DabbaBox] = []
	for d in stack:
		if is_instance_valid(d) and d.dest_code == zone.dest_code:
			delivered_any = true
			delivered_dabba.emit(self, d, zone)
			d.queue_free()
		elif is_instance_valid(d):
			remaining.append(d)
	if delivered_any:
		stack = remaining
		_celebrate_timer = 0.45
		zone.celebrate()
		AudioManager.play_sfx("deliver", randf_range(0.98, 1.06), -1.0)
		stack_changed.emit(self)

func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _find_matching_delivery_zone(extra_pad: float = 0.35) -> DeliveryZone:
	if stack.is_empty():
		return null
	var zones := get_tree().get_nodes_in_group("delivery_zones")
	for z in zones:
		if z is DeliveryZone:
			var dz := z as DeliveryZone
			if not dz.is_active:
				continue
			if _xz_dist(global_position, dz.global_position) <= dz.zone_radius + extra_pad:
				if has_code_in_stack(dz.dest_code):
					return dz
	return null

func _find_nearest_ground_dabba() -> DabbaBox:
	var best: DabbaBox = null
	var best_d := 2.95
	for node in get_tree().get_nodes_in_group("dabbas"):
		if node is DabbaBox:
			var db := node as DabbaBox
			if db.state == DabbaBox.State.ON_GROUND and db.pickup_cooldown <= 0.0:
				var dist := _xz_dist(global_position, db.global_position)
				if dist < best_d:
					best_d = dist
					best = db
	return best

func _find_nearest_pickup_rack() -> PickupRack:
	var best: PickupRack = null
	var best_d := 3.35
	for node in get_tree().get_nodes_in_group("pickup_racks"):
		if node is PickupRack:
			var r := node as PickupRack
			if not r.get_available_dabbas().is_empty():
				var dist := _xz_dist(global_position, r.global_position)
				if dist < best_d:
					best_d = dist
					best = r
	return best

func get_pass_target_info() -> Dictionary:
	if stack.is_empty():
		return {}
	var top_d := stack[stack.size() - 1]
	if not is_instance_valid(top_d):
		return {}
	return _compute_pass_target(top_d.dest_code)

func _compute_pass_target(dabba_code: int) -> Dictionary:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()

	var match_zone: DeliveryZone = null
	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone and (z as DeliveryZone).is_active and (z as DeliveryZone).dest_code == dabba_code:
			match_zone = z as DeliveryZone
			break

	var best_mate: Courier = null
	var best_score := -999.0
	for c in get_tree().get_nodes_in_group("couriers"):
		if c is Courier and c != self:
			var mate := c as Courier
			if mate.team_id == team_id and mate.can_catch_dabba():
				var to_mate: Vector3 = mate.global_position - global_position
				var horiz_dist := Vector2(to_mate.x, to_mate.z).length()
				if horiz_dist > 1.2 and horiz_dist <= 18.0:
					var dir_n := Vector3(to_mate.x, 0, to_mate.z).normalized()
					var align := fwd.dot(dir_n)
					var score := align * 7.0 - horiz_dist * 0.25
					if match_zone != null:
						var my_z := _xz_dist(global_position, match_zone.global_position)
						var mate_z := _xz_dist(mate.global_position, match_zone.global_position)
						if mate_z < my_z:
							score += (my_z - mate_z) * 0.65
					if score > best_score:
						best_score = score
						best_mate = mate

	if best_mate != null:
		return {
			"pos": best_mate.global_position + Vector3(0, 1.15, 0),
			"node": best_mate,
			"is_teammate": true,
			"is_zone": false,
			"locked": true,
		}

	if match_zone != null:
		var to_z := match_zone.global_position - global_position
		var z_dist := Vector2(to_z.x, to_z.z).length()
		if z_dist <= 13.5 and fwd.dot(Vector3(to_z.x, 0, to_z.z).normalized()) > 0.15:
			return {
				"pos": match_zone.global_position + Vector3(0, 0.55, 0),
				"node": match_zone,
				"is_teammate": false,
				"is_zone": true,
				"locked": true,
			}

	var raw_end := global_position + fwd * 8.5
	raw_end.x = clampf(raw_end.x, -play_bounds_x, play_bounds_x)
	raw_end.z = clampf(raw_end.z, -play_bounds_z, play_bounds_z)
	raw_end.y = 0.08
	return {
		"pos": raw_end,
		"node": null,
		"is_teammate": false,
		"is_zone": false,
		"locked": false,
	}

func _update_arc_preview(delta: float) -> void:
	if arc_container == null:
		return
	if stack.is_empty():
		for dot in _arc_dots:
			dot.visible = false
		if _arc_ring != null:
			_arc_ring.visible = false
		if _pass_reticle != null:
			_pass_reticle.visible = false
		return

	var top_dabba := stack[stack.size() - 1]
	if not is_instance_valid(top_dabba):
		return
	var target_info := _compute_pass_target(top_dabba.dest_code)
	var p0 := top_dabba.global_position
	var p1: Vector3 = target_info["pos"]
	var dist := p0.distance_to(p1)
	var arc_h := clampf(1.35 + dist * 0.14, 1.4, 3.4)
	var is_mate: bool = target_info["is_teammate"]
	var is_zone: bool = target_info.get("is_zone", false)
	var mat := _arc_mat_locked if is_mate else (_arc_mat_zone if is_zone else _arc_mat_free)

	_arc_phase = fmod(_arc_phase + delta * 1.35, 1.0)
	var n_dots := _arc_dots.size()
	for i in range(n_dots):
		var t := fmod(float(i) / float(n_dots) + _arc_phase, 1.0)
		t = clampf(t, 0.04, 0.96)
		var pos := p0.lerp(p1, t)
		pos.y += 4.0 * arc_h * t * (1.0 - t)
		_arc_dots[i].global_position = pos
		_arc_dots[i].visible = true
		_arc_dots[i].scale = Vector3.ONE * (0.75 + 0.45 * sin(t * PI))
		_arc_dots[i].set_surface_override_material(0, mat)

	if _arc_ring != null:
		var t_node: Node3D = target_info["node"]
		if is_mate and t_node != null:
			_arc_ring.global_position = t_node.global_position + Vector3(0, 0.12, 0)
		elif is_zone and t_node != null:
			_arc_ring.global_position = t_node.global_position + Vector3(0, 0.15, 0)
		else:
			_arc_ring.global_position = Vector3(p1.x, 0.10, p1.z)
		_arc_ring.visible = true
		_arc_ring.set_surface_override_material(0, mat)

	if _pass_reticle != null:
		var t_node: Node3D = target_info["node"]
		if (is_mate or is_zone) and t_node != null:
			_pass_reticle.visible = true
			_pass_reticle.global_position = t_node.global_position
			if _reticle_diamond != null:
				_reticle_diamond.rotate_y(delta * 3.5)
				_reticle_diamond.set_surface_override_material(0, mat)
			if _reticle_label != null:
				_reticle_label.text = Localization.tr_key("reticle_pass") if is_mate else Localization.tr_key("reticle_alley")
				_reticle_label.modulate = Color(0.28, 1.0, 0.52) if is_mate else Color(0.30, 0.92, 1.0)
		else:
			_pass_reticle.visible = false

func _update_context_highlights() -> void:
	var match_zone := _find_matching_delivery_zone(0.65)
	var nearest_rack := _find_nearest_pickup_rack() if (match_zone == null and stack.size() < GameState.MAX_STACK_SIZE) else null
	var nearest_ground := _find_nearest_ground_dabba() if (match_zone == null and stack.size() < GameState.MAX_STACK_SIZE) else null

	for r in get_tree().get_nodes_in_group("pickup_racks"):
		if r is PickupRack:
			(r as PickupRack).set_highlighted(r == nearest_rack and nearest_ground == null)

	for db in get_tree().get_nodes_in_group("dabbas"):
		if db is DabbaBox:
			(db as DabbaBox).set_nearest_highlight(db == nearest_ground)

	for z in get_tree().get_nodes_in_group("delivery_zones"):
		if z is DeliveryZone:
			var dz := z as DeliveryZone
			dz.set_player_matches(has_code_in_stack(dz.dest_code))

	var prompt := ""
	if match_zone != null:
		prompt = "prompt_deliver"
	elif nearest_ground != null or nearest_rack != null:
		prompt = "prompt_pickup"
	elif not stack.is_empty():
		var top_d := stack[stack.size() - 1]
		if is_instance_valid(top_d):
			var info := _compute_pass_target(top_d.dest_code)
			if info["is_teammate"]:
				prompt = "prompt_pass"

	if prompt != _last_prompt:
		_last_prompt = prompt
		context_prompt_changed.emit(prompt)
