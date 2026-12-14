class_name ClosetScreen
extends Node2D
## DRESS UP: the fighter's closet, after PJ-Racing's garage. A big live
## `FighterRenderer` on the left wears every change the moment it is made; the
## right is a column of rows the pad walks with UP/DOWN and changes with
## LEFT/RIGHT (L presses the button rows). H leaves. Everything saves as it
## changes (autoload/closet.gd), so there is no "save" step to forget.

const ROWS := ["fighter", "shirt", "pants", "shoes", "accent", "hat", "extra", "nick", "surprise", "reset", "stickers", "done"]
const ROW_NAMES := {"fighter": "FIGHTER", "hat": "HAT", "extra": "FACE", "nick": "NAME",
	"surprise": "SURPRISE ME!", "reset": "START OVER", "stickers": "STICKER BOOK", "done": "DONE"}
const ROW_X := 330.0
const ROW_W := 290.0
const ROW_TOP := 66.0
const ROW_STEP := 23.0
const BUTTON_ROWS := ["surprise", "reset", "stickers", "done"]

var idx := 0
var char_i := 0
var t := 0.0
var r: FighterRenderer
## Little brick-burst puffs around the fighter on every change: [pos, age].
var puffs: Array = []
var _happy := 0
var _left := false


func _ready() -> void:
	var at := GameState.CHARACTERS.find(str(Settings.last_chars[0]))
	char_i = maxi(0, at)
	r = FighterRenderer.new()
	r.facing = 1
	r.position = Vector2(170, 322)
	add_child(r)
	_refresh(false)


func _id() -> String:
	return GameState.CHARACTERS[char_i]


## Rebuilds the preview from the closet. `snap` adds the puff and the pop.
func _refresh(snap := true) -> void:
	r.setup(GameState.make_character(_id()))
	r.base_scale = 1.85 * r.def.size
	if snap:
		r.squish(0.16)
		_happy = 40
		Sfx.play("land", 1.7)
		for k in 7:
			var a := TAU * k / 7.0 + t
			puffs.append([Vector2(170, 200) + Vector2.from_angle(a) * 40.0, 0.0])


func _process(delta: float) -> void:
	t += delta
	r.t = t * 60.0
	_happy = maxi(0, _happy - 1)
	r.expr = "happy" if _happy > 0 else "normal"
	var pose := "intro" if _happy > 0 else "idle"
	r.update_pose(r.def.pose(pose, {"lean": 4 + sin(t * 3.0) * 2.0}), 0.15)
	for p in puffs:
		p[1] += delta
	puffs = puffs.filter(func(p): return p[1] < 0.45)
	if not _left:
		_handle_input()
	queue_redraw()


func _handle_input() -> void:
	if Controls.any_just_pressed(Controls.UP) != Controls.NONE:
		idx = posmod(idx - 1, ROWS.size())
		Sfx.play("select")
	if Controls.any_just_pressed(Controls.DOWN) != Controls.NONE:
		idx = posmod(idx + 1, ROWS.size())
		Sfx.play("select")
	if Controls.any_just_pressed(Controls.LEFT) != Controls.NONE:
		change(-1)
	if Controls.any_just_pressed(Controls.RIGHT) != Controls.NONE:
		change(1)
	if Controls.any_just_pressed(Controls.LIGHT | Controls.START) != Controls.NONE:
		press()
	if Controls.any_just_pressed(Controls.HEAVY) != Controls.NONE:
		_leave()


## LEFT/RIGHT on the selected row.
func change(step: int) -> void:
	var row: String = ROWS[idx]
	match row:
		"fighter":
			char_i = posmod(char_i + step, GameState.CHARACTERS.size())
			Sfx.play("select")
			_refresh(false)
			return
		"shirt", "pants", "shoes", "accent":
			Closet.cycle_color(_id(), row, step)
		"hat":
			Closet.cycle_list(_id(), "hat", Closet.HATS, step)
		"extra":
			Closet.cycle_list(_id(), "extra", Closet.EXTRAS, step)
		"nick":
			Closet.new_nick(_id())
		_:
			return
	_dressed()
	_refresh()


## Any change saves, and the first one ever earns the DRESSED UP sticker.
func _dressed() -> void:
	Closet.save_closet()
	Closet.award("dressed")


## L on the selected row: the button rows act, the others step forward.
func press() -> void:
	match ROWS[idx]:
		"surprise":
			Closet.surprise(_id())
			_dressed()
			_refresh()
		"reset":
			Closet.reset(_id())
			Closet.save_closet()
			_refresh()
		"stickers":
			_left = true
			Sfx.play("confirm")
			GameState.goto("stickers")
		"done":
			_leave()
		_:
			change(1)


func _leave() -> void:
	_left = true
	Sfx.play("confirm")
	GameState.goto("title")


func _row_rect(i: int) -> Rect2:
	return Rect2(ROW_X, ROW_TOP + i * ROW_STEP - 15.0, ROW_W, 21.0)


## A click or a tap: on a row selects it, on its value steps it (left half
## back, right half forward), on a button row presses it.
func _input(event: InputEvent) -> void:
	if _left:
		return
	var at := Vector2(-1, -1)
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		at = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			at = mb.position
	if at.x < 0.0:
		return
	for i in ROWS.size():
		if _row_rect(i).has_point(at):
			idx = i
			if ROWS[i] in BUTTON_ROWS:
				press()
			elif at.x > ROW_X + 110.0:
				change(-1 if at.x < ROW_X + 110.0 + (ROW_W - 110.0) * 0.5 else 1)
			else:
				Sfx.play("select")
			get_viewport().set_input_as_handled()
			return


func _draw() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("0f5a2e"), Color("63c96a"))
	# A soft spotlight behind the fighter, like a changing-room mirror.
	for k in 5:
		draw_circle(Vector2(170, 210), 130.0 - k * 22.0, Color(1, 1, 0.85, 0.05))
	draw_colored_polygon(FighterRenderer.ellipse_pts(Vector2(170, 324), 90, 14), Color(0, 0, 0, 0.18))
	UI.title(self, Vector2(170, 44), "DRESS UP", 34, Color("ffd23f"))
	var d := r.def
	UI.text(self, Vector2(170, 66), d.display, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5, Color("15102a"), UI.arcade_font())
	if d.nickname != "":
		UI.text(self, Vector2(170, 82), d.nickname, 12, Color(1, 0.92, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 4, Color("15102a"))
	for p in puffs:
		var k: float = p[1] / 0.45
		var pos: Vector2 = p[0] + (p[0] - Vector2(170, 200)).normalized() * 30.0 * k
		draw_circle(pos, 7.0 * (1.0 - k) + 1.0, Color(1, 1, 0.9, 0.8 * (1.0 - k)))
	# The rows.
	draw_rect(Rect2(ROW_X - 12.0, ROW_TOP - 30.0, ROW_W + 24.0, ROWS.size() * ROW_STEP + 24.0), Color(0.03, 0.12, 0.07, 0.45))
	for i in ROWS.size():
		_draw_row(i)
	UI.text(self, Vector2(320, 352), "UP / DOWN: pick     LEFT / RIGHT: change     L: press     H: back", 12, Color(1, 1, 1, 0.9))


func _draw_row(i: int) -> void:
	var row: String = ROWS[i]
	var rect := _row_rect(i)
	var sel := i == idx
	var o := Closet.outfit(_id())
	var ink := Color(0.05, 0.1, 0.06)
	if row in BUTTON_ROWS:
		var col := Color("ffb21f") if row == "surprise" else (Color("2a7bd8") if row == "done" else (Color("c0507a") if row == "stickers" else Color("6a5c8a")))
		UI.big_button(self, Rect2(rect.position.x + 50.0, rect.position.y + 1.0, ROW_W - 100.0, 19.0), ROW_NAMES[row], col, sel, t, 12)
		return
	if sel:
		UI.gradient_quad(self, UI.slant(rect, 6.0), Color(1, 0.85, 0.3, 0.9), Color(0.85, 0.5, 0.1, 0.9))
	var label: String = ROW_NAMES.get(row, Closet.SLOT_NAMES.get(row, row.to_upper()))
	var lc := Color("2a1606") if sel else Color.WHITE
	UI.text(self, Vector2(rect.position.x + 8.0, rect.position.y + 15.0), label, 13, lc, HORIZONTAL_ALIGNMENT_LEFT, 0 if sel else 3, ink)
	var vx := rect.position.x + 110.0
	var vw := ROW_W - 118.0
	var value := ""
	match row:
		"fighter":
			value = r.def.display
		"hat":
			value = Closet.HAT_NAMES[str(o["hat"])]
		"extra":
			value = Closet.EXTRA_NAMES[str(o["extra"])]
		"nick":
			value = str(o["nick"]) if str(o["nick"]) != "" else "PRESS L!"
		_:
			# A colour row: the swatch the kid is wearing, or the fighter's own.
			var keys := Closet.slot_keys(r.def, row)
			var own := str(o[row]) == ""
			var col: Color = r.def.colors[keys[0]] if not keys.is_empty() else Color.GRAY
			var sw := Rect2(vx + vw * 0.5 - 26.0, rect.position.y + 3.0, 52.0, 15.0)
			draw_rect(sw.grow(1.5), Color(0.05, 0.03, 0.1))
			draw_rect(sw, col)
			if own:
				UI.text(self, sw.get_center() + Vector2(0, 4.5), "OWN", 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3, Color(0.05, 0.03, 0.1))
	# How much is still to win: "2 MORE IN THE STICKER BOOK" under the row.
	if sel and row in ["hat", "extra"]:
		var left := Closet.locked_count(Closet.HATS if row == "hat" else Closet.EXTRAS)
		if left > 0:
			UI.text(self, Vector2(vx + vw * 0.5, rect.end.y + 9.0), "+%d MORE FROM STICKERS" % left, 9, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, 3, ink)
	if value != "":
		var size := 12 if value.length() > 14 else 13
		UI.text(self, Vector2(vx + vw * 0.5, rect.position.y + 15.0), value, size, lc, HORIZONTAL_ALIGNMENT_CENTER, 0 if sel else 3, ink)
	if sel:
		UI.text(self, Vector2(vx + 4.0, rect.position.y + 15.0), "<", 13, lc, HORIZONTAL_ALIGNMENT_LEFT, 0)
		UI.text(self, Vector2(vx + vw - 4.0, rect.position.y + 15.0), ">", 13, lc, HORIZONTAL_ALIGNMENT_RIGHT, 0)
