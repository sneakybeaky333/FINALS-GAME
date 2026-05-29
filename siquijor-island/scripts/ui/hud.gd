extends CanvasLayer

@onready var phase_label: Label = $Root/TimePanel/PhaseLabel
@onready var clock_label: Label = $Root/TimePanel/ClockLabel
@onready var day_label: Label = $Root/TimePanel/DayLabel
@onready var wave_label: Label = $Root/TimePanel/WaveLabel
@onready var hp_label: Label = $Root/StatusPanel/HPLabel
@onready var hp_bar_fill: ColorRect = $Root/StatusPanel/HPBarBG/HPBarFill
@onready var objective_panel: Panel = $Root/ObjectivePanel
@onready var objective_label: Label = $Root/ObjectivePanel/ObjectiveLabel
@onready var night_warning: Label = $Root/NightWarning
@onready var build_label: Label = $Root/BuildLabel
@onready var ammo_label: Label = $Root/StatusPanel/AmmoLabel
@onready var boss_hp_bar: Control = $Root/BossHPBar
@onready var boss_fill: Panel = $Root/BossHPBar/Fill
@onready var boss_name_label: Label = $Root/BossHPBar/NameLabel

var _boss_max_hp := 1
var _boss_fill_max_width := 0.0

var _day_night_timer: Timer = null
var _hp_current := 100
var _hp_maximum := 100
var _objective_home := Vector2.ZERO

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
	objective_label.text = _get_objective_text()
	_update_indicators()

func _ready() -> void:
	add_to_group("hud")
	_objective_home = objective_panel.position
	update_hp(_hp_current, _hp_maximum)
	update_ammo(7, 7, false)
	boss_hp_bar.visible = false
	_boss_fill_max_width = boss_fill.get_parent().size.x - 8.0

func connect_day_night(timer: Timer) -> void:
	_day_night_timer = timer
	timer.phase_changed.connect(_on_phase_changed)

func connect_build_manager(mgr: Node2D) -> void:
	if mgr:
		mgr.build_mode_changed.connect(_on_build_mode_changed)

func update_hp(current: int, maximum: int) -> void:
	_hp_current = current
	_hp_maximum = maximum
	hp_label.text = "HP %d/%d" % [current, maximum]
	if hp_bar_fill == null:
		return
	var pct := clampf(float(current) / float(maximum), 0.0, 1.0) if maximum > 0 else 0.0
	hp_bar_fill.size.x = 240.0 * pct
	hp_bar_fill.color = Color(0.18, 0.82, 0.28, 1.0) if pct > 0.55 else Color(0.95, 0.72, 0.14, 1.0) if pct > 0.25 else Color(0.9, 0.08, 0.08, 1.0)

func show_level(level: int) -> void:
	phase_label.text = "LEVEL %d!" % level

func show_warning(msg: String) -> void:
	build_label.text = msg

func show_dramatic_popup(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(1.0, 0.08, 0.08, 1.0))
	label.add_theme_font_size_override("font_size", 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	var viewport_size := get_viewport().get_visible_rect().size
	label.size = Vector2(viewport_size.x * 0.72, 90)
	label.position = Vector2((viewport_size.x - label.size.x) * 0.5, (viewport_size.y - label.size.y) * 0.5)
	label.pivot_offset = label.size * 0.5
	label.modulate.a = 0.0
	label.scale = Vector2(0.4, 0.4)
	add_child(label)
	# Pop in
	var pop := create_tween()
	pop.set_parallel(true)
	pop.tween_property(label, "modulate:a", 1.0, 0.22)
	pop.tween_property(label, "scale", Vector2.ONE, 0.35)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await pop.finished
	# Shake while visible
	_shake_popup(label, 2.2, 5.0)
	# Hold then fade out
	await get_tree().create_timer(2.5).timeout
	var fade := create_tween()
	fade.tween_property(label, "modulate:a", 0.0, 0.5)
	await fade.finished
	if is_instance_valid(label):
		label.queue_free()

func _shake_popup(label: Label, duration: float, strength: float) -> void:
	var base_pos := label.position
	var elapsed := 0.0
	while elapsed < duration and is_instance_valid(label):
		var fade := 1.0 - elapsed / duration
		label.position = base_pos + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * fade
		await get_tree().process_frame
		elapsed += get_process_delta_time()

func show_boss_hp(boss_name: String, current_hp: int, max_hp: int) -> void:
	_boss_max_hp = max(1, max_hp)
	boss_name_label.text = "%s   %d / %d" % [boss_name, current_hp, max_hp]
	var pct := float(current_hp) / float(_boss_max_hp)
	var bar_width: float = (boss_fill.get_parent().size.x - 8.0) * pct
	boss_fill.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	boss_fill.offset_left = 4.0
	boss_fill.offset_top = 4.0
	boss_fill.offset_right = 4.0 + maxf(0.0, bar_width)
	boss_fill.offset_bottom = -4.0
	boss_hp_bar.visible = true

func hide_boss_hp() -> void:
	boss_hp_bar.visible = false

func update_ammo(current: int, maximum: int, reloading: bool) -> void:
	if ammo_label == null:
		return
	if reloading:
		ammo_label.text = "RELOADING..."
		ammo_label.add_theme_color_override("font_color", Color(1, 0.5, 0.2, 1))
	else:
		ammo_label.text = "AMMO %d/%d" % [current, maximum]
		var col := Color(0.9, 0.2, 0.2, 1) if current == 0 else Color(1, 0.9, 0.4, 1)
		ammo_label.add_theme_color_override("font_color", col)

func update_wave(wave: int) -> void:
	wave_label.text = "Wave %d" % wave if wave > 0 else ""

func update_day(day: int) -> void:
	day_label.text = "Day %d" % day

func play_objective_intro() -> void:
	if objective_panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_size := objective_panel.size
	var final_position := _objective_home
	objective_panel.visible = true
	objective_panel.modulate.a = 0.0
	objective_panel.scale = Vector2(1.15, 1.15)
	objective_panel.position = (viewport_size - panel_size * objective_panel.scale) * 0.5
	var tween := create_tween()
	tween.tween_property(objective_panel, "modulate:a", 1.0, 0.35)
	tween.tween_interval(1.2)
	tween.set_parallel(true)
	tween.tween_property(objective_panel, "position", final_position, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(objective_panel, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(objective_panel):
			objective_panel.modulate.a = 1.0
			objective_panel.visible = true
	)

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

func _get_objective_text() -> String:
	match GameState.quest_step:
		0:
			var wood := 0
			var rock := 0
			var world := get_tree().get_first_node_in_group("world_root")
			if world:
				var p := world.get_node_or_null("Player") if world.get_node_or_null("Player") else get_tree().get_first_node_in_group("player")
				if p:
					var inv := p.get_node_or_null("Inventory")
					if inv:
						wood = inv.get_count("wood")
						rock = inv.get_count("rock")
			return "GATHER RESOURCES\nWood %d/5  Rock %d/3" % [mini(wood, 5), mini(rock, 3)]
		1:
			var world := get_tree().get_first_node_in_group("world_root")
			var fences := 0
			var spikes := 0
			if world:
				var bm := world.get_node_or_null("BuildingManager")
				if bm and bm.has_method("base_build_status"):
					var s: Dictionary = bm.base_build_status()
					fences = s["fences"]
					spikes = s["spikes"]
			return "BUILD YOUR BASE\nFences %d/12  Spikes %d/2" % [mini(fences, 12), mini(spikes, 2)]
		2:
			return "SURVIVE THE NIGHT\nWait for daybreak..."
		3:
			return "COLLECT RELICS %d/4" % GameState.relics
	return ""

func _clamp_to_edge(center: Vector2, dir: Vector2, viewport_size: Vector2) -> Vector2:
	var half := viewport_size * 0.5 - Vector2(INDICATOR_MARGIN, INDICATOR_MARGIN)
	var t_vals: Array[float] = []
	if dir.x != 0:
		t_vals.append(half.x / abs(dir.x))
	if dir.y != 0:
		t_vals.append(half.y / abs(dir.y))
	var t: float = t_vals.min() if t_vals.size() > 0 else 1.0
	return center + dir * t
