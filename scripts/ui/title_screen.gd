class_name TitleScreen
extends Node2D

## The kid-sized front door, after PJ-Racing's: a couple of big buttons that
## each go straight to the fun, and a row of small grown-up buttons under them.
## Every entry is [caption, action, colour, row]; row 0 is the big column, row 1
## the small strip. `_layout()` turns them into rects, which the pad, the mouse
## and a finger all share.
const BIG := [
	["FIGHT!", "fight", Color("ffb21f")],
	["DRESS UP", "closet", Color("2fae4a")],
	["FIGHT WITH FRIENDS", "friends", Color("2a7bd8")],
]
const SMALL := [
	["HOW TO PLAY", "howto"],
	["OPTIONS", "options"],
	["PADS", "setup"],
	["QUIT", "quit"],
]
const BIG_W := 280.0
const BIG_TOP := 140.0
const BIG_H := [46.0, 36.0, 34.0]
const BIG_GAP := 8.0
const BIG_FONT := [30, 22, 19]
const SMALL_Y := 284.0
const SMALL_W := 92.0
const SMALL_H := 24.0
const SMALL_GAP := 8.0
const SMALL_COL := Color("6a5c8a")

## Selected button: an index into `_buttons()`.
var idx := 0
var t := 0.0
var _left := false
var chibis: Array[FighterRenderer] = []


func _ready() -> void:
	# Live FighterRenderers, the same ones a match draws, so the title screen and
	# the fight are the same art. They animate, which a portrait cannot.
	for i in 2:
		var r := FighterRenderer.new()
		r.setup(GameState.make_character(GameState.CHARACTERS[i]))
		r.base_scale = 1.55 * r.def.size
		r.facing = 1 if i == 0 else -1
		r.position = Vector2(72 if i == 0 else 568, 322)
		add_child(r)
		chibis.append(r)


## Every button on the screen as {label, action, col, rect, row}. QUIT closes a
## desktop window and the Android app; a page has nothing to close, so the web
## phone build drops it.
func _buttons() -> Array:
	var out := []
	var y := BIG_TOP
	for i in BIG.size():
		var h: float = BIG_H[mini(i, BIG_H.size() - 1)]
		out.append({"label": BIG[i][0], "action": BIG[i][1], "col": BIG[i][2], "row": 0,
				"size": BIG_FONT[mini(i, BIG_FONT.size() - 1)], "rect": Rect2(320.0 - BIG_W * 0.5, y, BIG_W, h)})
		y += h + BIG_GAP
	var small := []
	for e in SMALL:
		if e[1] == "quit" and Controls.phone and OS.has_feature("web"):
			continue
		small.append(e)
	var total := small.size() * SMALL_W + (small.size() - 1) * SMALL_GAP
	var x := 320.0 - total * 0.5
	for e in small:
		out.append({"label": e[0], "action": e[1], "col": SMALL_COL, "row": 1, "size": 11,
				"rect": Rect2(x, SMALL_Y, SMALL_W, SMALL_H)})
		x += SMALL_W + SMALL_GAP
	return out


## The button under `point`, or -1.
func button_at(point: Vector2) -> int:
	var bs := _buttons()
	for i in bs.size():
		if (bs[i]["rect"] as Rect2).grow(4.0).has_point(point):
			return i
	return -1


## Pad navigation. UP/DOWN walk the big column and drop into the small strip
## at the bottom; LEFT/RIGHT walk the strip. Wraps top to bottom.
func _move(bits: int) -> void:
	var bs := _buttons()
	var n_big := 0
	for b in bs:
		if b["row"] == 0:
			n_big += 1
	var n_small := bs.size() - n_big
	var on_small := idx >= n_big
	var old := idx
	if bits & Controls.DOWN:
		if on_small:
			idx = 0
		elif idx + 1 < n_big:
			idx += 1
		else:
			idx = n_big
	elif bits & Controls.UP:
		if on_small:
			idx = n_big - 1
		elif idx > 0:
			idx -= 1
		else:
			idx = n_big
	elif on_small and bits & Controls.LEFT:
		idx = n_big + posmod(idx - n_big - 1, n_small)
	elif on_small and bits & Controls.RIGHT:
		idx = n_big + posmod(idx - n_big + 1, n_small)
	if idx != old:
		Sfx.play("select")


func _process(delta: float) -> void:
	t += delta
	for i in chibis.size():
		var r := chibis[i]
		r.t = t * 60.0
		var intro := int(t * 0.4 + i * 0.5) % 2 == 0
		r.prop = r.def.intro_prop if intro else ""
		r.update_pose(r.def.pose("intro" if intro else "idle", {"lean": 6 + sin(t * 3.0 + i) * 3.0}), 0.1)
	if not _left:
		for bit: int in [Controls.UP, Controls.DOWN, Controls.LEFT, Controls.RIGHT]:
			if Controls.any_just_pressed(bit) != Controls.NONE:
				_move(bit)
		if Controls.any_just_pressed(Controls.LIGHT | Controls.START) != Controls.NONE:
			_confirm()
	queue_redraw()


## A finger or a click on a button presses it. The pad still moves the
## highlight; this is for a tap on the button itself.
func _input(event: InputEvent) -> void:
	if _left:
		return
	var at := _press_at(event)
	if at.x < 0.0:
		return
	var hit := button_at(at)
	if hit < 0:
		return
	idx = hit
	_confirm()
	get_viewport().set_input_as_handled()


func _press_at(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch:
		var tap := event as InputEventScreenTouch
		if tap.pressed:
			return tap.position
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			return click.position
	return Vector2(-1, -1)


func _confirm() -> void:
	_left = true
	Sfx.play("confirm")
	match _buttons()[idx]["action"]:
		"fight":
			# The one-player game with a beginning and an end: the arcade tower.
			GameState.mode = "arcade"
			GameState.goto("select")
		"closet":
			GameState.goto("closet")
		"friends":
			GameState.party_stage = "lobby"
			GameState.goto("party")
		"options":
			GameState.options_return = "title"
			GameState.goto("options")
		"howto":
			GameState.goto("howto")
		"setup":
			GameState.goto("setup")
		"quit":
			get_tree().quit()


func _draw() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("2a1660"), Color("ff6fa8"))
	var c := Vector2(320, 150)
	for i in 24:
		var a := TAU * i / 24.0 + t * 0.15
		var p1 := c + Vector2(cos(a), sin(a)) * 60.0
		var p2 := c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 500.0
		var p3 := c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 500.0
		if i % 2 == 0:
			draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(1, 1, 1, 0.06))
	# The same mark the splash slams together: PJ'S over CLASH, gold over pink,
	# see-sawing on the bob the old two-name logo used to ride.
	var bob := sin(t * 2.5) * 3.0
	UI.title(self, Vector2(320, 58 + bob), "PJ'S", 44, Color("ffd23f"))
	UI.title(self, Vector2(320, 112 - bob), "CLASH", 44, Color("ff8ab8"))
	var bs := _buttons()
	for i in bs.size():
		var b: Dictionary = bs[i]
		UI.big_button(self, b["rect"], b["label"], b["col"], i == idx, t, b["size"])
		# A pulsing NEW! sticker on DRESS UP while the sticker book has
		# stickers nobody has looked at yet, like PJ-Racing's new-parts badge.
		if b["action"] == "closet" and not Closet.new_stickers.is_empty():
			var r: Rect2 = b["rect"]
			var at := Vector2(r.end.x - 6.0, r.position.y + 2.0)
			var s := 1.0 + sin(t * 6.0) * 0.08
			draw_set_transform(at, sin(t * 3.0) * 0.12, Vector2(s, s))
			draw_rect(Rect2(-24, -10, 48, 20).grow(2), Color(0.05, 0.03, 0.1))
			draw_rect(Rect2(-24, -10, 48, 20), Color("e8322e"))
			UI.text(self, Vector2(0, 5), "NEW!", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0)
			draw_set_transform(Vector2.ZERO)
	var hint := "MOVE: D-pad / WASD / arrows      PRESS: L  (F or K)      F11: fullscreen"
	if Controls.phone:
		hint = "TAP A BUTTON     or PAD + L     A second player needs a gamepad"
	UI.text(self, Vector2(320, 334), hint, 12, Color(1, 1, 1, 0.85))
	UI.text(self, Vector2(10, 352), "v" + ProjectSettings.get_setting("application/config/version"), 10, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, 2)
