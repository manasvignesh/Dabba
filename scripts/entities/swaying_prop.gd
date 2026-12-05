extends Node3D
class_name SwayingProp
## Gentle ambient wind sway for hanging bunting, laundry lines, and foliage.

@export var sway_speed: float = 1.8
@export var sway_angle_x: float = 0.06
@export var sway_angle_z: float = 0.025
@export var bob_amplitude: float = 0.0

var _phase: float = 0.0
var _base_rot: Vector3
var _base_y: float

func _ready() -> void:
	_phase = randf() * TAU
	_base_rot = rotation
	_base_y = position.y

func _process(delta: float) -> void:
	_phase += delta * sway_speed
	rotation.x = _base_rot.x + sin(_phase) * sway_angle_x
	rotation.z = _base_rot.z + cos(_phase * 0.77) * sway_angle_z
	if bob_amplitude > 0.0:
		position.y = _base_y + sin(_phase * 1.3) * bob_amplitude
