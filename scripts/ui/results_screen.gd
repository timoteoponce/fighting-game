class_name ResultsScreen
extends Node2D
## After every match: the winner, big and posing, with their win quote in a
## speech bubble; the loser's knocked-out face; what happened (biggest combo,
## supers, perfect rounds); and any sticker the match earned, peeling in one by
## one. Then, by mode:
##   arcade win  -> L climbs the tower
##   arcade loss -> the continue countdown, 9 to 0 (L continues, H hurries it)
##   vs          -> REMATCH / NEW FIGHTERS / TITLE
##   party       -> L back to the party standings
## Reads `GameState.last_match`, written by `Fight` when the match ends.

const COUNT_FROM := 9
## Seconds per continue number. H knocks a second off, the classic hurry-up.
const COUNT_STEP := 1.0
const VS_ITEMS := ["REMATCH", "NEW FIGHTERS", "TITLE"]

var t := 0.0
var last := {}
var win := -1
var winner_r: FighterRenderer
var loser_r: FighterRenderer
var earned: Array = []
var idx := 0
## The continue countdown, in seconds left; < 0 when there is none.
var count := -1.0
var game_over := 0.0
var _went := false


func _ready() -> void:
	last = GameState.last_match
	if last.is_empty():
		# Opened without a match (--screen=results): show it, award nothing.
		last = {"chars": GameState.chars.duplicate(), "winner": 0, "stats": [{}, {}], "mode": "demo"}
	win = int(last.get("winner", -1))
	var chars: Array = last["chars"]
	var wi := win if win >= 0 else 0
	winner_r = FighterRenderer.new()
	var wd := GameState.make_character(str(chars[wi]))
	winner_r.setup(wd, wi == 1 and chars[0] == chars[1])
	winner_r.base_scale = 1.65 * wd.size
	winner_r.facing = 1
	winner_r.position = Vector2(150, 342)
	winner_r.prop = wd.win_prop if win >= 0 else ""
	add_child(winner_r)
	loser_r = FighterRenderer.new()
	var ld := GameState.make_character(str(chars[1 - wi]))
	loser_r.setup(ld, wi == 0 and chars[0] == chars[1])
	loser_r.head_only = true
	loser_r.base_scale = 1.6
	loser_r.facing = -1
	loser_r.position = Vector2(590, 330)
	add_child(loser_r)
	earned = Closet.award_for_match(last)
	if earned.size() > 0:
		Sfx.play_jingle()
	if _mode() == "arcade" and win != 0:
		count = COUNT_FROM + 0.999
		if not _can_continue():
			count = -1.0
			game_over = 0.01


func _mode() -> String:
	return str(last.get("mode", ""))


func _can_continue() -> bool:
	return Settings.easy_mode or GameState.arcade_continues > 0


func _process(delta: float) -> void:
	t += delta
	winner_r.t = t * 60.0
	loser_r.t = t * 60.0
	winner_r.expr = "win" if win >= 0 else "hurt"
	winner_r.update_pose(winner_r.def.pose("win" if win >= 0 else "idle", {"lean": 6 + sin(t * 2.0) * 3.0}), 0.15)
	loser_r.expr = "ko"
	loser_r.update_pose(loser_r.def.pose("idle"), 0.3)
	if not _went and t > 0.6:
		_input_for_mode(delta)
	queue_redraw()


func _input_for_mode(delta: float) -> void:
	var ok := Controls.any_just_pressed(Controls.LIGHT | Controls.START) != Controls.NONE
	var back := Controls.any_just_pressed(Controls.HEAVY) != Controls.NONE
	if game_over > 0.0:
		game_over += delta
		if game_over > 2.5 or (ok and game_over > 0.8):
			_go("title")
		return
	if count >= 0.0:
		var before := int(count)
		count -= delta
		if back:
			count = floorf(count)
		if int(count) != before and count >= 0.0:
			Sfx.play("select", 0.8)
		if ok:
			continue_run()
		elif count < 0.0:
			game_over = 0.01
			Sfx.play("ko", 0.7)
		return
	match _mode():
		"arcade":
			if ok:
				GameState.arcade_advance()
				_go("arcade")
		"party":
			if ok:
				GameState.party_record(win)
				_go("party")
		"vs":
			if Controls.any_just_pressed(Controls.UP) != Controls.NONE:
				idx = posmod(idx - 1, VS_ITEMS.size())
				Sfx.play("select")
			if Controls.any_just_pressed(Controls.DOWN) != Controls.NONE:
				idx = posmod(idx + 1, VS_ITEMS.size())
				Sfx.play("select")
			if ok:
				choose(VS_ITEMS[idx])
		_:
			if ok or back:
				_go("title")


## L during the countdown: the same bout again.
func continue_run() -> void:
	if not Settings.easy_mode:
		GameState.arcade_continues -= 1
	_went = true
	Sfx.play("confirm")
	GameState.begin_match()


func choose(item: String) -> void:
	match item:
		"REMATCH":
			_went = true
			Sfx.play("confirm")
			GameState.begin_match()
		"NEW FIGHTERS":
			GameState.party_stage = "lobby"
			_go("party")
		"TITLE":
			_go("title")


func _go(screen: String) -> void:
	_went = true
	Sfx.play("confirm")
	GameState.goto(screen)


func _draw() -> void:
	var wcol: Color = winner_r.colors.get("shirt", Color("2f6fe0"))
	UI.gradient_rect(self, Rect2(0, 0, 640, 360), wcol.darkened(0.6), wcol.darkened(0.2))
	for i in 16:
		var a := TAU * i / 16.0 + t * 0.2
		var c := Vector2(150, 200)
		if i % 2 == 0:
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 700.0, c + Vector2.from_angle(a + 0.2) * 700.0]), Color(1, 1, 1, 0.05))
	var ink := Color(0.05, 0.03, 0.1)
	var head := "DRAW!" if win < 0 else ("%s WINS!" % winner_r.def.display)
	UI.title(self, Vector2(150, 40), head, 28, Color("ffd23f"))
	# The win quote in a speech bubble pointing at the winner.
	if win >= 0 and winner_r.def.win_quote != "":
		var box := Rect2(300, 40, 310, 72)
		draw_colored_polygon(PackedVector2Array([Vector2(312, 96), Vector2(258, 130), Vector2(340, 104)]), Color("f4ecd8"))
		draw_rect(box.grow(2.5), ink)
		draw_rect(box, Color("f4ecd8"))
		draw_multiline_string(ThemeDB.fallback_font, box.position + Vector2(12, 28), "\"%s\"" % winner_r.def.win_quote,
				HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24.0, 16, 3, Color(0.12, 0.08, 0.16))
	# The loser's knocked-out face, with a kind word.
	draw_circle(Vector2(590, 300), 36.0, Color(0, 0, 0, 0.25))
	if loser_r.def.lose_quote != "" and t > 0.8:
		UI.text(self, Vector2(626, 250), "\"%s\"" % loser_r.def.lose_quote, 11, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 3, Color(0.05, 0.03, 0.1))
	UI.text(self, Vector2(590, 352), "GOOD TRY!", 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	# What happened.
	var st: Dictionary = (last.get("stats", [{}, {}]) as Array)[maxi(win, 0)]
	var lines := ["Biggest combo:  %d hits" % int(st.get("combo", 0)), "Supers:  %d" % int(st.get("supers", 0))]
	if int(st.get("perfects", 0)) > 0:
		lines.append("PERFECT rounds:  %d" % int(st.get("perfects", 0)))
	if bool(st.get("super_finish", false)):
		lines.append("Finished with a SUPER!")
	for i in lines.size():
		UI.text(self, Vector2(320, 140 + i * 18), lines[i], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 4, ink)
	# New stickers, peeling in one after another.
	if not earned.is_empty():
		UI.text(self, Vector2(440, 216), "NEW STICKER%s!" % ("S" if earned.size() > 1 else ""), 15, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
		for i in mini(earned.size(), 4):
			var appear := clampf((t - 0.5 - i * 0.35) / 0.3, 0.0, 1.0)
			if appear <= 0.0:
				continue
			var x := 440.0 + (i - (mini(earned.size(), 4) - 1) * 0.5) * 70.0
			StickerBook.draw_sticker(self, Vector2(x, 244), 18.0 * appear, Closet.sticker_info(earned[i]), true, 1.0 - appear)
		# Anything those stickers opened up in the closet.
		var gifts := []
		for id: String in earned:
			if Closet.unlock_name(id) != "":
				gifts.append(Closet.unlock_name(id))
		if not gifts.is_empty() and t > 1.2:
			UI.text(self, Vector2(440, 282), "NEW IN THE CLOSET: " + ", ".join(gifts), 12, Color("8ee03a"), HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
	_draw_prompt(ink)


func _draw_prompt(ink: Color) -> void:
	if game_over > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, minf(0.7, game_over)))
		UI.title(self, Vector2(320, 190), "GAME OVER", 52, Color("e8322e"))
		return
	if count >= 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.45))
		UI.title(self, Vector2(320, 120), "CONTINUE?", 40, Color.WHITE)
		var n := int(count)
		var pulse := 1.0 + 0.25 * (count - floorf(count))
		UI.title(self, Vector2(320, 230), str(n), int(90 * pulse), Color("ffd23f"))
		var left := "as many as you like" if Settings.easy_mode else "%d left" % GameState.arcade_continues
		UI.text(self, Vector2(320, 290), "L / START: continue  (%s)     H: hurry up" % left, 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink)
		return
	if _mode() == "vs":
		UI.menu(self, VS_ITEMS, idx, Vector2(400, 304), 15, 21)
		return
	var prompt := "L: NEXT FIGHT" if _mode() == "arcade" else ("L: PARTY SCORES" if _mode() == "party" else "L: OK")
	if int(t * 2.0) % 2 == 0:
		UI.text(self, Vector2(320, 340), prompt, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4, ink, UI.arcade_font())
