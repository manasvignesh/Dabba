extends Control
class_name VirtualJoystick
## Touch & mouse friendly virtual thumbstick for mobile and desktop testing.

signal vector_changed(vec: Vector2)

@export var max_radius: float = 48.0
@export var deadzone: float = 0.12

var _dragging := false
var _touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _output: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _touch_index == -1:
			_touch_index = st.index
			_dragging = true
			_update_knob(st.position)
			accept_event()
		elif not st.pressed and st.index == _touch_index:
			_reset_knob()
			accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch_index:
			_update_knob(sd.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_update_knob(mb.position)
				accept_event()
			elif _dragging:
				_reset_knob()
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_update_knob(mm.position)
		accept_event()

func _update_knob(local_pos: Vector2) -> void:
	var center := size * 0.5
	var delta := local_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob_offset = delta
	var raw := delta / max_radius
	if raw.length() < deadzone:
		_output = Vector2.ZERO
	else:
		_output = raw
	vector_changed.emit(_output)
	queue_redraw()

func _reset_knob() -> void:
	_dragging = false
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	_output = Vector2.ZERO
	vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	# Outer base ring
	draw_circle(center, max_radius + 10.0, Color(0.10, 0.08, 0.06, 0.45))
	draw_arc(center, max_radius + 10.0, 0.0, TAU, 36, Color(1.0, 0.84, 0.45, 0.65), 2.5, true)
	# Subtle directional ticks
	for a in [0.0, PI * 0.5, PI, PI * 1.5]:
		var p1 := center + Vector2(cos(a), sin(a)) * (max_radius - 6.0)
		var p2 := center + Vector2(cos(a), sin(a)) * (max_radius + 4.0)
		draw_line(p1, p2, Color(1, 1, 1, 0.35), 2.0)
	# Knob
	var knob_pos := center + _knob_offset
	draw_circle(knob_pos, 24.0, Color(0.95, 0.50, 0.14, 0.88))
	draw_arc(knob_pos, 24.0, 0.0, TAU, 28, Color(1.0, 0.95, 0.78, 0.95), 2.5, true)
