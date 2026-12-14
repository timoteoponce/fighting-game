class_name PartyScreen
extends Node2D
## FIGHT WITH FRIENDS: one screen, three pages, picked by `GameState.party_stage`.
##   lobby     - up to four players join with their own pad (or keyboard half),
##               pick a fighter and get ready; then PARTY CUP or QUICK MATCH.
##   standings - the cup table and who fights next.
##   podium    - the top three on a podium, confetti, and the champion's sticker.

const SLOT_X := [80.0, 240.0, 400.0, 560.0]
const MODES := ["PARTY CUP", "QUICK MATCH"]

var t := 0.0
## Lobby seats: {"dev", "char" (roster index), "ready"}.
var seats: Array = []
var lobby_r: Array[FighterRenderer] = []
var mode_i := 0
var heads: Array[FighterRenderer] = []
var podium_r: Array[FighterRenderer] = []
var confetti: Array = []
var _went := false
var _new_champ := false


func _ready() -> void:
	match GameState.party_stage:
		"standings":
			_build_heads()
		"podium":
			_build_podium()
		_:
			GameState.party_stage = "lobby"


func _process(delta: float) -> void:
	t += delta
	match GameState.party_stage:
		"lobby":
			_lobby_input()
			for i in lobby_r.size():
				var r := lobby_r[i]
				r.t = t * 60.0
				var ready: bool = seats[i]["ready"]
				r.expr = "happy" if ready else "normal"
				r.update_pose(r.def.pose("intro" if ready else "idle", {"lean": 5 + sin(t * 3.0 + i) * 2.0}), 0.15)
		"standings":
			for r in heads:
				r.t = t * 60.0
				r.update_pose(r.def.pose("idle"), 1.0)
			if not _went and t > 0.4 and Controls.any_just_pressed(Controls.LIGHT | Controls.START) != Controls.NONE:
				_went = true
				Sfx.play("confirm")
				GameState.party_setup_bout()
				GameState.begin_match()
		"podium":
			for i in podium_r.size():
				var r := podium_r[i]
				r.t = t * 60.0
				r.expr = "win" if i == 0 else "happy"
				r.update_pose(r.def.pose("win" if i == 0 else "intro", {"lean": 6 + sin(t * 2.5 + i) * 3.0}), 0.15)
			for c in confetti:
				c[0] += c[1] * delta
				c[1].y += 60.0 * delta
				if c[0].y > 380.0:
					c[0] = Vector2(randf_range(0, 640), -10)
					c[1] = Vector2(randf_range(-30, 30), randf_range(40, 120))
			if not _went and t > 1.5 and Controls.any_just_pressed(Controls.LIGHT | Controls.START) != Controls.NONE:
				_went = true
				Sfx.play("confirm")
				GameState.party_stage = "lobby"
				GameState.goto("title")
	queue_redraw()


# --- Lobby -----------------------------------------------------------------------

func _seat_of(dev: int) -> int:
	for i in seats.size():
		if seats[i]["dev"] == dev:
			return i
	return -1


func _all_ready() -> bool:
	if seats.size() < 2:
		return false
	for s in seats:
		if not s["ready"]:
			return false
	return true


func _modes() -> Array:
	return MODES if seats.size() == 2 else ["PARTY CUP"]


func _lobby_input() -> void:
	if _went:
		return
	var n := GameState.CHARACTERS.size()
	for dev in Controls.devices():
		var i := _seat_of(dev)
		if i < 0:
			if Controls.just_pressed(dev, Controls.LIGHT | Controls.START) and seats.size() < 4:
				join(dev)
			elif Controls.just_pressed(dev, Controls.HEAVY) and seats.is_empty():
				_went = true
				Sfx.play("select")
				GameState.goto("title")
				return
			continue
		var s: Dictionary = seats[i]
		if not s["ready"]:
			var d := 0
			if Controls.just_pressed(dev, Controls.LEFT):
				d = -1
			elif Controls.just_pressed(dev, Controls.RIGHT):
				d = 1
			if d != 0:
				s["char"] = posmod(int(s["char"]) + d, n)
				Sfx.play("select")
				_refresh_seat(i)
			if Controls.just_pressed(dev, Controls.LIGHT | Controls.START):
				s["ready"] = true
				Sfx.play("confirm")
			elif Controls.just_pressed(dev, Controls.HEAVY):
				leave(i)
				return
		else:
			if Controls.just_pressed(dev, Controls.HEAVY):
				s["ready"] = false
				Sfx.play("select")
			elif _all_ready():
				var modes := _modes()
				if Controls.just_pressed(dev, Controls.LEFT) or Controls.just_pressed(dev, Controls.RIGHT):
					mode_i = posmod(mode_i + 1, modes.size())
					Sfx.play("select")
				elif Controls.just_pressed(dev, Controls.LIGHT | Controls.START):
					start(modes[clampi(mode_i, 0, modes.size() - 1)])
					return


## A new player takes the next seat, on the fighter they last used if any.
func join(dev: int) -> void:
	var i := seats.size()
	var at := -1
	if i < 2:
		at = GameState.CHARACTERS.find(str(Settings.last_chars[i]))
	if at < 0:
		at = i % GameState.CHARACTERS.size()
	seats.append({"dev": dev, "char": at, "ready": false})
	var r := FighterRenderer.new()
	r.facing = 1 if i % 2 == 0 else -1
	r.position = Vector2(SLOT_X[i], 268)
	add_child(r)
	lobby_r.append(r)
	_refresh_seat(i)
	Sfx.play("confirm")


func leave(i: int) -> void:
	seats.remove_at(i)
	lobby_r[i].queue_free()
	lobby_r.remove_at(i)
	for k in lobby_r.size():
		lobby_r[k].position.x = SLOT_X[k]
		lobby_r[k].facing = 1 if k % 2 == 0 else -1
	mode_i = 0
	Sfx.play("select")


func _refresh_seat(i: int) -> void:
	var d := GameState.make_character(GameState.CHARACTERS[seats[i]["char"]])
	lobby_r[i].setup(d)
	lobby_r[i].base_scale = 1.25 * d.size


func start(which: String) -> void:
	_went = true
	Sfx.play("confirm")
	var players := []
	for s in seats:
		players.append({"dev": s["dev"], "char": GameState.CHARACTERS[s["char"]]})
	Settings.last_chars = [players[0]["char"], players[1]["char"]]
	Settings.save_settings()
	if which == "QUICK MATCH":
		GameState.mode = "vs"
		GameState.chars = [players[0]["char"], players[1]["char"]]
		GameState.devices = [players[0]["dev"], players[1]["dev"]]
		GameState.begin_match()
		return
	GameState.start_party(players)
	GameState.party_setup_bout()
	GameState.begin_match()


# --- Standings and podium ------------------------------------------------------------

func _build_heads() -> void:
	for p in GameState.party_players:
		var r := FighterRenderer.new()
		r.setup(GameState.make_character(str(p["char"])))
		r.head_only = true
		r.base_scale = 0.75
		r.facing = 1
		add_child(r)
		heads.append(r)


func _build_podium() -> void:
	var order := GameState.party_table()
	var spots := [Vector2(320, 232), Vector2(170, 262), Vector2(470, 282)]
	for k in mini(3, order.size()):
		var p: Dictionary = GameState.party_players[order[k]]
		var r := FighterRenderer.new()
		var d := GameState.make_character(str(p["char"]))
		r.setup(d)
		r.base_scale = 1.4 * d.size
		r.facing = 1 if k != 2 else -1
		r.position = spots[k]
		r.prop = d.win_prop if k == 0 else ""
		add_child(r)
		podium_r.append(r)
	for i in 60:
		confetti.append([Vector2(randf_range(0, 640), randf_range(-360, 0)), Vector2(randf_range(-30, 30), randf_range(40, 120)), i])
	_new_champ = Closet.award("party_champ")
	Sfx.play_jingle()


func _draw() -> void:
	match GameState.party_stage:
		"standings":
			_draw_standings()
		"podium":
			_draw_podium()
		_:
			_draw_lobby()


func _draw_lobby() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("0f2a6e"), Color("2a7bd8"))
	var ink := Color(0.05, 0.03, 0.1)
	UI.title(self, Vector2(320, 42), "FIGHT WITH FRIENDS", 30, Color("ffd23f"))
	UI.text(self, Vector2(320, 64), "Everyone press L on your own controller to join (2 to 4 players)", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	for i in 4:
		var x: float = SLOT_X[i]
		var col: Color = GameState.PARTY_COLORS[i]
		var card := Rect2(x - 72, 80, 144, 220)
		draw_rect(card, Color(col, 0.18))
		draw_rect(card, Color(col, 0.9), false, 3.0)
		UI.text(self, Vector2(x, 100), "P%d" % (i + 1), 18, col, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
		if i >= seats.size():
			if int(t * 2.0) % 2 == 0:
				UI.text(self, Vector2(x, 196), "PRESS L", 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
				UI.text(self, Vector2(x, 214), "TO JOIN", 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
			continue
		var s: Dictionary = seats[i]
		var d := lobby_r[i].def
		var name := d.display if s["ready"] else "<  %s  >" % d.display
		UI.text(self, Vector2(x, 122), name, 15, Color(1, 0.95, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
		UI.text(self, Vector2(x, 292), "READY!" if s["ready"] else Controls.device_name(s["dev"]).get_slice(":", 0), 13 if s["ready"] else 10,
				Color(0.5, 1, 0.5) if s["ready"] else Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	if _all_ready():
		var modes := _modes()
		var w := 180.0
		for k in modes.size():
			var x := 320.0 + (k - (modes.size() - 1) * 0.5) * (w + 16.0)
			UI.big_button(self, Rect2(x - w * 0.5, 308, w, 30), modes[k], Color("ffb21f") if k == 0 else Color("2fae4a"), k == mode_i, t, 16)
		UI.text(self, Vector2(320, 354), "LEFT / RIGHT: choose     L: GO!     H: not ready", 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	else:
		UI.text(self, Vector2(320, 334), "LEFT / RIGHT: fighter     L: ready     H: leave", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)


func _draw_standings() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("1a0f3a"), Color("2a5ab8"))
	var ink := Color(0.05, 0.03, 0.1)
	UI.title(self, Vector2(320, 44), "PARTY CUP", 32, Color("ffd23f"))
	UI.text(self, Vector2(320, 66), "FIGHT %d OF %d" % [GameState.party_index + 1, GameState.party_bouts.size()], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	var order := GameState.party_table()
	for row in order.size():
		var i: int = order[row]
		var y := 100.0 + row * 34.0
		var col: Color = GameState.PARTY_COLORS[i]
		draw_rect(Rect2(150, y - 14, 340, 30), Color(col, 0.25))
		draw_rect(Rect2(150, y - 14, 6, 30), col)
		UI.text(self, Vector2(172, y + 7), "%d." % (row + 1), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 4, ink)
		heads[i].position = Vector2(212, y + 18)
		var d := heads[i].def
		UI.text(self, Vector2(240, y + 7), "P%d  %s" % [i + 1, d.display], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 4, ink, UI.arcade_font())
		UI.text(self, Vector2(475, y + 7), "%d pts" % GameState.party_points[i], 15, Color("ffd23f"), HORIZONTAL_ALIGNMENT_RIGHT, 4, ink)
	var b := GameState.party_bout()
	var y2 := 100.0 + order.size() * 34.0 + 30.0
	var p0: Dictionary = GameState.party_players[b[0]]
	var p1: Dictionary = GameState.party_players[b[1]]
	var n0 := GameState.make_character(str(p0["char"])).display
	var n1 := GameState.make_character(str(p1["char"])).display
	UI.text(self, Vector2(320, y2), "NEXT:  P%d %s   VS   P%d %s" % [b[0] + 1, n0, b[1] + 1, n1], 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5, ink, UI.arcade_font())
	if int(t * 2.0) % 2 == 0:
		UI.text(self, Vector2(320, 340), "L / START: FIGHT!", 16, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())


func _draw_podium() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("3a1a5a"), Color("ff8ab8"))
	var ink := Color(0.05, 0.03, 0.1)
	var order := GameState.party_table()
	var champ: int = order[0]
	UI.title(self, Vector2(320, 44), "PARTY CHAMPION!", 32, Color("ffd23f"))
	UI.text(self, Vector2(320, 68), "P%d  %s" % [champ + 1, podium_r[0].def.display], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
	var blocks := [[Vector2(320, 232), 1, Color("ffd23f")], [Vector2(170, 262), 2, Color("c8cfe0")], [Vector2(470, 282), 3, Color("d8925a")]]
	for k in mini(3, order.size()):
		var top: Vector2 = blocks[k][0]
		var col: Color = blocks[k][2]
		var r := Rect2(top.x - 62, top.y, 124, 360 - top.y)
		draw_rect(r.grow(2), ink)
		UI.gradient_rect(self, r, col, col.darkened(0.35))
		UI.title(self, Vector2(top.x, top.y + 44), str(blocks[k][1]), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, ink)
		UI.text(self, Vector2(top.x, top.y + 66), "%d pts" % GameState.party_points[order[k]], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	for c in confetti:
		var cc: Color = GameState.PARTY_COLORS[int(c[2]) % 4]
		draw_rect(Rect2(c[0], Vector2(4, 3)), cc)
	if _new_champ:
		StickerBook.draw_sticker(self, Vector2(580, 110), 22.0, Closet.sticker_info("party_champ"), true, maxf(0.0, 1.0 - t))
		UI.text(self, Vector2(580, 82), "NEW STICKER!", 11, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, 3, ink)
	if t > 1.5 and int(t * 2.0) % 2 == 0:
		UI.text(self, Vector2(320, 100), "L: DONE", 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
