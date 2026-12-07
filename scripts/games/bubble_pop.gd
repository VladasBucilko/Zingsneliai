extends Control
## "Burbulai" — tap the slowly rising bubbles. No timer, no score, no failing.
## Levels come from BubbleLevelGenerator; bubbles that float away come back.
## "Begalinis" (unlocked after level 10): bubbles never stop, and it gets a
## little harder every 6 pops — faster than through the levels. A quiet
## counter shows how many were popped.

## > 0: open this level directly (tests); 0 = saved level / mode choice.
static var start_level := 0

const ENDLESS_STEP := 6      # pops per difficulty step in Begalinis

const SIDE_MARGIN := 40.0
const LEFT_MARGIN := 290.0   # Olis sits on the left; bubbles rise to his right

var level := 1
var _data := {}
var _queue: Array = []
var _active: Array[Bubble] = []
var _popped := 0
var _wait := 0.0
var _done := false
var _rng := RandomNumberGenerator.new()
var _endless := false
var _total := 0
var _counter: Label
var _coach: Coach
var _coach_wait := false    # level 1, first time: wait for a bubble to point at
var _hold := false          # bubbles stopped while the hint shows
const COACH_GAME := "bubble_pop"
const COACH_TEXT := "Paliesk burbulą"

@onready var _field: Node2D = $Field
@onready var _progress: HBoxContainer = $Progress


var _owl: Owl


func _ready() -> void:
	var home := RoundButton.new(RoundButton.Kind.HOME)
	home.position = Vector2(64, 56)
	home.pressed.connect(_go_home)
	add_child(home)
	_owl = Owl.add_to_corner(self)
	GameUI.add_info(self, "bubble_pop")
	var forced := start_level
	start_level = 0
	if forced > 0:
		_load_level(forced)
	else:
		_pick_mode()


## Lygiai (classic levels), Begalinis (opens after level 10) and Spalvos
## (pop only the colour in the square, on the forest path map).
## Speaks: Sound.say("spalvos")
func _pick_mode() -> void:
	var p := GameUI.progress("bubble_pop")
	var done := bool(p.get("done", false))
	var saved := GameUI.saved_level("bubble_pop")
	GameUI.picker(self, [
		{"title": "Lygiai", "accent": Palette.LAVENDER, "note": "lygis %d" % saved,
			"start": func(): _load_level(saved), "say": "lygiai", "icon": ActivityTile.Icon.BUBBLES},
		{"title": "Begalinis", "accent": Palette.BUTTER,
			"note": "be pabaigos" if done else "po 10 lygio", "open": done,
			"start": _start_endless, "say": "begalinis", "icon": ActivityTile.Icon.BUBBLES},
		{"title": "Spalvos", "accent": Palette.MINT, "note": "miško takas",
			"start": func(): get_tree().change_scene_to_file(BubbleColors.MAP),
			"say": "spalvos", "icon": ActivityTile.Icon.BUBBLES},
	], _owl)


func _load_level(n: int) -> void:
	level = n
	_endless = false
	_progress.visible = true
	if _counter:
		_counter.text = ""
	for b in _active:
		b.queue_free()
	_active.clear()
	_data = BubbleLevelGenerator.generate(level, -1, Settings.difficulty)
	_queue = _data.bubbles.duplicate(true)
	_rng.seed = int(_data.seed) + 1
	_popped = 0
	_wait = 0.4
	_done = false
	_coach_wait = Coach.wanted(COACH_GAME, level)
	_build_progress()


func _start_endless() -> void:
	_load_level(1)
	_coach_wait = false
	_rng.randomize()
	_endless = true
	_total = 0
	_progress.visible = false
	if _counter == null:
		_counter = GameUI.add_title(self, "")
	_counter.text = "0"
	_refill()


## Begalinis: a fresh batch of bubbles at the current difficulty.
func _refill() -> void:
	_data = BubbleLevelGenerator.generate(level, _rng.randi(), Settings.difficulty)
	_queue = _data.bubbles.duplicate(true)


func _process(delta: float) -> void:
	_coach_check()
	if _hold:
		return
	if _endless and _queue.size() < 2:
		_queue.append_array(BubbleLevelGenerator.generate(level, _rng.randi(), Settings.difficulty).bubbles)
	if _done or _queue.is_empty():
		return
	_wait -= delta
	if _wait <= 0.0 and _active.size() < int(_data.max_on_screen):
		_spawn(_queue.pop_front())
		if not _queue.is_empty():
			_wait = float(_queue[0].gap)


func _spawn(spec: Dictionary) -> void:
	var r := float(spec.radius)
	var w := size.x - LEFT_MARGIN - SIDE_MARGIN - 2.0 * (r + float(spec.sway))
	var x := LEFT_MARGIN + r + float(spec.sway) + w * float(spec.x)
	var b := Bubble.new().setup(spec, x, size.y + r, Settings.reduce_motion)
	b.popped.connect(_on_popped)
	b.escaped.connect(_on_escaped)
	_field.add_child(b)
	_active.append(b)


func _unhandled_input(event: InputEvent) -> void:
	# Touch events (mouse is emulated as touch in project settings), so
	# several fingers can pop at once.
	if event is InputEventScreenTouch and event.pressed:
		_try_pop(event.position)


func _try_pop(p: Vector2) -> void:
	if _coach and not _coach.allows(p):
		return
	# Topmost (last added) bubble wins.
	for i in range(_active.size() - 1, -1, -1):
		var b := _active[i]
		if b.hit(p):
			_coach_release()
			b.pop()
			return


func _on_popped(b: Bubble) -> void:
	_active.erase(b)
	_popped += 1
	Sound.sfx("pop", _rng.randf_range(0.9, 1.12))
	if _endless:
		_total += 1
		_counter.text = str(_total)
		if _total % ENDLESS_STEP == 0:
			level += 1          # a little harder; the generator tops out at its level 10
			_refill()
			if _total % (ENDLESS_STEP * 4) == 0:
				_owl.happy()
		return
	_update_progress()
	if _popped >= int(_data.goal):
		_finish()


func _on_escaped(b: Bubble) -> void:
	_active.erase(b)
	if _done:
		return
	# Not a miss: the bubble just comes back later, somewhere else.
	var again: Dictionary = b.spec.duplicate()
	again.x = BubbleLevelGenerator.respawn_x(_rng)
	again.gap = 0.8
	_queue.append(again)
	if _queue.size() == 1:
		_wait = again.gap


func _finish() -> void:
	_owl.cheer()
	_done = true
	GameUI.set_progress("bubble_pop", {"level": level + 1})
	if level >= BubbleLevelGenerator.MAX_CURVE_LEVEL:
		GameUI.set_progress("bubble_pop", {"done": true})
	_queue.clear()
	await get_tree().create_timer(0.6).timeout
	var w := WellDone.make(true)
	w.replay.connect(func(): w.queue_free(); _load_level(level))
	w.next.connect(func(): w.queue_free(); _load_level(level + 1))
	w.home.connect(_go_home)
	add_child(w)


func _go_home() -> void:
	get_tree().change_scene_to_file("res://scenes/games_menu.tscn")


# Quiet progress dots along the bottom: filled = popped. Purely informative.
func _build_progress() -> void:
	for c in _progress.get_children():
		c.queue_free()
	for i in int(_data.goal):
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(18, 18)
		d.color = Color(Palette.TEXT, 0.12)
		_progress.add_child(d)


func _update_progress() -> void:
	var i := _popped - 1
	if i >= 0 and i < _progress.get_child_count():
		var d: ColorRect = _progress.get_child(i)
		d.color = Palette.PEACH


# --- First-level tutorial: stop the bubbles and show which one to touch ---

func _coach_check() -> void:
	if not _coach_wait or _coach != null:
		return
	for b in _active:
		if not b.is_popping() and b.position.y < 680.0 and b.position.y > 300.0 and _coach_ok(b):
			for o in _active:
				o.set_process(false)
			_hold = true
			_coach = Coach.point(self, b, COACH_TEXT, null, _coach_extra())
			return


func _coach_release() -> void:
	if _coach == null:
		return
	_coach.done()
	_coach = null
	_hold = false
	_coach_wait = false
	for o in _active:
		o.set_process(true)
	Coach.mark_done(COACH_GAME)


func _coach_ok(_b: Bubble) -> bool:
	return true


func _coach_extra() -> Array:
	return []
