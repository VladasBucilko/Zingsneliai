class_name HowTo
extends Control
## "Kaip žaisti?" — opened with the "i" button in every game. A card with a
## real screenshot of the game and a little hand that shows the moves, one
## short step after another (looping), with a caption under the picture that
## is also spoken. The game is paused while the card is open; ✕ closes it.
## Screenshots: assets/tutorial/<game>.jpg (made by the test harness).
## Spoken: Sound.say("kaip žaisti") and each step's caption (lower case), e.g.
## Sound.say("sprogdink visus burbulus") Sound.say("žiūrėk spalvą viršuje")
## Sound.say("neleisk jam išskristi") Sound.say("klausyk žodžio") Sound.say("klausyk")
## Sound.say("kaip vadinasi paveikslėlis?") Sound.say("žiūrėk raides viršuje")
## Sound.say("žiūrėk, kuris užsidega") (the rest are listed in coach.gd)

const FRAME := Vector2(1120, 630)
const STEP_SECS := 3.2

## Steps per game, in the screenshot's 1920×1080 coordinates:
##   tap: [x, y]            – touch here
##   drag: [[x, y], [x, y]] – move from … to …
##   look: [x, y]           – point at it, no touch
const STEPS := {
	"bubble_pop": [
		{"text": "Paliesk burbulą", "tap": [674, 690]},
		{"text": "Sprogdink visus burbulus", "tap": [1426, 819]},
	],
	"bubble_colors": [
		{"text": "Žiūrėk spalvą viršuje", "look": [960, 115]},
		{"text": "Paliesk tokios spalvos burbulą", "tap": [480, 718]},
		{"text": "Neleisk jam išskristi", "look": [1751, 96]},
	],
	"matching": [
		{"text": "Paliesk paveikslėlį", "tap": [596, 368]},
		{"text": "Dabar paliesk tokį patį", "tap": [1324, 792]},
	],
	"sorting": [
		{"text": "Nunešk į tinkamą krepšelį", "drag": [[960, 350], [640, 810]]},
	],
	"find": [
		{"text": "Klausyk žodžio", "look": [1752, 112]},
		{"text": "Paliesk, ką išgirdai", "tap": [720, 590]},
	],
	"puzzle": [
		{"text": "Nutempk dalį į vietą", "drag": [[450, 474], [820, 590]]},
	],
	"repeat": [
		{"text": "Klausyk", "look": [650, 560]},
		{"text": "Pasakyk garsiai arba paliesk", "tap": [1220, 560]},
	],
	"letters": [
		{"text": "Kaip vadinasi paveikslėlis?", "tap": [320, 280]},
		{"text": "Nutempk raidę į langelį", "drag": [[336, 765], [320, 505]]},
	],
	"sequence": [
		{"text": "Žiūrėk raides viršuje", "look": [877, 325]},
		{"text": "Spausk tą pačią raidę", "tap": [1148, 690]},
	],
	"memory": [
		{"text": "Žiūrėk, kuris užsidega", "look": [692, 851]},
		{"text": "Paspausk tą, kuris užsidegė", "tap": [692, 851]},
	],
	"letter_pairs": [
		{"text": "Sujunk didžiąją ir mažąją raidę", "drag": [[700, 610], [1220, 610]]},
	],
}

var game := ""
var _shot: TextureRect
var _demo: Control
var _caption: Label
var _step := -1
var _t := 0.0
var _was_paused := false
var _card: PanelContainer


static func open(screen: Control, game_: String) -> HowTo:
	var h := HowTo.new()
	h.game = game_
	h._was_paused = screen.get_tree().paused
	h.process_mode = Node.PROCESS_MODE_ALWAYS
	Sound.process_mode = Node.PROCESS_MODE_ALWAYS   # captions still speak while paused
	screen.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h._build()
	screen.get_tree().paused = true
	return h


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	var dim := ColorRect.new()
	dim.color = Color(Palette.CANVAS, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.CARD
	sb.set_corner_radius_all(56)
	sb.shadow_color = Palette.SHADOW
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 10)
	for side in ["left", "right"]:
		sb.set("content_margin_" + side, 56)
	sb.content_margin_top = 36
	sb.content_margin_bottom = 36
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)
	_card = card
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	card.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := Label.new()
	title.text = "Kaip žaisti?"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Palette.TEXT)
	top.add_child(title)
	var close := RoundButton.new(RoundButton.Kind.CLEAR)
	close.pressed.connect(_close)
	top.add_child(close)
	# The screenshot with the hand drawn on top.
	_shot = TextureRect.new()
	var path := "res://assets/tutorial/%s.jpg" % game
	if ResourceLoader.exists(path):
		_shot.texture = load(path)
	_shot.custom_minimum_size = FRAME
	_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shot.stretch_mode = TextureRect.STRETCH_SCALE
	col.add_child(_shot)
	_demo = Control.new()
	_demo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo.draw.connect(_draw_demo)
	_shot.add_child(_demo)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 48)
	_caption.add_theme_color_override("font_color", Palette.TEXT)
	col.add_child(_caption)
	_center_card()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	Sound.say("kaip žaisti")


func _center_card() -> void:
	_card.size = _card.get_combined_minimum_size()
	_card.position = ((get_viewport_rect().size - _card.size) / 2.0).round()


func _steps() -> Array:
	return STEPS.get(game, [])


func _process(delta: float) -> void:
	_center_card()
	var steps := _steps()
	if steps.is_empty():
		return
	_t += delta
	var s := int(_t / STEP_SECS) % steps.size()
	if s != _step:
		_step = s
		_caption.text = steps[s].text
		if _t > 1.2 or s > 0:        # don't talk over "kaip žaisti"
			Sound.say(String(steps[s].text).to_lower())
	_demo.queue_redraw()


func _close() -> void:
	get_tree().paused = _was_paused
	queue_free()


func _to_frame(p) -> Vector2:
	return Vector2(p[0], p[1]) * (FRAME.x / 1920.0)


func _draw_demo() -> void:
	var steps := _steps()
	if _step < 0 or steps.is_empty():
		return
	var st: Dictionary = steps[_step]
	var k := fmod(_t, STEP_SECS) / STEP_SECS
	var hand: Texture2D = Coach.HAND
	var h := 110.0
	var w := h * hand.get_width() / hand.get_height()
	var tipoff := Vector2(w * 0.13, h * 0.02)
	var tip := Vector2.ZERO
	var press := 0.0
	if st.has("drag"):
		var a := _to_frame(st.drag[0])
		var b := _to_frame(st.drag[1])
		var m := clampf((k - 0.2) / 0.5, 0.0, 1.0)
		m = m * m * (3.0 - 2.0 * m)
		tip = a.lerp(b, m)
		press = 1.0 if k > 0.12 and k < 0.75 else 0.0
		_demo.draw_circle(b, 34.0, Color(Palette.BUTTER, 0.35))
		if press > 0.0:
			_demo.draw_circle(tip, 18.0, Color(Palette.BUTTER, 0.7))
	elif st.has("tap"):
		tip = _to_frame(st.tap)
		var c := fmod(k * 2.0, 1.0)            # two taps per step
		press = clampf(1.0 - absf(c - 0.35) / 0.2, 0.0, 1.0)
		if c > 0.35:
			var rk := (c - 0.35) / 0.65
			_demo.draw_arc(tip, 14.0 + 40.0 * rk, 0, TAU, 40, Color(Palette.BUTTER, 1.0 - rk), 5.0, true)
	else:
		tip = _to_frame(st.look)
		var glow := 0.5 + 0.5 * sin(_t * 5.0)
		_demo.draw_arc(tip, 46.0 + 6.0 * glow, 0, TAU, 48, Color(Palette.BUTTER, 0.95), 6.0, true)
		tip += Vector2(30, 40)
	var lift := Vector2(14, 18) * (1.0 - press)
	_demo.draw_texture_rect(hand, Rect2(tip - tipoff + lift, Vector2(w, h)), false)
