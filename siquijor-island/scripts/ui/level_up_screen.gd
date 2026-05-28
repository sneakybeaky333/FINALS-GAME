extends CanvasLayer

const CHEST_OPENING_TEXTURE := preload("res://assets/sprites/wael/exported/treasure_chest_opening_animation.png")
const LEVEL_UP_SFX := preload("res://assets/sfx/leveling up and cave win buff and chest buff/leveling up, chest and cave buff.wav")
const CHEST_FRAME_TIME := 0.16

@onready var cards: HBoxContainer = $VBox/Cards
@onready var title: Label = $VBox/Title
@onready var chest_reward: TextureRect = $VBox/ChestReward

var _choices: Array = []
var _upgrade_manager: Node = null
var _chest_frames: Array[AtlasTexture] = []
var _chest_anim_time := 0.0
var _chest_anim_frame := 0
var _chest_anim_playing := false

func _ready() -> void:
	_chest_frames = [
		_make_chest_frame(Rect2(0, 0, 64, 64)),
		_make_chest_frame(Rect2(64, 0, 64, 64)),
	]

func show_choices(choices: Array, upgrade_mgr: Node, from_chest := false) -> void:
	if choices.size() == 0 or upgrade_mgr == null:
		return
	_choices = choices
	_upgrade_manager = upgrade_mgr
	title.text = "CHEST REWARD!" if from_chest else "LEVEL UP!"
	chest_reward.visible = from_chest
	if from_chest:
		_start_chest_animation()
	var btns := cards.get_children()
	for i in btns.size():
		var btn := btns[i] as Button
		_disconnect_card_button(btn)
		if i >= choices.size():
			btn.visible = false
			continue
		btn.visible = true
		var u: Dictionary = choices[i]
		btn.text = "[%s]\n%s\n\n%s" % [u["category"], u["name"], u["desc"]]
		btn.pressed.connect(_on_card_pressed.bind(i))
	visible = true
	get_tree().paused = true
	await get_tree().process_frame
	_play_level_up_sfx()

func _process(delta: float) -> void:
	if not _chest_anim_playing:
		return
	_chest_anim_time += delta
	if _chest_anim_time < CHEST_FRAME_TIME:
		return
	_chest_anim_time = 0.0
	_chest_anim_frame += 1
	if _chest_anim_frame >= _chest_frames.size():
		_chest_anim_frame = _chest_frames.size() - 1
		_chest_anim_playing = false
	chest_reward.texture = _chest_frames[_chest_anim_frame]

func _on_card_pressed(index: int) -> void:
	if index < 0 or index >= _choices.size():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or _upgrade_manager == null:
		visible = false
		get_tree().paused = false
		return
	_upgrade_manager.apply(_choices[index]["id"], player)
	visible = false
	chest_reward.visible = false
	_chest_anim_playing = false
	get_tree().paused = false

func _disconnect_card_button(btn: Button) -> void:
	for connection in btn.pressed.get_connections():
		var callable: Callable = connection.callable
		if callable.get_object() == self and callable.get_method() == "_on_card_pressed":
			btn.pressed.disconnect(callable)

func _start_chest_animation() -> void:
	_chest_anim_time = 0.0
	_chest_anim_frame = 0
	_chest_anim_playing = true
	chest_reward.texture = _chest_frames[_chest_anim_frame]

func _make_chest_frame(region: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = CHEST_OPENING_TEXTURE
	frame.region = region
	return frame

func _play_level_up_sfx() -> void:
	if LEVEL_UP_SFX == null or not visible:
		return
	var sfx := AudioStreamPlayer.new()
	sfx.stream = LEVEL_UP_SFX
	sfx.volume_db = -3.0
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
