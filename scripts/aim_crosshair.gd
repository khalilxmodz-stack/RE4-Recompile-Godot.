extends Control
class_name AimCrosshair

var _aiming: bool = false


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    queue_redraw()


func set_aiming(active: bool) -> void:
    if _aiming == active:
        return
    _aiming = active
    queue_redraw()


func _draw() -> void:
    if not _aiming:
        return

    var center := size * 0.5
    var tint := Color(0.92, 0.96, 0.94, 0.92)
    var gap := 4.0
    var length := 7.0
    draw_line(center + Vector2(-gap - length, 0.0), center + Vector2(-gap, 0.0), tint, 2.0, true)
    draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + length, 0.0), tint, 2.0, true)
    draw_line(center + Vector2(0.0, -gap - length), center + Vector2(0.0, -gap), tint, 2.0, true)
    draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + length), tint, 2.0, true)
