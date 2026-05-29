extends CanvasLayer

@onready var root: Control = $Root
@onready var overlay: ColorRect = $Root/Overlay
@onready var card: Node2D = $Root/Card
@onready var band: Polygon2D = $Root/Card/Band
@onready var slash_left: Polygon2D = $Root/Card/SlashLeft
@onready var title_label: Label = $Root/Card/TitleLabel
@onready var subtitle_label: Label = $Root/Card/SubtitleLabel
@onready var boss_art: Node2D = $Root/Card/BossArt
@onready var boss_sprite_shadow: Sprite2D = $Root/Card/BossArt/BossSpriteShadow
@onready var boss_sprite: Sprite2D = $Root/Card/BossArt/BossSprite

func _ready() -> void:
	visible = false

func play_intro(title: String, subtitle: String, accent: Color, boss_texture: Texture2D = null, boss_region := Rect2()) -> void:
	visible = true
	card.position = root.size * 0.5
	title_label.text = _boss_title(title)
	subtitle_label.text = subtitle.to_upper()
	band.color = _card_color(accent)
	slash_left.color = accent.lightened(0.5)
	_apply_boss_texture(boss_texture, boss_region)

	overlay.modulate.a = 0.0
	card.modulate.a = 0.0
	card.scale = Vector2(1.08, 1.08)
	card.position.x -= 260.0
	boss_art.scale = Vector2(2.6, 2.6)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(overlay, "modulate:a", 1.0, 0.08)
	tween.tween_property(card, "modulate:a", 1.0, 0.08)
	tween.tween_property(card, "position:x", root.size.x * 0.5, 0.16)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, 0.16)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(boss_art, "scale", Vector2(2.25, 2.25), 0.18)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished

	await get_tree().create_timer(0.78).timeout

	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(overlay, "modulate:a", 0.0, 0.12)
	tween.tween_property(card, "modulate:a", 0.0, 0.12)
	tween.tween_property(card, "position:x", root.size.x * 0.5 + 300.0, 0.14)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	visible = false

func _boss_title(title: String) -> String:
	var words := title.to_upper().split(" ", false)
	if words.size() <= 1:
		return title.to_upper()
	return " ".join(words.slice(0, words.size() - 1)) + "\n" + words[words.size() - 1]

func _card_color(accent: Color) -> Color:
	var color := accent.darkened(0.35)
	color.s = clampf(color.s + 0.15, 0.0, 1.0)
	color.v = clampf(maxf(color.v, 0.42), 0.0, 1.0)
	return color

func _apply_boss_texture(texture: Texture2D, region: Rect2) -> void:
	var art_scale := Vector2.ONE
	if texture != null:
		var texture_size := region.size if region != Rect2() else texture.get_size()
		var longest_side := maxf(texture_size.x, texture_size.y)
		if longest_side > 0.0:
			var target_size := 74.0 if longest_side <= 24.0 else 96.0
			var fit_scale := clampf(target_size / longest_side, 1.0, 5.0)
			art_scale = Vector2(fit_scale, fit_scale)
	for sprite in [boss_sprite, boss_sprite_shadow]:
		sprite.texture = texture
		sprite.region_enabled = region != Rect2()
		if sprite.region_enabled:
			sprite.region_rect = region
		sprite.scale = art_scale
		sprite.visible = texture != null
