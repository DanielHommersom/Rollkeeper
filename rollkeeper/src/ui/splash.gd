class_name Splash
extends CanvasLayer
## The two splashes at launch, over the app that is already built, in the order of the other
## Digital Diamonds apps:
## 1. Digital Diamonds: blue glow, the logo springs in, two shimmer pulses with a sweep of light, fade out.
## 2. Rollkeeper: the dice of the icon land on the felt, the name pulses in on the beat.
## Starts on COLOR, the colour of the iOS launch screen and of Godot's boot screen, so the hand-over
## cannot be seen. A tap skips the current splash.

signal finished

enum Stage { STUDIO, GAME, LEAVING }

const COLOR := Color("14151a")
const FELT := preload("res://assets/splash/felt.gdshader")
const FELT_TEXTURE := preload("res://assets/textures/felt.png")
const D20 := preload("res://assets/splash/d20.png")
const D6 := preload("res://assets/splash/d6.png")
## Size of a picture and where the die lies, as a part of the icon.
const D20_PLACE := [1.0, Vector2(-0.08, -0.07)]
const D6_PLACE := [0.7656, Vector2(0.195, 0.184)]

var stage := Stage.STUDIO
var _root := Control.new()
var _shade := ColorRect.new() ## The launch colour; fades out to show the felt.
var _skip := false
var _calm := false ## Reduce Motion: only fades.


func _ready() -> void:
	layer = 90
	_calm = DisplayServer.accessibility_should_reduce_animation() == 1
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_input)
	add_child(_root)
	var felt := ColorRect.new()
	felt.set_anchors_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	felt.material = ShaderMaterial.new()
	felt.material.shader = FELT
	felt.material.set_shader_parameter("grain", FELT_TEXTURE)
	felt.material.set_shader_parameter("area", get_viewport().get_visible_rect().size)
	_root.add_child(felt)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.color = COLOR
	_root.add_child(_shade)
	_run()


func skip() -> void:
	_skip = true


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()


func _run() -> void:
	# The first frames take long: the table is being prepared behind the launch colour.
	for i in 3:
		await get_tree().process_frame
	await _studio()
	_skip = false
	stage = Stage.GAME
	await _game()
	stage = Stage.LEAVING
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, 0.35)
	await out.finished
	finished.emit()
	queue_free()


## Waits, but not after a tap.
func _hold(seconds: float) -> void:
	while seconds > 0.0 and not _skip:
		await get_tree().process_frame
		seconds -= minf(get_process_delta_time(), 0.1)


# --- 1. Digital Diamonds -----------------------------------------------------

func _studio() -> void:
	var area := _root.size
	var glow := Glow.new()
	glow.size = Vector2.ONE * minf(area.x, area.y)
	glow.position = (area - glow.size) * 0.5
	glow.modulate.a = 0.0
	_root.add_child(glow)
	var logo := StudioLogo.new()
	var width := minf(area.x * 0.82, 620.0)
	logo.size = Vector2(width, width / StudioLogo.aspect())
	logo.position = (area - logo.size) * 0.5
	logo.pivot_offset = logo.size * 0.5
	logo.modulate.a = 0.0
	logo.scale = Vector2.ONE * (1.0 if _calm else 0.85)
	_root.add_child(logo)

	var tween := create_tween().set_parallel()
	tween.tween_property(glow, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(logo, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _hold(0.7)
	var pulse: Tween
	if not _skip:
		pulse = create_tween()
		for i in 2:
			pulse.tween_property(logo, "modulate:a", 0.75, 0.38).set_trans(Tween.TRANS_SINE)
			pulse.tween_property(logo, "modulate:a", 1.0, 0.38).set_trans(Tween.TRANS_SINE)
		if not _calm:
			create_tween().tween_property(logo, "shine", 1.0, 1.2).from(0.0).set_trans(Tween.TRANS_SINE)
		await _hold(1.52 + 0.6)
	# After a tap these may still be busy with the same values.
	tween.kill()
	if pulse:
		pulse.kill()
	var out := create_tween().set_parallel()
	out.tween_property(logo, "modulate:a", 0.0, 0.25 if _skip else 0.48).set_ease(Tween.EASE_IN)
	out.tween_property(glow, "modulate:a", 0.0, 0.25 if _skip else 0.48).set_ease(Tween.EASE_IN)
	await out.finished
	logo.queue_free()
	glow.queue_free()


# --- 2. Rollkeeper -----------------------------------------------------------

func _game() -> void:
	var area := _root.size
	create_tween().tween_property(_shade, "color:a", 0.0, 0.35)
	var unit := minf(area.x * 0.82, 430.0)
	var dice := Control.new()
	dice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice.position = Vector2(area.x * 0.5, area.y * 0.42)
	_root.add_child(dice)
	var ivory := _die(dice, D6, D6_PLACE, unit)
	var gold := _die(dice, D20, D20_PLACE, unit)

	var title := UI.label(ProjectSettings.get_setting("application/config/name"))
	title.add_theme_font_override("font", (load("res://assets/theme/dark.tres") as Theme).get_font("number", "Palette"))
	title.add_theme_font_size_override("font_size", int(minf(area.x * 0.145, 84.0)))
	title.add_theme_color_override("font_color", Color("f3ede0"))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate.a = 0.0
	_root.add_child(title)
	title.size = Vector2(area.x, title.get_minimum_size().y)
	title.position = Vector2(0, dice.position.y + unit * 0.5)
	title.pivot_offset = title.size * 0.5

	await _hold(0.25)
	await _land(ivory, Vector2(0.35, -0.5) * unit, 2.2)
	await _land(gold, Vector2(-0.4, -0.6) * unit, -2.6)
	await _hold(0.12)
	var tween := create_tween().set_parallel()
	tween.tween_property(title, "modulate:a", 1.0, 0.25)
	if not _calm:
		title.scale = Vector2.ONE * 1.25
		tween.tween_property(title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _skip:
		return
	Feedback.result(Insight.Tone.GOOD)
	for beat in 2:
		if not _calm:
			dice.scale = Vector2.ONE * 1.05
			dice.create_tween().tween_property(dice, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		await _hold(0.32)
	await _hold(0.7)


func _die(parent: Control, picture: Texture2D, place: Array, unit: float) -> TextureRect:
	var die := TextureRect.new()
	die.texture = picture
	die.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	die.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	die.mouse_filter = Control.MOUSE_FILTER_IGNORE
	die.size = Vector2.ONE * unit * place[0]
	die.position = place[1] * unit - die.size * 0.5
	die.pivot_offset = die.size * 0.5
	die.modulate.a = 0.0
	parent.add_child(die)
	return die


## The die comes tumbling in from above and lands with the sound and the tap of a real one.
func _land(die: TextureRect, from: Vector2, turn: float) -> void:
	if _skip or _calm:
		create_tween().tween_property(die, "modulate:a", 1.0, 0.2)
		await _hold(0.2)
		return
	var fall := create_tween().set_parallel()
	fall.tween_property(die, "modulate:a", 1.0, 0.12)
	fall.tween_property(die, "position", die.position, 0.34).from(die.position + from)
	fall.tween_property(die, "rotation", 0.0, 0.34).from(turn)
	fall.tween_property(die, "scale", Vector2.ONE, 0.34).from(Vector2.ONE * 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	Feedback.impact(0.6, DieBody.Target.TABLE, false)
	die.scale = Vector2.ONE * 0.95
	die.create_tween().tween_property(die, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _hold(0.08)


## Soft light behind the logo.
class Glow extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 24:
			var part := 1.0 - i / 24.0
			draw_circle(size * 0.5, size.x * 0.5 * part, Color(Color("3b82f6"), 0.022 * (1.0 - part) + 0.006))
