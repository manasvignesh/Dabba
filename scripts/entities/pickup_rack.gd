extends StaticBody3D
class_name PickupRack

const SLOT_OFFSETS := [
	Vector3(-0.68, 0.96, 0.0),
	Vector3(0.0, 0.96, 0.0),
	Vector3(0.68, 0.96, 0.0),
]

var slots: Array = [null, null, null]
var _dabba_scene: PackedScene = preload("res://scenes/entities/dabba.tscn")
var _bob_phase: float = 0.0
var _is_highlighted: bool = false

@onready var rack_model: Node3D = $RackModel
@onready var highlight_ring: MeshInstance3D = $HighlightRing

var _beacon_root: Node3D
var _beacon_label: Label3D
var _beacon_arrow: MeshInstance3D

func _ready() -> void:
	_bob_phase = randf() * TAU
	if highlight_ring != null:
		highlight_ring.visible = false
	_remove_occluding_canopy()
	_build_hub_beacon()

func _remove_occluding_canopy() -> void:
	if rack_model == null:
		return
	_hide_canopy_nodes(rack_model)

func _hide_canopy_nodes(node: Node) -> void:
	var nm := node.name
	if nm.begins_with("CanopyStripe") or nm.begins_with("Pole_"):
		if node is Node3D:
			(node as Node3D).visible = false
	for ch in node.get_children():
		_hide_canopy_nodes(ch)

func _build_hub_beacon() -> void:
	_beacon_root = Node3D.new()
	_beacon_root.position = Vector3(0, 2.05, 0)
	add_child(_beacon_root)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.24
	cone.bottom_radius = 0.02
	cone.height = 0.36
	_beacon_arrow = MeshInstance3D.new()
	_beacon_arrow.mesh = cone
	_beacon_arrow.position = Vector3(0, 0.0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.12)
	mat.emission_energy_multiplier = 1.1
	_beacon_arrow.set_surface_override_material(0, mat)
	_beacon_root.add_child(_beacon_arrow)

	_beacon_label = Label3D.new()
	_beacon_label.position = Vector3(0, 0.42, 0)
	_beacon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_label.pixel_size = 0.0065
	_beacon_label.font = load("res://assets/fonts/font_display.tres")
	_beacon_label.font_size = 44
	_beacon_label.outline_size = 14
	_beacon_label.modulate = Color(1.0, 0.94, 0.45)
	_beacon_label.outline_modulate = Color(0.18, 0.08, 0.02)
	_beacon_label.text = Localization.tr_key("rack_tag")
	_beacon_root.add_child(_beacon_label)

func _process(delta: float) -> void:
	_bob_phase += delta * 3.8
	var has_boxes := not get_available_dabbas().is_empty()
	if _beacon_root != null:
		_beacon_root.visible = has_boxes
		if has_boxes:
			_beacon_root.position.y = 2.05 + sin(_bob_phase) * 0.14
			var s := 1.18 if _is_highlighted else 0.95
			_beacon_root.scale = Vector3.ONE * s
			if _beacon_arrow != null:
				_beacon_arrow.rotate_y(delta * 2.0)
	if highlight_ring != null and highlight_ring.visible:
		var rs := 1.05 + 0.08 * sin(_bob_phase * 2.0)
		highlight_ring.scale = Vector3(rs, 1.0, rs)

func has_empty_slot() -> bool:
	for s in slots:
		if s == null or not is_instance_valid(s):
			return true
	return false

func get_available_dabbas() -> Array[DabbaBox]:
	var out: Array[DabbaBox] = []
	for i in range(slots.size()):
		var d: Variant = slots[i]
		if d != null and is_instance_valid(d) and d is DabbaBox and d.state == DabbaBox.State.ON_RACK:
			out.append(d)
		elif d != null and not is_instance_valid(d):
			slots[i] = null
	return out

func spawn_dabba(code: int, is_hot: bool = false) -> DabbaBox:
	for i in range(slots.size()):
		if slots[i] == null or not is_instance_valid(slots[i]):
			var d := _dabba_scene.instantiate() as DabbaBox
			d.setup(code, is_hot)
			d.state = DabbaBox.State.ON_RACK
			d.rack_ref = self
			get_parent().add_child(d)
			d.global_position = global_transform * SLOT_OFFSETS[i]
			slots[i] = d
			return d
	return null

func take_dabba(prefer_code: int = -1) -> DabbaBox:
	var candidates := get_available_dabbas()
	if candidates.is_empty():
		return null
	var chosen: DabbaBox = candidates[0]
	if prefer_code > 0:
		for c in candidates:
			if c.dest_code == prefer_code:
				chosen = c
				break
	for i in range(slots.size()):
		if slots[i] == chosen:
			slots[i] = null
			break
	chosen.rack_ref = null
	return chosen

func set_highlighted(on: bool) -> void:
	_is_highlighted = on
	if highlight_ring != null:
		highlight_ring.visible = on
	if _beacon_label != null:
		_beacon_label.text = Localization.tr_key("rack_tag")
		_beacon_label.modulate = Color(0.45, 1.0, 0.55) if on else Color(1.0, 0.94, 0.45)
