extends Node2D

const MINIBOSS_SCENE := preload("res://scenes/cave/miniboss.tscn")

@onready var player: CharacterBody2D = $Player
@onready var altar: Area2D = $Altar
@onready var exit_area: Area2D = $ExitArea
@onready var exit_visual: Polygon2D = $ExitArea/Visual
@onready var entrance_door: Polygon2D = $EntranceDoor
@onready var entrance_label: Label = $EntranceLabel
@onready var hud = $HUD
@onready var level_up_screen = $LevelUpScreen

var _miniboss_spawned := false
var _miniboss_defeated := false

func _ready() -> void:
	GameState.load_player(player)
	hud.connect_build_manager(null)
	exit_area.body_entered.connect(_on_exit_entered)
	exit_area.monitoring = false
	exit_visual.color = Color(0.4, 0.4, 0.4)
	altar.body_entered.connect(_on_altar_entered)
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)
	# Lock entrance door visually
	entrance_door.color = Color(0.5, 0.1, 0.1)
	entrance_label.text = "Locked"

func _on_altar_entered(body: Node) -> void:
	if not body.is_in_group("player") or _miniboss_spawned:
		return
	_miniboss_spawned = true
	altar.monitoring = false
	var boss := MINIBOSS_SCENE.instantiate()
	add_child(boss)
	boss.global_position = Vector2(0, -150)
	boss.defeated.connect(_on_boss_defeated)

func _on_boss_defeated() -> void:
	_miniboss_defeated = true
	GameState.relics += 1
	exit_area.monitoring = true
	exit_visual.color = Color(0.3, 1.0, 0.5)
	entrance_door.color = Color(0.3, 1.0, 0.5)
	entrance_label.text = "Exit open!"
	player.get_node("XPManager").add_xp(player.get_node("XPManager")._xp_to_next)

func _on_exit_entered(body: Node) -> void:
	if not body.is_in_group("player") or not _miniboss_defeated:
		return
	GameState.save_player(player)
	get_tree().change_scene_to_file(GameState.return_scene)

func _on_leveled_up(_level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)

func _on_player_died() -> void:
	GameState.drop_half_inventory()
	GameState.apply_hp_debuff()
	GameState.save_player(player)
	get_tree().change_scene_to_file(GameState.return_scene)
