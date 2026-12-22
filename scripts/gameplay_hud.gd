extends CanvasLayer
class_name GameplayHUD

var _status_label: Label
var _ammo_label: Label
var _kills_label: Label
var _player


func _ready() -> void:
	_create_hud()
	_player = get_node_or_null("../Player")
	if _player == null:
		return

	_player.health_changed.connect(_on_health_changed)
	_player.ammo_changed.connect(_on_ammo_changed)
	_player.kills_changed.connect(_on_kills_changed)
	_player.player_died.connect(_on_player_died)
	_on_health_changed(_player.health, 100)
	_on_ammo_changed(_player.magazine_ammo, _player.reserve_ammo)
	_on_kills_changed(_player.total_kills)


func _create_hud() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(210, 106)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.045, 0.78)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)

	_status_label = _make_text_label("HEALTH  100 / 100")
	_ammo_label = _make_text_label("AMMO  12 / 72")
	_kills_label = _make_text_label("ENEMIES  00")
	column.add_child(_status_label)
	column.add_child(_ammo_label)
	column.add_child(_kills_label)


func _make_text_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.91, 1))
	return label


func _on_health_changed(current: int, maximum: int) -> void:
	_status_label.text = "HEALTH  %03d / %03d" % [current, maximum]
	if current <= 25:
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.43, 0.34, 1))
	else:
		_status_label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.91, 1))


func _on_ammo_changed(magazine: int, reserve: int) -> void:
	_ammo_label.text = "AMMO  %02d / %02d" % [magazine, reserve]


func _on_kills_changed(total: int) -> void:
	_kills_label.text = "ENEMIES  %02d" % total


func _on_player_died() -> void:
	_status_label.text = "YOU DIED"
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.18, 1))
