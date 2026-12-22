extends Control
class_name MobileTouchControls

signal move_vector_changed(value: Vector2)
signal look_delta(value: Vector2)
signal action_changed(action: StringName, pressed: bool)

@export var force_show: bool = false

var _move_pointer: int = -1
var _look_pointer: int = -1
var _move_vector: Vector2 = Vector2.ZERO
var _action_pointers: Dictionary = {}
var _pressed_actions: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = force_show or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_started(event.index, event.position)
		else:
			_touch_ended(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_touch_dragged(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()


func _touch_started(pointer_id: int, position: Vector2) -> void:
	var action := _button_at(position)
	if action != &"":
		var count := int(_pressed_actions.get(action, 0)) + 1
		_pressed_actions[action] = count
		_action_pointers[pointer_id] = action
		if count == 1:
			action_changed.emit(action, true)
		queue_redraw()
		return

	if _move_pointer == -1 and _inside_move_zone(position):
		_move_pointer = pointer_id
		_update_move_vector(position)
		return

	if _look_pointer == -1 and position.x > get_viewport_rect().size.x * 0.38:
		_look_pointer = pointer_id


func _touch_dragged(pointer_id: int, position: Vector2, relative: Vector2) -> void:
	if pointer_id == _move_pointer:
		_update_move_vector(position)
	elif pointer_id == _look_pointer:
		if not relative.is_zero_approx():
			look_delta.emit(relative)


func _touch_ended(pointer_id: int) -> void:
	if _action_pointers.has(pointer_id):
		var action: StringName = _action_pointers[pointer_id]
		_action_pointers.erase(pointer_id)
		var count := int(_pressed_actions.get(action, 1)) - 1
		if count <= 0:
			_pressed_actions.erase(action)
			action_changed.emit(action, false)
		else:
			_pressed_actions[action] = count
		queue_redraw()

	if pointer_id == _move_pointer:
		_move_pointer = -1
		_move_vector = Vector2.ZERO
		move_vector_changed.emit(Vector2.ZERO)
		queue_redraw()

	if pointer_id == _look_pointer:
		_look_pointer = -1


func _inside_move_zone(position: Vector2) -> bool:
	var screen_size := get_viewport_rect().size
	return position.x < screen_size.x * 0.42 and position.y > screen_size.y * 0.42


func _update_move_vector(position: Vector2) -> void:
	var offset := position - _joystick_center()
	_move_vector = (offset / _joystick_radius()).limit_length(1.0)
	move_vector_changed.emit(_move_vector)
	queue_redraw()


func _joystick_radius() -> float:
	return clampf(min(get_viewport_rect().size.x, get_viewport_rect().size.y) * 0.18, 52.0, 86.0)


func _joystick_center() -> Vector2:
	var screen_size := get_viewport_rect().size
	var radius := _joystick_radius()
	return Vector2(radius + screen_size.x * 0.055, screen_size.y - radius - 20.0)


func _button_radius() -> float:
	return clampf(min(get_viewport_rect().size.x, get_viewport_rect().size.y) * 0.09, 30.0, 48.0)


func _button_layout() -> Array[Dictionary]:
	var screen_size := get_viewport_rect().size
	var radius := _button_radius()
	var right := screen_size.x - radius - 18.0
	var bottom := screen_size.y - radius - 18.0
	var left := right - radius * 2.2
	return [
		{"action": &"fire", "label": "FIRE", "center": Vector2(right, bottom), "radius": radius},
		{"action": &"aim", "label": "AIM", "center": Vector2(left, bottom), "radius": radius},
		{"action": &"reload", "label": "RELOAD", "center": Vector2(right, bottom - radius * 2.2), "radius": radius},
		{"action": &"knife", "label": "KNIFE", "center": Vector2(left, bottom - radius * 2.2), "radius": radius},
		{"action": &"interact", "label": "USE", "center": Vector2(right - radius * 1.1, bottom - radius * 4.35), "radius": radius}
	]


func _button_at(position: Vector2) -> StringName:
	for button in _button_layout():
		var center: Vector2 = button["center"]
		var radius: float = button["radius"]
		if position.distance_to(center) <= radius * 1.18:
			return button["action"]
	return &""


func _draw() -> void:
	if not visible:
		return

	var screen_size := get_viewport_rect().size
	var joystick_center := _joystick_center()
	var joystick_radius := _joystick_radius()
	draw_circle(joystick_center, joystick_radius, Color(0.025, 0.045, 0.065, 0.48))
	draw_arc(joystick_center, joystick_radius, 0.0, TAU, 48, Color(0.72, 0.82, 0.88, 0.55), 2.5, true)
	draw_circle(
		joystick_center + _move_vector * joystick_radius * 0.58,
		joystick_radius * 0.34,
		Color(0.42, 0.61, 0.68, 0.82)
	)

	for button in _button_layout():
		var action: StringName = button["action"]
		var center: Vector2 = button["center"]
		var radius: float = button["radius"]
		var is_pressed := _pressed_actions.has(action)
		var fill := Color(0.06, 0.095, 0.12, 0.72)
		if is_pressed:
			fill = Color(0.13, 0.42, 0.34, 0.92)
		draw_circle(center, radius, fill)
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.78, 0.86, 0.9, 0.72), 2.0, true)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(center.x - radius, center.y + 5.0),
			String(button["label"]),
			HORIZONTAL_ALIGNMENT_CENTER,
			radius * 2.0,
			12,
			Color(0.96, 0.98, 1.0, 0.95)
		)

	var crosshair := screen_size * 0.5
	var crosshair_color := Color(0.9, 0.94, 0.95, 0.72)
	draw_line(crosshair + Vector2(-9, 0), crosshair + Vector2(-3, 0), crosshair_color, 2.0)
	draw_line(crosshair + Vector2(3, 0), crosshair + Vector2(9, 0), crosshair_color, 2.0)
	draw_line(crosshair + Vector2(0, -9), crosshair + Vector2(0, -3), crosshair_color, 2.0)
	draw_line(crosshair + Vector2(0, 3), crosshair + Vector2(0, 9), crosshair_color, 2.0)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(screen_size.x * 0.52, 30.0),
		"DRAG TO LOOK",
		HORIZONTAL_ALIGNMENT_LEFT,
		180.0,
		13,
		Color(0.9, 0.94, 0.97, 0.48)
	)
