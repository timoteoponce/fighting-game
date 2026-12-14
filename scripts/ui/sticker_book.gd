class_name StickerBook
extends Node2D
## The sticker book: every sticker the family has earned, in a grid, with the
## ones still to win shown as grey "?" spaces. Reached from DRESS UP. Opening it
## clears the NEW! badge. `draw_sticker` is shared with the results screen and
## the party podium so a sticker looks the same everywhere.

const COLS := 5
const CELL := Vector2(116, 74)
const TOP := 78.0

var t := 0.0
var catalog: Array = []
var _fresh: Array = []


func _ready() -> void:
	catalog = Closet.sticker_catalog()
	_fresh = Closet.new_stickers.duplicate()
	Closet.new_stickers.clear()
	Closet.save_closet()


func _process(delta: float) -> void:
	t += delta
	if Controls.any_just_pressed(Controls.LIGHT | Controls.HEAVY | Controls.START) != Controls.NONE:
		Sfx.play("select")
		GameState.goto("closet")
	queue_redraw()


## One round, scalloped sticker: a coloured disc on a cream die-cut edge, a
## star, and the name on a ribbon under it. `earned` false draws the empty
## space waiting for it. `wobble` (0-1) adds a little "just stuck on" tilt.
static func draw_sticker(ci: CanvasItem, c: Vector2, r: float, info: Dictionary, earned: bool, wobble := 0.0, secret := false) -> void:
	ci.draw_set_transform(c, sin(wobble * 12.0) * 0.18 * wobble, Vector2.ONE * (1.0 + 0.25 * wobble))
	var ink := Color(0.05, 0.03, 0.1)
	if not earned:
		ci.draw_circle(Vector2.ZERO, r, Color(1, 1, 1, 0.08))
		ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(1, 1, 1, 0.3), 1.5, true)
		UI.text(ci, Vector2(0, r * 0.35), "?", int(r), Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, 0)
		if not secret:
			UI.text(ci, Vector2(0, r + 13.0), str(info["name"]), 10, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 3, ink)
		ci.draw_set_transform(Vector2.ZERO)
		return
	var col: Color = info["col"]
	var edge := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		edge.append(Vector2.from_angle(a) * (r + (1.5 if i % 2 == 0 else 0.0)))
	ci.draw_colored_polygon(edge, Color("f4ecd8"))
	ci.draw_polyline(edge + PackedVector2Array([edge[0]]), ink, 1.5, true)
	ci.draw_circle(Vector2.ZERO, r - 4.0, col)
	ci.draw_circle(Vector2(-r * 0.25, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.18))
	var star := FighterRenderer.star_pts(Vector2.ZERO, r * 0.55, r * 0.24, 5, -PI / 2.0)
	ci.draw_colored_polygon(star, Color("ffe680"))
	ci.draw_polyline(star + PackedVector2Array([star[0]]), ink, 1.2, true)
	UI.text(ci, Vector2(0, r + 13.0), str(info["name"]), 10, Color(1, 0.95, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 3, ink)
	ci.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), Color("3a1a5a"), Color("c0507a"))
	UI.title(self, Vector2(320, 46), "STICKER BOOK", 32, Color("ffd23f"))
	var have := 0
	for s: Dictionary in catalog:
		if Closet.stickers.has(s["id"]):
			have += 1
	UI.text(self, Vector2(320, 66), "%d of %d stickers" % [have, catalog.size()], 13, Color.WHITE)
	var rows := ceili(float(catalog.size()) / COLS)
	for i in catalog.size():
		var s: Dictionary = catalog[i]
		var row := i / COLS
		var col := i % COLS
		var n_in_row := mini(COLS, catalog.size() - row * COLS)
		var x := 320.0 + (col - (n_in_row - 1) * 0.5) * CELL.x
		var y := TOP + 24.0 + row * CELL.y
		var earned := Closet.stickers.has(s["id"])
		var w := 0.0
		if _fresh.has(s["id"]):
			w = 0.5 + 0.5 * sin(t * 5.0)
		draw_sticker(self, Vector2(x, y), 20.0, s, earned, w * 0.4, bool(s.get("secret", false)))
		# A little gift tag on stickers that unlock something in the closet.
		if Closet.unlock_name(s["id"]) != "":
			var g := Vector2(x - 19.0, y - 15.0)
			draw_rect(Rect2(g - Vector2(5, 5), Vector2(10, 9)).grow(1.2), Color(0.05, 0.03, 0.1))
			draw_rect(Rect2(g - Vector2(5, 5), Vector2(10, 9)), Color("2fae4a") if earned else Color("6a5c8a"))
			draw_line(g + Vector2(0, -5), g + Vector2(0, 4), Color("ffd23f"), 1.5)
			draw_line(g + Vector2(-5, -1), g + Vector2(5, -1), Color("ffd23f"), 1.5)
		if _fresh.has(s["id"]):
			UI.text(self, Vector2(x + 22.0, y - 16.0), "NEW!", 10, Color(1, 0.4, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 3, Color(0.05, 0.03, 0.1))
	if rows == 0:
		return
	UI.text(self, Vector2(320, 350), "Stickers with a gift unlock a new hat or face in the closet!     Any button: back", 12, Color(1, 1, 1, 0.85))
