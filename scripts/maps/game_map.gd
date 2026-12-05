extends Node3D
class_name GameMap
## Shared base class for playable DABBA neighborhood/market maps.

@export var bounds_x: float = 18.5
@export var bounds_z: float = 13.5
@export var default_puddles_on: bool = false

@onready var puddles_group: Node3D = get_node_or_null("Puddles") as Node3D

var _puddle_meshes: Array[MeshInstance3D] = []
var _puddle_time: float = 0.0

func _ready() -> void:
	set_puddles_enabled(default_puddles_on)
	if puddles_group != null:
		for ch in puddles_group.get_children():
			for sub in ch.get_children():
				if sub is MeshInstance3D:
					_puddle_meshes.append(sub as MeshInstance3D)

func _process(delta: float) -> void:
	if puddles_group != null and puddles_group.visible and not _puddle_meshes.is_empty():
		_puddle_time += delta * 2.8
		for i in range(_puddle_meshes.size()):
			var m := _puddle_meshes[i]
			if is_instance_valid(m):
				var s := 1.0 + 0.03 * sin(_puddle_time + float(i) * 1.4)
				m.scale = Vector3(s, 1.0, s)

func set_puddles_enabled(enabled: bool) -> void:
	var active := enabled or default_puddles_on
	if puddles_group == null:
		return
	puddles_group.visible = active
	for child in puddles_group.get_children():
		if child is Area3D:
			(child as Area3D).monitoring = active

func _on_puddle_body_entered(body: Node3D) -> void:
	if body is Courier:
		(body as Courier).in_puddle_count += 1

func _on_puddle_body_exited(body: Node3D) -> void:
	if body is Courier:
		var c := body as Courier
		c.in_puddle_count = maxi(0, c.in_puddle_count - 1)

func spawn_floating_popup(world_pos: Vector3, text: String, col: Color = Color(1.0, 0.92, 0.30)) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.pixel_size = 0.0082
	lbl.font = load("res://assets/fonts/font_display.tres")
	lbl.font_size = 52
	lbl.outline_size = 16
	lbl.modulate = col
	lbl.outline_modulate = Color(0.08, 0.04, 0.02, 0.95)
	lbl.render_priority = 10
	add_child(lbl)
	lbl.global_position = world_pos
	lbl.scale = Vector3.ONE * 0.4

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position", world_pos + Vector3(0.0, 2.2, 0.0), 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector3.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(lbl, "scale", Vector3.ONE, 0.12)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.38).set_delay(0.55)
	tw.chain().tween_callback(lbl.queue_free)
