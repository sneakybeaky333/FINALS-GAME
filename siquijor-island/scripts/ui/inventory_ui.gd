extends CanvasLayer

const OPEN_INVENTORY_SFX := preload("res://assets/sfx/build and inventory/when you open build or inventory.mp3")

const ITEM_COLORS := {
	"wood":  Color(0.4, 0.25, 0.1),
	"rock":  Color(0.6, 0.6, 0.6),
	"herb":  Color(0.2, 0.8, 0.3),
	"chest": Color(0.85, 0.7, 0.1),
	"metal": Color(0.5, 0.6, 0.7),
}

@onready var slots_container: GridContainer = $Panel/VBox/Slots
@onready var title_label: Label = $Panel/VBox/Title

var _inventory: Node = null
var _slot_panels: Array = []

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player:
		_inventory = player.get_node("Inventory")
		_inventory.inventory_changed.connect(_refresh)
	_build_slots()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_inventory"):
		visible = !visible
		if visible:
			_play_ui_sfx(OPEN_INVENTORY_SFX)
		get_tree().paused = visible

func _play_ui_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = -8.0
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _build_slots() -> void:
	for child in slots_container.get_children():
		child.queue_free()
	_slot_panels.clear()
	var max_slots: int = _inventory.MAX_SLOTS if _inventory else 5
	slots_container.columns = min(max_slots, 5)
	for i in max_slots:
		var panel := _make_slot()
		slots_container.add_child(panel)
		_slot_panels.append(panel)
	title_label.text = "Backpack  [0/%d]" % max_slots
	_refresh()

func _make_slot() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(90, 90)
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	var color := ColorRect.new()
	color.custom_minimum_size = Vector2(60, 40)
	color.color = Color(0.2, 0.2, 0.2)
	color.name = "ColorRect"
	vbox.add_child(color)
	var name_lbl := Label.new()
	name_lbl.text = ""
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.name = "NameLabel"
	vbox.add_child(name_lbl)
	var count_lbl := Label.new()
	count_lbl.text = ""
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.name = "CountLabel"
	vbox.add_child(count_lbl)
	return panel

func _refresh() -> void:
	if not _inventory:
		return
	var max_slots: int = _inventory.MAX_SLOTS
	if _slot_panels.size() != max_slots:
		_build_slots()
		return
	var keys: Array = _inventory.items.keys()
	for i in max_slots:
		var panel: PanelContainer = _slot_panels[i]
		var vbox: VBoxContainer = panel.get_child(0) as VBoxContainer
		var color_rect: ColorRect = vbox.get_node("ColorRect")
		var name_lbl: Label = vbox.get_node("NameLabel")
		var count_lbl: Label = vbox.get_node("CountLabel")
		if i < keys.size():
			var item: String = keys[i]
			color_rect.color = ITEM_COLORS.get(item, Color(0.5, 0.5, 0.5))
			name_lbl.text = item.capitalize()
			count_lbl.text = "%d/%d" % [_inventory.get_count(item), _inventory.MAX_STACK]
		else:
			color_rect.color = Color(0.2, 0.2, 0.2)
			name_lbl.text = ""
			count_lbl.text = ""
	title_label.text = "Backpack  [%d/%d]" % [keys.size(), max_slots]
