class_name Coach
extends Node2D
## In-fight help tips, after PJ-Racing's coach box: a short tip pops up at the
## moment it is useful, with *that* player's own buttons, and stops appearing
## once it has been seen a few times (`Settings.tips_seen`, saved). One box per
## human player, sitting above their own meter, so two kids each get their own.
## The rules run in `update()`, called from `Fight._physics_process`, so the
## tests can drive them; only the fade and the pop live in `_process`.

## Frames a tip stays up, and the quiet gap before that player's next one.
const SHOW := 240
const GAP := 300
const BOX_W := 270.0
const BOX_H := 26.0
const BOX_Y := 262.0

var fight: Fight
## Per fighter: {"id", "text", "left" (frames), "cool", "alpha", "pop"} plus
## the counters the triggers need.
var boxes: Array = []
## Tips shown this match, by fighter index then id. Keeps a tip from repeating
## inside one match even before it reaches its lifetime `max`.
var _this_match := [{}, {}]
## Off in the tests, so a test run never writes the player's settings file.
var persist := true


func _init(f: Fight) -> void:
	fight = f
	for i in 2:
		boxes.append({"id": "", "text": "", "left": 0, "cool": 120, "alpha": 0.0, "pop": 0.0,
				"hits": 0, "last_hp": -1, "specials": 0, "frames": 0})


## Whether this fighter gets tips at all: a human, with tips switched on.
func _coached(f: Fighter) -> bool:
	return Settings.tips_enabled and f.is_human() and GameState.mode != "demo"


## Shows a tip unless it has used up its lifetime `max` or the box is busy.
## `force` jumps the queue and replaces a non-urgent tip on screen. Returns
## whether it was shown.
func tip(i: int, id: String, text: String, max_times := 2, force := false) -> bool:
	var b: Dictionary = boxes[i]
	if int(Settings.tips_seen.get(id, 0)) >= max_times or _this_match[i].has(id):
		return false
	# `force` is for the urgent ones (super ready, knocked down): they replace
	# whatever is up. Everything else waits for the box and the quiet gap.
	if not force and (b["left"] > 0 or b["cool"] > 0):
		return false
	if force and b["left"] > 0 and b["id"] != "" and _urgent(b["id"]):
		return false
	b["id"] = id
	b["text"] = text
	b["left"] = SHOW
	b["cool"] = SHOW + GAP
	b["pop"] = 1.0
	# Counted once per match, however many players saw it: two kids on one
	# couch reading the same tip side by side have seen it once.
	if not _this_match[1 - i].has(id):
		Settings.tips_seen[id] = int(Settings.tips_seen.get(id, 0)) + 1
		if persist:
			Settings.save_settings()
	_this_match[i][id] = true
	return true


## Tips that a forced tip may not interrupt: they are urgent themselves.
func _urgent(id: String) -> bool:
	return id in ["rise", "max", "super", "block"]


func _btn(f: Fighter, action: String) -> String:
	var dev: int = f.input_source.device if f.input_source is PlayerInput else Controls.KB1
	return Controls.button_label(dev, action)


## One sim frame of the rules. Only runs while the round is live.
func update() -> void:
	for i in 2:
		var b: Dictionary = boxes[i]
		b["left"] = maxi(0, b["left"] - 1)
		b["cool"] = maxi(0, b["cool"] - 1)
		var f: Fighter = fight.fighters[i]
		if fight.phase != "fight" or not _coached(f):
			b["left"] = mini(b["left"], 20) if fight.phase != "fight" else b["left"]
			continue
		b["frames"] += 1
		_watch(i, f, b)


func _watch(i: int, f: Fighter, b: Dictionary) -> void:
	var o := f.opponent
	var L := _btn(f, "light")
	var H := _btn(f, "heavy")
	# Bookkeeping: hits taken since the last block, and specials thrown.
	if b["last_hp"] >= 0 and f.health < b["last_hp"] and f.state != Fighter.S.BLOCK:
		b["hits"] += 1
	if f.state == Fighter.S.BLOCK:
		b["hits"] = 0
	b["last_hp"] = f.health
	if f.state == Fighter.S.ATTACK and f.move != null and f.move.level >= 2 and f.sf == 1:
		b["specials"] += 1
	# The triggers, most urgent first. Each returns once a tip is shown.
	if f.state == Fighter.S.KNOCKDOWN and f.sf > 6:
		if tip(i, "rise", "Knocked down? Press any button to bounce back up!", 2, true):
			return
	if f.meter >= Fighter.EX_COST:
		if tip(i, "max", "ALL 3 BARS!  %s + %s now for a giant MAX SUPER!" % [L, H], 2, true):
			return
	if f.meter >= Fighter.HYPER_COST:
		var how := ("%s + %s together" % [L, H]) if f.is_easy() else ("BACK + %s + %s" % [L, H])
		if tip(i, "super", "SUPER READY!  Press %s!" % how, 3, true):
			return
	if b["hits"] >= 3 and not f.is_easy():
		if tip(i, "block", "Ouch! Hold AWAY from %s to block." % o.def.display, 3, true):
			return
	if o.state == Fighter.S.JUMP and not o.on_ground() and absf(o.position.x - f.position.x) < 150.0:
		if tip(i, "anti", "They're jumping!  DOWN + %s + %s hits them in the air." % [L, H], 2):
			return
	if o.combo >= 2 and f.state == Fighter.S.ATTACK:
		var follow := ("Keep pressing %s for a big combo!" % L) if f.is_easy() else ("Try %s, %s, %s for a big combo!" % [L, L, H])
		if tip(i, "combo", "Nice hits!  " + follow, 2):
			return
	if b["frames"] > 600 and b["specials"] == 0:
		if tip(i, "special", "Press %s + %s together for a SPECIAL MOVE!" % [L, H], 2):
			return
	if b["frames"] > 20:
		tip(i, "attack", "Press %s to punch, %s to kick. Go!" % [L, H], 2)


func _process(delta: float) -> void:
	for b in boxes:
		b["alpha"] = move_toward(b["alpha"], 1.0 if b["left"] > 0 else 0.0, delta * 5.0)
		b["pop"] = move_toward(b["pop"], 0.0, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	# A tip never sits on top of the pause or end-of-match menus.
	if not fight.menu_stack.is_empty():
		return
	for i in 2:
		var b: Dictionary = boxes[i]
		if b["alpha"] <= 0.01:
			continue
		var cx := 170.0 if i == 0 else 470.0
		var s := 1.0 + 0.15 * float(b["pop"])
		draw_set_transform(Vector2(cx, BOX_Y + BOX_H * 0.5), 0.0, Vector2(s, s))
		var r := Rect2(-BOX_W * 0.5, -BOX_H * 0.5, BOX_W, BOX_H)
		var a: float = b["alpha"]
		draw_rect(r.grow(2.0), Color(0.05, 0.03, 0.1, 0.9 * a))
		draw_rect(r, Color(0.12, 0.22, 0.5, 0.85 * a))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), Color(1, 1, 1, 0.25 * a))
		# A little "!" badge, so it reads as a hint rather than a game event.
		draw_circle(Vector2(r.position.x + 2.0, r.position.y + 2.0), 9.0, Color(1, 0.8, 0.2, a))
		UI.text(self, Vector2(r.position.x + 2.0, r.position.y + 7.0), "!", 14, Color(0.2, 0.1, 0.0, a), HORIZONTAL_ALIGNMENT_CENTER, 0)
		var font := ThemeDB.fallback_font
		var pos := Vector2(r.position.x + 10.0, r.position.y + 17.0)
		draw_multiline_string_outline(font, pos, b["text"], HORIZONTAL_ALIGNMENT_CENTER, BOX_W - 20.0, 13, 2, 3, Color(0.05, 0.03, 0.1, a))
		draw_multiline_string(font, pos, b["text"], HORIZONTAL_ALIGNMENT_CENTER, BOX_W - 20.0, 13, 2, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
