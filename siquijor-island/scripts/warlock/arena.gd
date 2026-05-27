extends Node2D

const WARLOCK_P2 := preload("res://scenes/warlock/warlock_p2.tscn")

@onready var player: CharacterBody2D = $Player
@onready var hud = $HUD
@onready var level_up_screen = $LevelUpScreen
@onready var victory_screen = $VictoryScreen

func _ready() -> void:
	GameState.load_player(player)
	hud.connect_build_manager(null)
	var xp_mgr := player.get_node("XPManager")
	xp_mgr.leveled_up.connect(_on_leveled_up)
	await get_tree().create_timer(1.0).timeout
	_spawn_warlock()

func _spawn_warlock() -> void:
	var boss := WARLOCK_P2.instantiate()
	add_child(boss)
	boss.global_position = Vector2(0, -120)
	boss.defeated.connect(_on_warlock_defeated)

func _on_warlock_defeated() -> void:
	GameState.save_player(player)
	victory_screen.show_victory()

func _on_leveled_up(_level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)
