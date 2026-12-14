class_name VsScreen
extends Node2D
## The face-off before every match: the two fighters slide in from either
## edge over their own colour, a big VS slams down between them with a shake,
## and the names, nicknames and the stage are announced. About two and a half
## seconds, then the fight; any button after the slam skips ahead.
## `GameState.begin_match` picked the stage and sent us here.

const LENGTH := 2.6
const SLAM_AT := 0.55
const SKIP_FROM := 0.6

var t := 0.0
var fighters: Array[FighterRenderer] = []
var _went := false
var _slammed := false


func _ready() -> void:
	for i in 2:
		var r := FighterRenderer.new()
		var d := GameState.make_character(str(GameState.chars[i]))
		r.setup(d, i == 1 and GameState.chars[0] == GameState.chars[1])
		r.base_scale = 2.0 * d.size
		r.facing = 1 if i == 0 else -1
		r.casts_shadow = false
		add_child(r)
		fighters.append(r)
	_place()


## Slide in fast and settle, with a small overshoot.
func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.6
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)


func _place() -> void:
	var k := _ease(t / 0.45)
	fighters[0].position = Vector2(lerpf(-160.0, 150.0, k), 340)
	fighters[1].position = Vector2(lerpf(800.0, 490.0, k), 340)


func _process(delta: float) -> void:
	t += delta
	_place()
	for r in fighters:
		r.t = t * 60.0
		r.prop = r.def.intro_prop if t > SLAM_AT else ""
		r.update_pose(r.def.pose("intro" if t > SLAM_AT else "idle", {"lean": 8}), 0.18)
	if t >= SLAM_AT and not _slammed:
		_slammed = true
		Sfx.play("ko", 1.3)
		for r in fighters:
			r.squish(0.2)
	if not _went:
		var skip := t > SKIP_FROM and Controls.any_just_pressed(Controls.LIGHT | Controls.HEAVY | Controls.START) != Controls.NONE
		if t >= LENGTH or skip:
			_went = true
			GameState.goto("fight")
	queue_redraw()


func _draw() -> void:
	var shake := Vector2.ZERO
	if t > SLAM_AT and t < SLAM_AT + 0.25:
		var s := (SLAM_AT + 0.25 - t) * 24.0
		shake = Vector2(sin(t * 90.0) * s, cos(t * 77.0) * s)
	draw_set_transform(shake)
	# Two halves split on a slant, each in its fighter's own shirt colour.
	var c0: Color = fighters[0].colors.get("shirt", Color("2f6fe0"))
	var c1: Color = fighters[1].colors.get("shirt", Color("e8322e"))
	UI.gradient_quad(self, PackedVector2Array([Vector2(-20, -20), Vector2(360, -20), Vector2(280, 380), Vector2(-20, 380)]), c0.darkened(0.55), c0.darkened(0.15))
	UI.gradient_quad(self, PackedVector2Array([Vector2(360, -20), Vector2(660, -20), Vector2(660, 380), Vector2(280, 380)]), c1.darkened(0.55), c1.darkened(0.15))
	# Speed lines rushing toward the middle.
	for i in 18:
		var y := fmod(i * 41.0 + t * 260.0 * (1.0 if i % 2 == 0 else -1.0), 400.0) - 20.0
		var x0 := -20.0 if i % 2 == 0 else 660.0
		var len := 120.0 + (i * 37) % 140
		draw_line(Vector2(x0, y), Vector2(x0 + len * (1.0 if i % 2 == 0 else -1.0), y + 4.0), Color(1, 1, 1, 0.1), 3.0)
	draw_line(Vector2(360, -20), Vector2(280, 380), Color(0.05, 0.03, 0.1), 6.0)
	draw_line(Vector2(360, -20), Vector2(280, 380), Color(1, 0.95, 0.6, 0.8), 2.0)
	draw_set_transform(Vector2.ZERO)
	# The names, sliding in under each fighter.
	var nk := _ease((t - 0.2) / 0.45)
	for i in 2:
		var d := fighters[i].def
		var x := lerpf(-200.0 if i == 0 else 840.0, 150.0 if i == 0 else 490.0, nk)
		UI.title(self, Vector2(x, 52), d.display, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Color(0.05, 0.03, 0.1))
		if d.nickname != "":
			UI.text(self, Vector2(x, 72), d.nickname, 13, Color(1, 0.9, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 4, Color(0.05, 0.03, 0.1))
	# The slam: VS drops from huge to its size with a flash ring.
	if t >= SLAM_AT * 0.6:
		var k := clampf((t - SLAM_AT * 0.6) / (SLAM_AT * 0.4), 0.0, 1.0)
		var size := int(lerpf(160.0, 64.0, k))
		var c := Vector2(320, 200) + shake
		if t > SLAM_AT:
			var rk := clampf((t - SLAM_AT) / 0.35, 0.0, 1.0)
			draw_arc(c + Vector2(0, -20), 30.0 + 140.0 * rk, 0.0, TAU, 40, Color(1, 0.95, 0.6, 1.0 - rk), 6.0 * (1.0 - rk) + 1.0, true)
		UI.title(self, c + Vector2(0, size * 0.3), "VS", size, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, Color(0.6, 0.05, 0.15))
	# The stage, announced along the bottom.
	if t > 0.9:
		var a := clampf((t - 0.9) / 0.3, 0.0, 1.0)
		draw_rect(Rect2(0, 318, 640, 30), Color(0.05, 0.03, 0.1, 0.75 * a))
		var stage_name: String = Stage.NAMES.get(GameState.match_stage, "")
		UI.text(self, Vector2(320, 339), "STAGE:  " + stage_name, 16, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 4, Color(0.05, 0.03, 0.1), UI.arcade_font())
