extends Node
class_name BotBrain
## Smart AI Courier brain for teammates and rival bots.

var _courier: Courier
var _think_timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var _action_mode: String = "seek_dabba"
var _desired_carry_count: int = 2
var _pass_cooldown: float = 0.0
var _stuck_timer: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _strafe_sign: float = 1.0

func _ready() -> void:
	_courier = get_parent() as Courier
	_desired_carry_count = randi_range(2, 3)
	_think_timer = randf_range(0.05, 0.25)
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0
	if _courier != null:
		_last_pos = _courier.global_position

func _physics_process(delta: float) -> void:
	if _courier == null or _courier.is_player:
		return
	if _pass_cooldown > 0.0:
		_pass_cooldown = maxf(0.0, _pass_cooldown - delta)

	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.18
		_decide_goal()

	# Check stuck recovery
	var moved := _courier.global_position.distance_to(_last_pos)
	_last_pos = _courier.global_position
	if moved < 0.03 and _courier.bot_move_vec.length() > 0.2:
		_stuck_timer += delta
		if _stuck_timer > 0.50:
			_strafe_sign = -_strafe_sign
			_courier.trigger_jump()
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0

	var to_target := _target_pos - _courier.global_position
	var flat := Vector2(to_target.x, to_target.z)
	var dist := flat.length()

	if dist > 0.55:
		var dir := flat.normalized()
		var avoid := _compute_separation()
		var steer := (dir + avoid * 0.65)
		if _stuck_timer > 0.22:
			steer += Vector2(-dir.y, dir.x) * _strafe_sign * 0.65
		if steer.length() > 0.01:
			steer = steer.normalized()
		if _courier.stability < 45.0:
			steer *= 0.68
		_courier.bot_move_vec = steer
	else:
		_courier.bot_move_vec = Vector2.ZERO

	# Context actions when close
	if _action_mode == "deliver" and dist < 2.6:
		_courier.trigger_interact()
		_think_timer = 0.05
	elif _action_mode == "seek_dabba" and dist < 2.75:
		_courier.trigger_interact()
		_think_timer = 0.05

	# Teammate passing opportunity (avoid passing immediately back to player if player just passed)
	if _pass_cooldown <= 0.0 and not _courier.stack.is_empty():
		var top_d: DabbaBox = _courier.stack[_courier.stack.size() - 1]
		if is_instance_valid(top_d):
			var info := _courier._compute_pass_target(top_d.dest_code)
			if info["is_teammate"]:
				var mate: Courier = info["node"] as Courier
				var zone := _find_zone(top_d.dest_code)
				if mate != null and zone != null:
					var my_d := _courier.global_position.distance_to(zone.global_position)
					var mate_d := mate.global_position.distance_to(zone.global_position)
					var mate_dist := _courier.global_position.distance_to(mate.global_position)
					if mate_d + 4.5 < my_d and mate_dist > 3.5 and mate_dist < 14.5:
						_courier.trigger_pass()
						_pass_cooldown = 2.8

func _decide_goal() -> void:
	# 1. Sprint to catch any incoming airborne friendly dabba!
	for node in get_tree().get_nodes_in_group("dabbas"):
		if node is DabbaBox:
			var db := node as DabbaBox
			if db.state == DabbaBox.State.AIRBORNE and db.intended_target == _courier:
				_action_mode = "intercept"
				_target_pos = db.get_air_end()
				return

	# 2. If holding a passed box (pass_chain > 0) or >= desired count, prioritize delivering!
	var has_passed := false
	for d in _courier.stack:
		if is_instance_valid(d) and d.pass_chain > 0:
			has_passed = true
			break

	if has_passed or _courier.stack.size() >= _desired_carry_count:
		var z := _best_delivery_zone_for_stack()
		if z != null:
			_action_mode = "deliver"
			_target_pos = z.global_position
			return

	# 3. Look for nearby ground dabbas
	var best_ground: DabbaBox = null
	var best_g_dist := 16.0
	for node in get_tree().get_nodes_in_group("dabbas"):
		if node is DabbaBox:
			var db := node as DabbaBox
			if db.state == DabbaBox.State.ON_GROUND and db.pickup_cooldown <= 0.0:
				var d := _courier.global_position.distance_to(db.global_position)
				if d < best_g_dist:
					best_g_dist = d
					best_ground = db

	if best_ground != null and _courier.stack.size() < GameState.MAX_STACK_SIZE:
		_action_mode = "seek_dabba"
		_target_pos = best_ground.global_position
		return

	# 4. Look for nearest PickupRack with available dabbas
	if _courier.stack.size() < GameState.MAX_STACK_SIZE:
		var best_rack: PickupRack = null
		var best_r_dist := 999.0
		for node in get_tree().get_nodes_in_group("pickup_racks"):
			if node is PickupRack:
				var r := node as PickupRack
				if not r.get_available_dabbas().is_empty():
					var d := _courier.global_position.distance_to(r.global_position)
					if d < best_r_dist:
						best_r_dist = d
						best_rack = r
		if best_rack != null:
			_action_mode = "seek_dabba"
			_target_pos = best_rack.global_position
			return

	# 5. Otherwise deliver whatever we hold
	if not _courier.stack.is_empty():
		var z2 := _best_delivery_zone_for_stack()
		if z2 != null:
			_action_mode = "deliver"
			_target_pos = z2.global_position
			return

	_action_mode = "patrol"
	_target_pos = Vector3(randf_range(-4.5, 4.5), 0.0, randf_range(-4.0, 2.0))

func _best_delivery_zone_for_stack() -> DeliveryZone:
	var best_z: DeliveryZone = null
	var best_d := 999.0
	for d in _courier.stack:
		if is_instance_valid(d):
			var z := _find_zone(d.dest_code)
			if z != null:
				var dist := _courier.global_position.distance_to(z.global_position)
				if dist < best_d:
					best_d = dist
					best_z = z
	return best_z

func _find_zone(code: int) -> DeliveryZone:
	for node in get_tree().get_nodes_in_group("delivery_zones"):
		if node is DeliveryZone:
			var dz := node as DeliveryZone
			if dz.is_active and dz.dest_code == code:
				return dz
	return null

func _compute_separation() -> Vector2:
	var push := Vector2.ZERO
	for c in get_tree().get_nodes_in_group("couriers"):
		if c is Courier and c != _courier:
			var other := c as Courier
			var diff: Vector3 = _courier.global_position - other.global_position
			var f := Vector2(diff.x, diff.z)
			var d := f.length()
			if d > 0.01 and d < 1.5:
				push += f.normalized() * ((1.5 - d) / 1.5)
	return push
