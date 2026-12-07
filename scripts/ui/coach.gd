class_name Coach
extends Control
## The first-level tutorial helper. Stops the moment, dims the whole screen
## except what the child should touch (one or two "holes" with a soft glowing
## outline), shows a little hand doing the move (tap, or drag from one hole to
## the other) and a short caption, which is also spoken. Touches outside the
## holes are blocked (except the home / info corner); touches inside go straight
## through to the game. The game calls done() when the child did it.
##
## Each game runs it on level 1 until its tutorial has been finished once
## (GameUI progress key "tutorial"). The "i" button (HowTo) explains any time.
##
## Spoken captions:
## Sound.say("paliesk burbulą") Sound.say("paliesk tokios spalvos burbulą")
## Sound.say("paliesk paveikslėlį") Sound.say("dabar paliesk tokį patį")
## Sound.say("nunešk į tinkamą krepšelį") Sound.say("paliesk, ką išgirdai")
## Sound.say("nutempk dalį į vietą") Sound.say("pasakyk garsiai arba paliesk")
## Sound.say("nutempk raidę į langelį") Sound.say("spausk tą pačią raidę")
## Sound.say("paspausk tą, kuris užsidegė") Sound.say("sujunk didžiąją ir mažąją raidę")

const HAND := preload("res://assets/ui/hand.png")
const FREE_CORNER := Rect2(0, 0, 360, 200)   # home + info buttons stay usable
const PAD := 18.0
const HAND_H := 170.0

## Targets: a Control, a Bubble (Node2D with radius) or a fixed Rect2.
var _tap_target          # the thing to touch (hand points here)
var _drop_target         # for a drag: where it goes (hand moves there)
var _extra: Array = []   # also lit up, not touched (e.g. the colour square)
var _caption: Label
var _t := 0.0
var _closing := false


## True the first time level 1 of this game is played (tutorial not done yet).
static func wanted(game: String, level: int) -> bool:
	return level == 1 and not bool(GameUI.progress(game).get("tutorial", false))


static func mark_done(game: String) -> void:
	GameUI.set_progress(game, {"tutorial": true})


## Show the hint. drop: a second target for a drag move. extra: lit only.
static func point(screen: Control, target, text: String, drop = null, extra: Array = [], speak := true) -> Coach:
	var c := Coach.new()
	c._tap_target = target
	c._drop_target = drop
	c._extra = extra
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.z_index = 50
	screen.add_child(c)
	c._make_caption(text)
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.3)
	if speak:
		Sound.say(text.to_lower())
	return c


## Wait until containers have placed their children (call before point()).
static func settle(screen: Control) -> void:
	await screen.get_tree().process_frame
	await screen.get_tree().process_frame


func done() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)


## Is a touch at p (screen position) allowed by the hint?
func allows(p: Vector2) -> bool:
	if _closing:
		return true
	for r in _holes():
		if r.has_point(p):
			return true
	return FREE_CORNER.has_point(p)


func _has_point(p: Vector2) -> bool:
	return not allows(p)   # block outside the holes, let the rest through


func _make_caption(text: String) -> void:
	_caption = Label.new()
	_caption.text = text
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 46)
	_caption.add_theme_color_override("font_color", Palette.TEXT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.CARD
	sb.set_corner_radius_all(40)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Palette.SHADOW
	sb.shadow_size = 12
	_caption.add_theme_stylebox_override("normal", sb)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)


static func rect_of(target) -> Rect2:
	if target is Rect2:
		return target
	if target is Bubble:
		var b: Bubble = target
		return Rect2(b.global_position - Vector2.ONE * b.radius, Vector2.ONE * b.radius * 2.0)
	if target is Control and is_instance_valid(target):
		return (target as Control).get_global_rect()
	return Rect2()


func _holes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t in [_tap_target, _drop_target] + _extra:
		if t != null and (t is Rect2 or is_instance_valid(t)):
			var r := rect_of(t)
			if r.size != Vector2.ZERO:
				out.append(r.grow(PAD))
	return out


func _process(delta: float) -> void:
	_t += delta
	_place_caption()
	queue_redraw()


func _place_caption() -> void:
	var holes := _holes()
	if holes.is_empty():
		return
	var all := holes[0]
	for r in holes:
		all = all.merge(r)
	var tap := holes[0]
	_caption.reset_size()
	var sz := _caption.size
	# Above / below everything, above / below the thing to touch, then beside.
	var tries := [
		Vector2(all.get_center().x - sz.x / 2.0, all.position.y - sz.y - 36.0),
		Vector2(all.get_center().x - sz.x / 2.0, all.end.y + 36.0),
		Vector2(tap.get_center().x - sz.x / 2.0, tap.position.y - sz.y - 36.0),
		Vector2(tap.get_center().x - sz.x / 2.0, tap.end.y + 36.0),
		Vector2(all.end.x + 40.0, all.get_center().y - sz.y / 2.0),
		Vector2(all.position.x - sz.x - 40.0, all.get_center().y - sz.y / 2.0),
	]
	var screen := Rect2(Vector2(30, 165), size - Vector2(60, 195))
	var pos: Vector2 = tries[0]
	for t in tries:
		var p := Vector2(clampf(t.x, 40.0, size.x - sz.x - 40.0), t.y)
		var r := Rect2(p, sz)
		if not screen.encloses(r):
			continue
		var clear := true
		for h in holes:
			if h.intersects(r):
				clear = false
				break
		if clear:
			pos = p
			break
	_caption.position = Vector2(clampf(pos.x, 40.0, size.x - sz.x - 40.0),
		clampf(pos.y, 165.0, size.y - sz.y - 30.0))


func _draw() -> void:
	var holes := _holes()
	var dim := Color(0.13, 0.17, 0.16, 0.5)
	# Dim everything outside the holes: horizontal bands around each hole.
	_dim_outside(holes, dim)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	for r in holes:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.draw_center = false
		sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.2))
		sb.set_border_width_all(int(6 + 3 * pulse))
		sb.border_color = Color(Palette.BUTTER, 0.95)
		sb.anti_aliasing = true
		draw_style_box(sb, r.grow(4 * pulse))
	_draw_hand()


## Dims the screen minus the rectangles (slices the screen into rows).
func _dim_outside(holes: Array[Rect2], col: Color) -> void:
	var ys := [0.0, size.y]
	for r in holes:
		ys.append(clampf(r.position.y, 0, size.y))
		ys.append(clampf(r.end.y, 0, size.y))
	ys.sort()
	for i in ys.size() - 1:
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		if y1 - y0 < 0.5:
			continue
		var mid := (y0 + y1) / 2.0
		var xs: Array = []
		for r in holes:
			if mid > r.position.y and mid < r.end.y:
				xs.append(Vector2(r.position.x, r.end.x))
		xs.sort_custom(func(a, b): return a.x < b.x)
		var x := 0.0
		for span in xs:
			if span.x > x:
				draw_rect(Rect2(x, y0, span.x - x, y1 - y0), col)
			x = maxf(x, span.y)
		if x < size.x:
			draw_rect(Rect2(x, y0, size.x - x, y1 - y0), col)


func _draw_hand() -> void:
	if _tap_target == null:
		return
	var a := rect_of(_tap_target).get_center()
	var tip := a
	var press := 0.0
	if _drop_target != null:
		# Drag: rest on the thing, slide it over, lift, start again.
		var b := rect_of(_drop_target).get_center()
		var k := fmod(_t, 2.4) / 2.4
		var move := clampf((k - 0.2) / 0.55, 0.0, 1.0)
		move = move * move * (3.0 - 2.0 * move)
		tip = a.lerp(b, move)
		press = 1.0 if k > 0.12 and k < 0.8 else 0.0
		if press > 0.0:
			draw_circle(tip, 26.0, Color(Palette.BUTTER, 0.55))
	else:
		# Tap: a little press with a ripple.
		var k := fmod(_t, 1.4) / 1.4
		press = clampf(1.0 - absf(k - 0.35) / 0.2, 0.0, 1.0)
		if k > 0.35:
			var rk := (k - 0.35) / 0.65
			draw_arc(tip, 20.0 + 50.0 * rk, 0, TAU, 40, Color(Palette.BUTTER, 0.9 * (1.0 - rk)), 6.0, true)
	if Settings.reduce_motion:
		press = 0.5
	var h := HAND_H
	var w := h * HAND.get_width() / HAND.get_height()
	# The fingertip is near the top-left of the picture.
	var fingertip := Vector2(w * 0.13, h * 0.02)
	var lift := Vector2(18, 22) * (1.0 - press)
	draw_texture_rect(HAND, Rect2(tip - fingertip + lift, Vector2(w, h)), false)
