extends Control
class_name MiniMap
## Lightweight custom-drawn corner radar showing player, pickup racks, teammates, and drop-off zones.

var bounds_x: float = 18.5
var bounds_z: float = 13.5
var map_id: String = "neighborhood"

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var has_player: bool = false
var carried_codes: Dictionary = {}

var racks: Array = []      # [{pos: Vector3, count: int}]
var zones: Array = []      # [{pos: Vector3, code: int, color: Color, active: bool}]
var teammates: Array = []  # [Vector3]
var rivals: Array = []     # [Vector3]

var _anim_time: float = 0.0
var _display_font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_display_font = load(UITheme.FONT_DISPLAY_PATH)

func update_data(
	p_bounds_x: float,
	p_bounds_z: float,
	p_map_id: String,
	p_player: Courier,
	p_racks: Array,
	p_zones: Array,
	p_teammates: Array,
	p_rivals: Array
) -> void:
	bounds_x = maxf(10.0, p_bounds_x)
	bounds_z = maxf(8.0, p_bounds_z)
	map_id = p_map_id
	racks = p_racks
	zones = p_zones
	teammates = p_teammates
	rivals = p_rivals

	carried_codes.clear()
	if p_player != null and is_instance_valid(p_player):
		has_player = true
		player_pos = p_player.global_position
		player_yaw = p_player.rotation.y
		for d in p_player.stack:
			if is_instance_valid(d):
				carried_codes[d.dest_code] = true
	else:
		has_player = false

func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	queue_redraw()

func _world_to_map(world_pos: Vector3, rect: Rect2) -> Vector2:
	var half_x := bounds_x + 3.2
	var half_z := bounds_z + 3.2
	var nx := clampf((world_pos.x + half_x) / (half_x * 2.0), 0.04, 0.96)
	var nz := clampf((world_pos.z + half_z) / (half_z * 2.0), 0.04, 0.96)
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + nz * rect.size.y)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 24.0 or h < 24.0:
		return

	var pad := 4.0
	var arena_rect := Rect2(pad, pad, w - pad * 2.0, h - pad * 2.0)

	# Subtle map backdrop & street hints
	var is_monsoon := (map_id == "monsoon_market")
	var floor_col := Color(0.14, 0.19, 0.27, 0.92) if is_monsoon else Color(0.20, 0.16, 0.12, 0.92)
	var lane_col := Color(0.24, 0.30, 0.40, 0.72) if is_monsoon else Color(0.32, 0.25, 0.18, 0.72)
	draw_rect(arena_rect, floor_col, true)
	draw_rect(arena_rect, Color(1.0, 1.0, 1.0, 0.14), false, 1.0)

	if is_monsoon:
		# Bazaar cross streets
		var center_pt := _world_to_map(Vector3(0, 0, -0.5), arena_rect)
		draw_rect(Rect2(center_pt.x - 10.0, arena_rect.position.y + 8.0, 20.0, arena_rect.size.y - 16.0), lane_col, true)
		draw_rect(Rect2(arena_rect.position.x + 10.0, center_pt.y - 9.0, arena_rect.size.x - 20.0, 18.0), lane_col, true)
	else:
		# Central courtyard plaza
		var p_tl := _world_to_map(Vector3(-6.4, 0, -8.5), arena_rect)
		var p_br := _world_to_map(Vector3(6.4, 0, 2.1), arena_rect)
		draw_rect(Rect2(p_tl, p_br - p_tl), lane_col, true)
		var chowk := _world_to_map(Vector3(0, 0, -3.2), arena_rect)
		draw_circle(chowk, 8.0, Color(0.68, 0.46, 0.18, 0.45))

	var empty_hands := carried_codes.is_empty()

	# Pickup racks
	for r_item in racks:
		var r_pos := _world_to_map(r_item["pos"], arena_rect)
		var cnt: int = int(r_item.get("count", 0))
		var r_size := 9.0 if cnt > 0 else 7.0
		if cnt > 0 and empty_hands:
			var pulse := 0.5 + 0.5 * sin(_anim_time * 5.0)
			draw_circle(r_pos, 7.5 + 3.0 * pulse, Color(1.0, 0.85, 0.24, 0.26 * (1.0 - pulse * 0.4)))
		var rect_r := Rect2(r_pos - Vector2(r_size * 0.5, r_size * 0.5), Vector2(r_size, r_size))
		var r_col := Color(0.98, 0.80, 0.22, 0.95) if cnt > 0 else Color(0.45, 0.42, 0.38, 0.65)
		draw_rect(rect_r, r_col, true)
		draw_rect(rect_r, Color(0.10, 0.06, 0.02, 0.90), false, 1.5)

	# Active drop-off zones (non-matching first, matching on top)
	for pass_idx in range(2):
		var draw_matching := (pass_idx == 1)
		for z_item in zones:
			if not bool(z_item.get("active", true)):
				continue
			var code: int = int(z_item.get("code", 1))
			var is_match := carried_codes.has(code)
			if is_match != draw_matching:
				continue
			var z_pos := _world_to_map(z_item["pos"], arena_rect)
			var col: Color = z_item.get("color", Color.WHITE)
			_draw_zone_marker(z_pos, code, col, is_match)

	# Rivals
	for r_vec in rivals:
		var rp := _world_to_map(r_vec, arena_rect)
		var pts := PackedVector2Array([
			rp + Vector2(0, -4.5),
			rp + Vector2(4.5, 0),
			rp + Vector2(0, 4.5),
			rp + Vector2(-4.5, 0),
		])
		draw_colored_polygon(pts, Color(0.88, 0.24, 0.38, 0.95))

	# Teammates
	for t_vec in teammates:
		var tp := _world_to_map(t_vec, arena_rect)
		draw_circle(tp, 4.6, Color(0.06, 0.14, 0.14, 0.95))
		draw_circle(tp, 3.4, Color(0.20, 0.88, 0.76, 0.98))

	# Player directional chevron
	if has_player:
		var pp := _world_to_map(player_pos, arena_rect)
		var ang := -player_yaw
		var fwd := Vector2(sin(ang), -cos(ang))
		var right := Vector2(-fwd.y, fwd.x)
		var tip := pp + fwd * 8.0
		var wing_l := pp - fwd * 5.0 - right * 5.6
		var notch := pp - fwd * 2.2
		var wing_r := pp - fwd * 5.0 + right * 5.6
		var poly := PackedVector2Array([tip, wing_r, notch, wing_l])
		var outline := PackedVector2Array([
			pp + fwd * 9.8,
			pp - fwd * 6.3 + right * 7.2,
			pp - fwd * 3.0,
			pp - fwd * 6.3 - right * 7.2,
		])
		draw_colored_polygon(outline, Color(0.06, 0.04, 0.02, 0.95))
		draw_colored_polygon(poly, Color(1.0, 0.92, 0.30, 1.0))

func _draw_zone_marker(pos: Vector2, code: int, col: Color, is_match: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 6.0)
	var base_r := 11.2 if is_match else 8.8
	if is_match:
		var ring_r := base_r + 3.0 + 4.5 * pulse
		draw_arc(pos, ring_r, 0.0, TAU, 24, Color(1.0, 0.96, 0.52, 0.88 - 0.55 * pulse), 2.2, true)
		draw_circle(pos, base_r + 2.4, Color(1.0, 0.96, 0.65, 0.32))

	var fill := col.lightened(0.15) if is_match else col
	var border_col := Color(1.0, 0.98, 0.72, 1.0) if is_match else Color(0.08, 0.06, 0.04, 0.95)
	var border_w := 2.0 if is_match else 1.4

	match code:
		1:
			# Circle
			draw_circle(pos, base_r + border_w, border_col)
			draw_circle(pos, base_r, fill)
		2:
			# Triangle
			var outer := _triangle_pts(pos, base_r + border_w + 1.5)
			var inner := _triangle_pts(pos, base_r + 1.2)
			draw_colored_polygon(outer, border_col)
			draw_colored_polygon(inner, fill)
		3:
			# Square
			var hs_o := base_r * 0.92 + border_w
			var hs_i := base_r * 0.92
			draw_rect(Rect2(pos - Vector2(hs_o, hs_o), Vector2(hs_o * 2.0, hs_o * 2.0)), border_col, true)
			draw_rect(Rect2(pos - Vector2(hs_i, hs_i), Vector2(hs_i * 2.0, hs_i * 2.0)), fill, true)
		4:
			# 5-point Star
			var outer_s := _star_pts(pos, (base_r + border_w) * 1.25, (base_r + border_w) * 0.55)
			var inner_s := _star_pts(pos, base_r * 1.22, base_r * 0.52)
			draw_colored_polygon(outer_s, border_col)
			draw_colored_polygon(inner_s, fill)

	# Number centered
	if _display_font != null:
		var num_str := str(code)
		var fsize := 13 if is_match else 11
		var str_sz := _display_font.get_string_size(num_str, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var baseline_pos := Vector2(pos.x - str_sz.x * 0.5, pos.y + str_sz.y * 0.30)
		draw_string_outline(_display_font, baseline_pos, num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0.06, 0.04, 0.02, 0.96))
		draw_string(_display_font, baseline_pos, num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)

func _triangle_pts(center: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0.0, -r * 1.05),
		center + Vector2(r * 0.95, r * 0.80),
		center + Vector2(-r * 0.95, r * 0.80),
	])

func _star_pts(center: Vector2, outer_r: float, inner_r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI * 0.5 + float(i) * (PI / 5.0)
		var rad := outer_r if (i % 2 == 0) else inner_r
		pts.append(center + Vector2(cos(a), sin(a)) * rad)
	return pts
