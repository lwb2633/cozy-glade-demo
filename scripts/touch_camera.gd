class_name TouchOrbitCamera
extends Node3D

@export var distance: float = 24.0
@export var min_distance: float = 4.5
@export var max_distance: float = 40.0
@export var yaw: float = 0.72
@export var pitch: float = 0.54
@export var target_pos: Vector3 = Vector3(0.0, 1.4, 0.0)

var camera: Camera3D
var input_locked: bool = false
var _touches: Dictionary = {}
var _mouse_dragging: bool = false
var _last_pinch_dist: float = 0.0
var _transition_active: bool = false
var _trans_t: float = 0.0
var _start_yaw: float
var _start_pitch: float
var _start_dist: float
var _start_target: Vector3
var _end_yaw: float
var _end_pitch: float
var _end_dist: float
var _end_target: Vector3

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.near = 0.1
	camera.far = 220.0
	add_child(camera)
	_apply_transform(1.0)

func go_to_preset(p_target: Vector3, p_yaw: float, p_pitch: float, p_dist: float) -> void:
	_start_target = target_pos
	_start_yaw = yaw
	_start_pitch = pitch
	_start_dist = distance
	_end_target = p_target
	_end_yaw = p_yaw
	_end_pitch = p_pitch
	_end_dist = p_dist
	_trans_t = 0.0
	_transition_active = true

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				var pts := _touches.values()
				_last_pinch_dist = pts[0].distance_to(pts[1])
		else:
			_touches.erase(event.index)
			_last_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		_transition_active = false
		if _touches.size() == 1:
			yaw -= event.relative.x * 0.0065
			pitch = clampf(pitch + event.relative.y * 0.0055, 0.16, 1.38)
		elif _touches.size() == 2:
			var pts := _touches.values()
			var cur_dist: float = pts[0].distance_to(pts[1])
			if _last_pinch_dist > 0.0:
				distance = clampf(distance - (cur_dist - _last_pinch_dist) * 0.045, min_distance, max_distance)
			_last_pinch_dist = cur_dist

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			distance = clampf(distance - 1.5, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			distance = clampf(distance + 1.5, min_distance, max_distance)

	elif event is InputEventMouseMotion and _mouse_dragging:
		_transition_active = false
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.005, 0.16, 1.38)

func _process(delta: float) -> void:
	if _transition_active:
		_trans_t = minf(_trans_t + delta * 1.45, 1.0)
		var ease_t := 1.0 - pow(1.0 - _trans_t, 3.0)
		target_pos = _start_target.lerp(_end_target, ease_t)
		yaw = lerp_angle(_start_yaw, _end_yaw, ease_t)
		pitch = lerpf(_start_pitch, _end_pitch, ease_t)
		distance = lerpf(_start_dist, _end_dist, ease_t)
		if _trans_t >= 1.0:
			_transition_active = false
	_apply_transform(clampf(delta * 12.0, 0.0, 1.0))

func _apply_transform(smooth: float) -> void:
	var offset := Vector3(
		sin(yaw) * cos(pitch) * distance,
		sin(pitch) * distance,
		cos(yaw) * cos(pitch) * distance
	)
	var desired_pos := target_pos + offset
	camera.global_position = camera.global_position.lerp(desired_pos, smooth)
	camera.look_at(target_pos, Vector3.UP)
