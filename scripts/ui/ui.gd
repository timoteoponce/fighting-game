class_name UI
extends RefCounted
## Shared text and shape drawing helpers.

static var _arcade: FontVariation


## Chunky bold italic version of the built-in font, for arcade-style text.
static func arcade_font() -> Font:
	if _arcade == null:
		_arcade = FontVariation.new()
		_arcade.base_font = ThemeDB.fallback_font
		_arcade.variation_embolden = 1.0
		_arcade.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
		_arcade.spacing_glyph = 1
	return _arcade


static func text(ci: CanvasItem, pos: Vector2, s: String, size := 16, col := Color.WHITE,
		align := HORIZONTAL_ALIGNMENT_CENTER, outline := 4, ocol := Color(0.05, 0.03, 0.1), font: Font = null) -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var p := Vector2(x, pos.y)
	if outline > 0:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, ocol)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Big arcade title text: drop shadow, thick outline, bold italic.
static func title(ci: CanvasItem, pos: Vector2, s: String, size := 32, col := Color(1, 0.9, 0.25),
		align := HORIZONTAL_ALIGNMENT_CENTER, ocol := Color(0.55, 0.05, 0.15)) -> void:
	var f := arcade_font()
	var o := maxi(4, size / 5)
	text(ci, pos + Vector2(size * 0.06, size * 0.08), s, size, Color(0, 0, 0, 0.6), align, o + 2, Color(0, 0, 0, 0.6), f)
	text(ci, pos, s, size, col, align, o, ocol, f)


static func gradient_rect(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## Vertical gradient quad (any 4 points: top-left, top-right, bottom-right, bottom-left).
static func gradient_quad(ci: CanvasItem, pts: PackedVector2Array, top: Color, bottom: Color) -> void:
	ci.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


## Parallelogram slanted by `skew` pixels (MvC-style bars).
static func slant(r: Rect2, skew: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(skew, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(skew, 0), Vector2(r.position.x, r.end.y)])


static func menu(ci: CanvasItem, items: Array, idx: int, center: Vector2, size := 18, spacing := 28) -> void:
	for i in items.size():
		var y := center.y + i * spacing
		var sel := i == idx
		if sel:
			gradient_quad(ci, slant(Rect2(center.x - 140, y - size - 3, 280, size + 12), 10.0), Color(1, 0.35, 0.6, 0.85), Color(0.6, 0.1, 0.4, 0.85))
		text(ci, Vector2(center.x, y), items[i], size, Color(1, 0.95, 0.4) if sel else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5, Color(0.05, 0.03, 0.1), arcade_font())


## Row under `point`, or -1. The band is the highlight `menu()` draws, grown a
## little so a finger on the letters still counts. Where two bands overlap, the
## higher row wins. Wide enough for the longest caption, and short of the
## on-screen L button.
static func menu_index_at(items: Array, point: Vector2, center: Vector2, size := 18, spacing := 28) -> int:
	for i in items.size():
		var y := center.y + float(i) * spacing
		var row := Rect2(center.x - 150.0, y - float(size) - 6.0, 300.0, float(size) + 16.0)
		if row.has_point(point):
			return i
	return -1


## A big, chunky menu button: a slanted slab with a darker lip underneath and a
## bold label. The selected one is lifted, brightened and gently pulsing, so a
## kid on the couch can see which one L will press. `t` is seconds, for the pulse.
static func big_button(ci: CanvasItem, r: Rect2, label: String, col: Color, selected: bool, t := 0.0, size := 24) -> void:
	var lift := 0.0
	var grow := 0.0
	if selected:
		lift = -3.0
		grow = 3.0 + sin(t * 6.0) * 1.5
	var box := r.grow(grow)
	box.position.y += lift
	var skew := minf(12.0, box.size.y * 0.25)
	var lip := 5.0
	# Ink outline, then the lip, then the face.
	ci.draw_colored_polygon(slant(box.grow(2.0), skew), Color(0.05, 0.03, 0.1))
	ci.draw_colored_polygon(slant(Rect2(box.position + Vector2(0, lip), box.size), skew), col.darkened(0.45))
	var face := Rect2(box.position, box.size - Vector2(0, lip * 0.4))
	var top := col.lightened(0.25 if selected else 0.05)
	var bottom := col if selected else col.darkened(0.2)
	gradient_quad(ci, slant(face, skew), top, bottom)
	# A shine stripe across the top third.
	var shine := Rect2(face.position + Vector2(skew * 0.6, 3), Vector2(face.size.x - skew * 1.2, face.size.y * 0.22))
	ci.draw_colored_polygon(slant(shine, skew * 0.3), Color(1, 1, 1, 0.22 if selected else 0.12))
	if selected:
		ci.draw_polyline(slant(box.grow(2.0), skew) + PackedVector2Array([slant(box.grow(2.0), skew)[0]]), Color(1, 0.95, 0.5), 2.0)
	var fcol := Color(1, 0.97, 0.6) if selected else Color(1, 1, 1, 0.92)
	text(ci, Vector2(box.get_center().x, box.get_center().y + size * 0.36 - lip * 0.2), label, size, fcol,
			HORIZONTAL_ALIGNMENT_CENTER, maxi(4, size / 4), Color(0.05, 0.03, 0.1), arcade_font())
