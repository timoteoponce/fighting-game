class_name CharSelect
extends Node2D
## Players join with their own controller, pick a fighter, then fight.
## Arcade: player 1 picks once and starts the run; the CPU fighter is the ladder.

var slots := [
	{"dev": Controls.NONE, "char": 0, "ready": false},
	{"dev": Controls.NONE, "char": 1, "ready": false},
]
var cpu_step := 0  # 0 = P1 picks, 1 = picks CPU fighter, 2 = difficulty
var start_timer := -1.0
var t := 0.0
## A column tap held for one poll, then released so it stays a press.
var _pulse := 0
var chibis: Array[FighterRenderer] = []
## The arcade ladder preview: one portrait per non-boss rung, bottom to top.
var tower: Array[FighterRenderer] = []
## Mini-tower geometry, in 640x360 menu space. The same recipe as the big
## tower screen, scaled down to fit the right side of this screen.
const TOWER_X := 490.0
const TOWER_W := 120.0
const TOWER_BASE := 345.0
## The portrait grid, arcade-fighter style: one square tile per fighter with a
## live head-and-shoulders portrait in it (the HUD lifebar recipe), and a
## coloured cursor frame per player over the one they are on.
const TILE := 50.0
const TILE_GAP := 6.0
const TILE_Y := 300.0
const P_COLORS := [Color("3d8bff"), Color("ff4a3d")]
var tiles: Array[FighterRenderer] = []
var cursors: Node2D


func _ready() -> void:
	# Open on the fighter each player picked last time.
	for i in 2:
		var at := GameState.CHARACTERS.find(str(Settings.last_chars[i]))
		if at >= 0:
			slots[i]["char"] = at
	for i in 2:
		var r := FighterRenderer.new()
		r.base_scale = 1.5
		r.facing = 1 if i == 0 else -1
		r.position = Vector2(150 if i == 0 else 490, 330)
		add_child(r)
		chibis.append(r)
	_build_tiles()
	if _arcade():
		_build_tower()
	_refresh_chibis()
	# The phone is already holding a controller. Waiting for "press L to join"
	# made the arrows do nothing, which is the whole screen.
	_ensure_touch_player()


func tile_center(i: int) -> Vector2:
	var n := GameState.CHARACTERS.size()
	return Vector2(320.0 + (i - (n - 1) * 0.5) * (TILE + TILE_GAP), TILE_Y)


func _build_tiles() -> void:
	var h := TILE * 0.5
	for i in GameState.CHARACTERS.size():
		var clip := Node2D.new()
		clip.position = tile_center(i)
		clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		clip.draw.connect(func() -> void:
			clip.draw_rect(Rect2(-h, -h, TILE, TILE), Color("2a1f4a"))
			clip.draw_rect(Rect2(-h, -h, TILE, TILE * 0.5), Color("4a3a7a")))
		add_child(clip)
		var r := FighterRenderer.new()
		r.head_only = true
		r.setup(GameState.make_character(GameState.CHARACTERS[i]))
		r.base_scale = 0.95
		r.facing = 1
		r.position = Vector2(-4, 44)
		clip.add_child(r)
		tiles.append(r)
	# The cursor frames draw over the tiles, so they get their own node.
	cursors = Node2D.new()
	cursors.draw.connect(_draw_cursors)
	add_child(cursors)


## A frame per player on the tile they are pointing at, in their colour,
## with a "1P" / "2P" tag (CPU when it is the computer's pick). Two players on
## one tile take turns on top, so both stay visible.
func _draw_cursors() -> void:
	var h := TILE * 0.5
	for i in tiles.size():
		cursors.draw_rect(Rect2(tile_center(i) - Vector2(h, h), Vector2(TILE, TILE)), Color(0.05, 0.03, 0.1), false, 2.0)
	var order := [0, 1] if int(t * 4.0) % 2 == 0 else [1, 0]
	for i: int in order:
		if i == 1 and _arcade():
			continue
		var s: Dictionary = slots[i]
		if s["dev"] == Controls.NONE and not (_cpu() and i == 1):
			continue
		var c := tile_center(int(s["char"]))
		var col: Color = P_COLORS[i]
		var grow := 3.0 + (0.0 if s["ready"] else sin(t * 8.0) * 1.0)
		cursors.draw_rect(Rect2(c - Vector2(h, h), Vector2(TILE, TILE)).grow(grow), col, false, 3.0)
		var tag := ("%dP" % (i + 1)) if not (_cpu() and i == 1) else "CPU"
		var ty := c.y - h - 12.0 if i == 0 else c.y + h + 12.0
		cursors.draw_rect(Rect2(c.x - 14.0, ty - 7.0, 28.0, 14.0), col)
		UI.text(cursors, Vector2(c.x, ty + 5.0), tag, 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3, Color(0.05, 0.03, 0.1))


func _cpu() -> bool:
	return GameState.mode == "cpu"


func _arcade() -> bool:
	return GameState.mode == "arcade"


func _refresh_chibis() -> void:
	for i in 2:
		var id: String = GameState.CHARACTERS[slots[i]["char"]]
		chibis[i].setup(GameState.make_character(id), i == 1 and slots[0]["char"] == slots[1]["char"])
		chibis[i].base_scale = 1.5 * chibis[i].def.size
	# Arcade is a solo run: hide the opponent chibi, so the right side is the
	# ladder rather than a fighter the player never picked.
	chibis[1].visible = not _arcade()
	if not tower.is_empty():
		_refresh_tower()

func _process(delta: float) -> void:
	t += delta
	if start_timer >= 0.0:
		start_timer -= delta
		if start_timer < 0.0:
			_start_fight()
	else:
		_handle_input()
	if _pulse != 0:
		Controls.set_touch(Controls.touch_mask & ~_pulse)
		_pulse = 0
	for i in 2:
		var r := chibis[i]
		r.t = t * 60.0
		var ready: bool = slots[i]["ready"] or (_cpu() and i == 1 and cpu_step >= 2)
		r.prop = r.def.win_prop if ready else ""
		r.expr = "happy" if ready else "normal"
		r.update_pose(r.def.pose("intro" if ready else "idle", {"lean": 6 + sin(t * 3.0 + i) * 2.0}), 0.15)
	for k in tiles.size():
		var tr := tiles[k]
		tr.t = t * 60.0
		var on: bool = slots[0]["char"] == k or (not _arcade() and slots[1]["char"] == k)
		tr.expr = "happy" if on else "normal"
		tr.update_pose(tr.def.pose("idle"), 1.0)
	cursors.queue_redraw()
	# The arcade ladder preview: same idle pose, kept fresh per frame.
	for r in tower:
		r.t = t * 60.0
		r.update_pose(r.def.pose("idle"), 1.0)
	queue_redraw()


func _handle_input() -> void:
	# Join.
	for dev in Controls.devices():
		if _slot_of(dev) >= 0:
			continue
		if Controls.just_pressed(dev, Controls.LIGHT | Controls.START):
			for i in (1 if (_cpu() or _arcade()) else 2):
				if slots[i]["dev"] == Controls.NONE:
					slots[i]["dev"] = dev
					Sfx.play("confirm")
					return
		if Controls.just_pressed(dev, Controls.HEAVY) and slots[0]["dev"] == Controls.NONE and slots[1]["dev"] == Controls.NONE:
			GameState.goto("title")
			return
	if _arcade():
		_handle_arcade_mode()
		return
	if _cpu():
		_handle_cpu_mode()
		return
	for i in 2:
		var s: Dictionary = slots[i]
		var dev: int = s["dev"]
		if dev == Controls.NONE:
			continue
		if not s["ready"]:
			_change_char(i, dev)
			if Controls.just_pressed(dev, Controls.LIGHT | Controls.START):
				s["ready"] = true
				Sfx.play("confirm")
			elif Controls.just_pressed(dev, Controls.HEAVY):
				if dev == Controls.TOUCH:
					GameState.goto("title")
				else:
					s["dev"] = Controls.NONE
					Sfx.play("select")
		elif Controls.just_pressed(dev, Controls.HEAVY):
			s["ready"] = false
			Sfx.play("select")
	if slots[0]["ready"] and slots[1]["ready"]:
		start_timer = 0.8


## Arcade: one player, one pick. The rest of the roster becomes the ladder, so
## there is no CPU fighter to choose and no difficulty step.
func _handle_arcade_mode() -> void:
	var dev: int = slots[0]["dev"]
	if dev == Controls.NONE:
		return
	_change_char(0, dev)
	if Controls.just_pressed(dev, Controls.LIGHT | Controls.START):
		slots[0]["ready"] = true
		Sfx.play("confirm")
		start_timer = 0.8
	elif Controls.just_pressed(dev, Controls.HEAVY):
		slots[0]["dev"] = Controls.NONE
		Sfx.play("select")


func _handle_cpu_mode() -> void:
	var dev: int = slots[0]["dev"]
	if dev == Controls.NONE:
		return
	var ok := Controls.just_pressed(dev, Controls.LIGHT | Controls.START)
	var back := Controls.just_pressed(dev, Controls.HEAVY)
	match cpu_step:
		0:
			_change_char(0, dev)
			if ok:
				slots[0]["ready"] = true
				cpu_step = 1
			elif back:
				if dev == Controls.TOUCH:
					GameState.goto("title")
				else:
					slots[0]["dev"] = Controls.NONE
		1:
			_change_char(1, dev)
			if ok:
				cpu_step = 2
			elif back:
				slots[0]["ready"] = false
				cpu_step = 0
		2:
			if Controls.just_pressed(dev, Controls.LEFT):
				GameState.cpu_level = posmod(GameState.cpu_level - 1, GameState.CPU_LEVELS.size())
				Sfx.play("select")
			if Controls.just_pressed(dev, Controls.RIGHT):
				GameState.cpu_level = posmod(GameState.cpu_level + 1, GameState.CPU_LEVELS.size())
				Sfx.play("select")
			if ok:
				start_timer = 0.8
			elif back:
				cpu_step = 1
	if ok or back:
		Sfx.play("confirm" if ok else "select")


func _change_char(i: int, dev: int) -> void:
	var n := GameState.CHARACTERS.size()
	var d := 0
	if Controls.just_pressed(dev, Controls.LEFT) or Controls.just_pressed(dev, Controls.UP):
		d = -1
	elif Controls.just_pressed(dev, Controls.RIGHT) or Controls.just_pressed(dev, Controls.DOWN):
		d = 1
	if d != 0:
		slots[i]["char"] = posmod(slots[i]["char"] + d, n)
		Sfx.play("select")
		_refresh_chibis()


## The phone player is slot 0. A gamepad can still take the empty seat.
func _ensure_touch_player() -> void:
	if Controls.phone and slots[0]["dev"] == Controls.NONE:
		slots[0]["dev"] = Controls.TOUCH


## Which side the buttons are choosing right now. -1 when nobody is picking.
func _active_column() -> int:
	if _cpu():
		return 0 if cpu_step == 0 else 1
	if slots[0]["dev"] == Controls.TOUCH and not slots[0]["ready"]:
		return 0
	return -1


## Bit a tap on the active name stands for. Left of the name is the previous
## fighter, right is the next, the name itself confirms. The pad and L sit
## below this band, so a thumb on a button is not also a tap on the picture.
func column_bit(point: Vector2) -> int:
	var col := _active_column()
	if col < 0:
		return 0
	var cx := 150.0 if col == 0 else 490.0
	var row := Rect2(cx - 140.0, 62.0, 280.0, 80.0)
	if not row.has_point(point):
		return 0
	var rel := point.x - cx
	if rel < -40.0:
		return Controls.LEFT
	if rel > 40.0:
		return Controls.RIGHT
	return Controls.LIGHT


## A tap on the name is the same press as the glass button, held for one poll.
func _input(event: InputEvent) -> void:
	if start_timer >= 0.0:
		return
	var at := _press_point(event)
	if at.x < 0.0:
		return
	_ensure_touch_player()
	var bit := column_bit(at)
	if bit == 0:
		return
	_pulse = bit
	Controls.set_touch(Controls.touch_mask | bit)
	get_viewport().set_input_as_handled()


func _press_point(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch:
		var tap := event as InputEventScreenTouch
		if tap.pressed:
			Controls.adopt_touch()
			if Controls.phone:
				return tap.position
	elif Controls.phone and event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			return click.position
	return Vector2(-1, -1)


func _slot_of(dev: int) -> int:
	for i in 2:
		if slots[i]["dev"] == dev:
			return i
	return -1


func _start_fight() -> void:
	GameState.devices = [slots[0]["dev"], slots[1]["dev"]]
	Settings.last_chars = [GameState.CHARACTERS[slots[0]["char"]], Settings.last_chars[1] if _arcade() else GameState.CHARACTERS[slots[1]["char"]]]
	Settings.save_settings()
	if _arcade():
		GameState.start_arcade(GameState.CHARACTERS[slots[0]["char"]])
		GameState.goto("arcade")
		return
	GameState.chars = [GameState.CHARACTERS[slots[0]["char"]], GameState.CHARACTERS[slots[1]["char"]]]
	GameState.begin_match()


func _draw() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 320, 360), Color("12306e"), Color("3b7be0"))
	UI.gradient_rect(self, Rect2(320, 0, 320, 360), Color("3a1261"), Color("a45be0"))
	draw_colored_polygon(PackedVector2Array([Vector2(300, 0), Vector2(340, 0), Vector2(340, 360), Vector2(300, 360)]), Color(0, 0, 0, 0.25))
	UI.title(self, Vector2(320, 32), "SELECT YOUR FIGHTER", 24, Color(1, 0.9, 0.3))
	# A spotlight on the floor under each big fighter.
	for i in 2:
		if i == 1 and _arcade():
			continue
		var x := 150.0 if i == 0 else 490.0
		draw_colored_polygon(FighterRenderer.ellipse_pts(Vector2(x, 332), 70, 10), Color(0, 0, 0, 0.22))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 20, 0), Vector2(x + 20, 0), Vector2(x + 80, 332), Vector2(x - 80, 332)]), Color(1, 1, 0.85, 0.06))
	for i in 2:
		_draw_slot(i)
	if start_timer >= 0.0:
		UI.text(self, Vector2(320, 250), "GET READY!", 22, Color.WHITE)
	var hint := "LEFT / RIGHT: choose     L: confirm     H: back"
	if Controls.phone:
		hint = "ARROWS or tap the name     L: confirm     H: back"
	UI.text(self, Vector2(320, 352), hint, 13, Color(1, 1, 1, 0.8))


func _draw_slot(i: int) -> void:
	if _arcade() and i == 1:
		_draw_arcade_panel()
		return
	var s: Dictionary = slots[i]
	var cx := 150.0 if i == 0 else 490.0
	var def := chibis[i].def
	var is_cpu := _cpu() and i == 1
	var label := "PLAYER %d" % (i + 1) if not is_cpu else "CPU"
	UI.text(self, Vector2(cx, 60), label, 16, Color(1, 1, 1, 0.9))
	var choosing: bool = (not s["ready"] and s["dev"] != Controls.NONE and not is_cpu) or (is_cpu and cpu_step == 1)
	var name_text: String = ("<  %s  >" % def.display) if choosing else def.display
	UI.text(self, Vector2(cx, 90), name_text, 26, Color(1, 0.95, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 8, Color(0.1, 0.05, 0.2))
	UI.text(self, Vector2(cx, 110), "Likes: " + def.likes, 12, Color(1, 1, 1, 0.9))
	var status := ""
	var col := Color.WHITE
	if is_cpu:
		if cpu_step < 1:
			status = "waiting for player 1..."
		elif cpu_step == 1:
			status = "Player 1: pick the CPU fighter"
		else:
			status = "Difficulty:  <  %s  >" % GameState.CPU_LEVELS[GameState.cpu_level]
			col = Color(1, 0.85, 0.3)
	elif s["dev"] == Controls.NONE:
		if Controls.phone and i == 1:
			status = "PLUG IN A GAMEPAD"
		else:
			status = "PRESS  L  TO JOIN" if int(t * 2.0) % 2 == 0 else ""
		col = Color(1, 0.9, 0.3)
	elif s["ready"]:
		status = "READY!"
		col = Color(0.5, 1, 0.5)
	if status != "":
		UI.text(self, Vector2(cx, 142), status, 16, col)
	if s["dev"] != Controls.NONE and not is_cpu:
		UI.text(self, Vector2(cx, 344), Controls.device_name(s["dev"]), 10, Color(1, 1, 1, 0.7))


## The right side of the arcade select screen: the run's tower, previewed from
## the fighter currently highlighted. The boss is a "???" — that is the point.
func _draw_arcade_panel() -> void:
	var cx := TOWER_X
	var pick: String = GameState.CHARACTERS[slots[0]["char"]]
	UI.text(self, Vector2(cx, 60), "ARCADE", 16, Color(1, 1, 1, 0.9))
	UI.text(self, Vector2(cx, 90), "THE TOWER", 26, Color(1, 0.95, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 8, Color(0.1, 0.05, 0.2))
	UI.text(self, Vector2(cx, 112), "Beat the whole roster...", 12, Color(1, 1, 1, 0.9))
	UI.text(self, Vector2(cx, 128), "...then someone is waiting.", 12, Color(1, 0.8, 0.95))
	UI.text(self, Vector2(cx, 158), "OPPONENTS", 10, Color(1, 0.8, 0.95), HORIZONTAL_ALIGNMENT_CENTER, 3)
	var n := GameState.CHARACTERS.size()
	var h := _tower_block_h()
	var left := TOWER_X - TOWER_W * 0.5
	var rad := h * 0.5 - 3.0
	var names: Array[String] = []
	for id in GameState.CHARACTERS:
		if id != pick:
			names.append(GameState.make_character(id).display)
	# The pennant crowns the tower, the same grammar as the big screen. (The
	# base slab is dropped here: the select screen's hint text sits just below
	# and a full-width base would paint over it.)
	var top := _tower_y(n - 1) - h * 0.5
	draw_line(Vector2(TOWER_X, top), Vector2(TOWER_X, top - 11.0), Color(0.62, 0.55, 0.9, 0.5), 2.0)
	var fl := Vector2(TOWER_X, top - 11.0)
	draw_colored_polygon(PackedVector2Array([fl, fl + Vector2(9.0, 3.0), fl + Vector2(0.0, 6.0)]), Color(1, 0.85, 0.35))
	for i in n:
		var boss := i == n - 1
		var cy := _tower_y(i)
		var rect := Rect2(left, cy - h * 0.5, TOWER_W, h)
		var fill := Color("201636") if boss else Color("443469")
		draw_rect(rect, fill)
		draw_rect(Rect2(left + 2.0, rect.position.y + 1.0, TOWER_W - 4.0, 2.0), fill.lightened(0.16))
		draw_rect(Rect2(left + 2.0, rect.end.y - 3.0, TOWER_W - 4.0, 2.0), fill.darkened(0.3))
		draw_rect(rect, Color(0.62, 0.55, 0.9, 0.5), false, 2.0)
		if boss:
			# A faceless "???" cell, painted in the same pass so the disc and
			# the mark stay in the same order as the big tower's marks node.
			var dc := Vector2(left + rad + 6.0, cy)
			draw_circle(dc, rad, Color("1e1435"))
			draw_circle(Vector2(dc.x, dc.y - rad * 0.35), rad * 0.92, Color("33255c"))
			UI.text(self, dc + Vector2(0.0, 6.0), "???", 16, Color(1, 0.4, 0.5),
				HORIZONTAL_ALIGNMENT_CENTER, 3, Color(0.3, 0.0, 0.1))
		var name := "???" if boss else names[i]
		var col := Color(1, 0.4, 0.5) if boss else Color(1, 1, 1, 0.85)
		var nx := left + rad * 2.0 + 12.0 + (TOWER_W - (rad * 2.0 + 12.0)) * 0.5
		UI.text(self, Vector2(nx, cy + 4.0), name, 11, col, HORIZONTAL_ALIGNMENT_CENTER, 3,
			Color(0.07, 0.05, 0.12))


## Build one portrait slot per non-boss rung. The boss crowns the tower as a
## drawn "???" cell, so it never needs a renderer of its own.
func _build_tower() -> void:
	var n := GameState.CHARACTERS.size() - 1
	for i in n:
		tower.append(_tower_disc(i))


## Height of one mini block. The column stands on TOWER_BASE and compresses
## if a bigger roster ever needs the space.
func _tower_block_h() -> float:
	var n := GameState.CHARACTERS.size()
	return clampf(200.0 / float(n), 22.0, 36.0)


## Centre of rung i, bottom to top.
func _tower_y(i: int) -> float:
	return TOWER_BASE - _tower_block_h() * (float(i) + 0.5)


## The HUD portrait recipe, scaled down: a clipping disc with a dark backing
## and a `head_only` renderer inside, sized so the face fills the disc.
func _tower_disc(i: int) -> FighterRenderer:
	var h := _tower_block_h()
	var rad := h * 0.5 - 3.0
	var s := rad / 20.0
	var clip := Node2D.new()
	clip.position = Vector2(TOWER_X - TOWER_W * 0.5 + rad + 6.0, _tower_y(i))
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip.draw.connect(func() -> void:
		clip.draw_circle(Vector2.ZERO, rad, Color("1e1435"), true, -1.0, true)
		clip.draw_circle(Vector2(0.0, -rad * 0.35), rad * 0.92, Color("33255c"), true, -1.0, true))
	add_child(clip)
	var p := FighterRenderer.new()
	p.head_only = true
	p.base_scale = s
	p.facing = -1
	p.position = Vector2(0.0, 43.0 * s)
	clip.add_child(p)
	return p


## Re-point every portrait at the current ladder's occupants. The ladder is
## the roster minus whoever is picked, so the pick drops out and the rest
## shift up as the player cycles.
func _refresh_tower() -> void:
	var pick: String = GameState.CHARACTERS[slots[0]["char"]]
	var j := 0
	for id in GameState.CHARACTERS:
		if id == pick:
			continue
		tower[j].setup(GameState.make_character(id))
		j += 1
