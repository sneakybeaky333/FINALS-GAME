extends CanvasLayer

@onready var phase_label: Label = $TopCenter/PhaseLabel
@onready var clock_label: Label = $TopCenter/ClockLabel
@onready var day_label: Label = $TopCenter/DayLabel
@onready var wave_label: Label = $TopCenter/WaveLabel
@onready var hp_label: Label = $TopRight/HPLabel
@onready var relic_label: Label = $TopRight/RelicLabel
@onready var night_warning: Label = $NightWarning
@onready var build_label: Label = $BuildLabel

var _day_night_timer: Timer = null

func _process(_delta: float) -> void:
	if _day_night_timer:
		var secs := int(_day_night_timer.time_remaining)
		clock_label.text = "%d:%02d" % [int(secs / 60.0), secs % 60]
		var is_day: bool = _day_night_timer.current_phase == 0
		if is_day and secs <= 10 and secs > 0:
			night_warning.text = "NIGHT IN %d..." % secs
			night_warning.visible = true
		else:
			night_warning.visible = false
	relic_label.text = "Relics: %d/4" % GameState.relics
	_update_indicators()

func connect_day_night(timer: Timer) -> void:
	_day_night_timer = timer
	timer.phase_changed.connect(_on_phase_changed)

func connect_build_manager(mgr: Node2D) -> void:
	if mgr:
		mgr.build_mode_changed.connect(_on_build_mode_changed)

func update_hp(current: int, maximum: int) -> void:
	hp_label.text = "HP: %d/%d" % [current, maximum]

func show_level(level: int) -> void:
	phase_label.text = "LEVEL %d!" % level

func show_warning(msg: String) -> void:
	build_label.text = msg

func update_wave(wave: int) -> void:
	wave_label.text = "Wave %d" % wave if wave > 0 else ""

func update_day(day: int) -> void:
	day_label.text = "Day %d" % day

func _on_phase_changed(phase: String) -> void:
	phase_label.text = phase.to_upper()
	if phase == "day":
		wave_label.text = ""

func _on_build_mode_changed(active: bool, type_name: String, details: String = "") -> void:
	build_label.text = "[B] %s\n%s" % [type_name, details] if active else ""

# Enemy indicators
var ARROW := PackedVector2Array([Vector2(0, -10), Vector2(7, 6), Vector2(0, 2), Vector2(-7, 6)])
var _indicators: Array[Polygon2D] = []
const INDICATOR_MARGIN := 24.0

func _update_indicators() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var viewport_size := get_viewport().get_visible_rect().size
	var screen_center := viewport_size * 0.5
	var camera := get_viewport().get_camera_2d()
	while _indicators.size() < enemies.size():
		var arrow := Polygon2D.new()
		arrow.polygon = ARROW
		arrow.color = Color(1.0, 0.3, 0.2, 0.9)
		add_child(arrow)
		_indicators.append(arrow)
	for i in _indicators.size():
		_indicators[i].visible = i < enemies.size()
	if not camera:
		return
	for i in enemies.size():
		var enemy := enemies[i] as Node2D
		var screen_pos: Vector2 = _world_to_screen(enemy.global_position, camera, viewport_size)
		var bounds := Rect2(Vector2.ZERO, viewport_size).grow(-INDICATOR_MARGIN)
		var on_screen: bool = bounds.has_point(screen_pos)
		var indicator: Polygon2D = _indicators[i]
		if on_screen:
			indicator.visible = false
			continue
		indicator.visible = true
		var dir: Vector2 = (screen_pos - screen_center).normalized()
		indicator.position = _clamp_to_edge(screen_center, dir, viewport_size)
		indicator.rotation = dir.angle() + PI * 0.5

func _world_to_screen(world_pos: Vector2, camera: Camera2D, viewport_size: Vector2) -> Vector2:
	return (world_pos - camera.global_position) * camera.zoom + viewport_size * 0.5

func _clamp_to_edge(center: Vector2, dir: Vector2, viewport_size: Vector2) -> Vector2:
	var half := viewport_size * 0.5 - Vector2(INDICATOR_MARGIN, INDICATOR_MARGIN)
	var t_vals: Array[float] = []
	if dir.x != 0:
		t_vals.append(half.x / abs(dir.x))
	if dir.y != 0:
		t_vals.append(half.y / abs(dir.y))
	var t: float = t_vals.min() if t_vals.size() > 0 else 1.0
	return center + dir * t
