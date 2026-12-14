extends Node
## The dress-up closet, after PJ-Racing's garage: every fighter has one saved
## outfit — four recolourable clothes, a hat, a face extra and a silly
## nickname — that `GameState.make_character` puts on them everywhere they
## appear (menus, HUD portraits, the match). Purely a look: nothing here
## touches a hitbox, a frame or a number. Saved to user://closet.cfg.

const SAVE_PATH := "user://closet.cfg"

## The four clothes a kid can recolour. Which colour keys each one covers is
## derived from the fighter's own palette (`slot_keys`), so a new character
## works without listing anything.
const SLOTS := ["shirt", "pants", "shoes", "accent"]
const SLOT_NAMES := {"shirt": "SHIRT", "pants": "PANTS", "shoes": "SHOES", "accent": "STRIPES"}

## Bright, kid-friendly swatches. No pure white: at INK 2.4 a true white fill
## swallows its own outline (AGENTS.md), so the lightest is a warm off-white.
const PALETTE: Array[Color] = [
	Color("e8322e"), Color("ff8a1f"), Color("ffd23f"), Color("8ee03a"), Color("2fae4a"), Color("1fb8c4"),
	Color("2f6fe0"), Color("7b3fd1"), Color("ff6fb5"), Color("8a5a32"), Color("2a2a38"), Color("e6e0d2"),
]

## Hats and face extras, drawn by `FighterRenderer._draw_wear` in head space.
const HATS := ["", "cap", "crown", "party", "beanie", "bow", "propeller", "cat_ears", "wizard", "pirate", "halo"]
const HAT_NAMES := {"": "NONE", "cap": "CAP", "crown": "CROWN", "party": "PARTY HAT", "beanie": "BEANIE",
	"bow": "BIG BOW", "propeller": "PROPELLER", "cat_ears": "CAT EARS", "wizard": "WIZARD HAT",
	"pirate": "PIRATE HAT", "halo": "HALO"}
const EXTRAS := ["", "glasses", "shades", "star_shades", "mustache", "freckles", "heart_shades"]
const EXTRA_NAMES := {"": "NONE", "glasses": "GLASSES", "shades": "SUNGLASSES", "star_shades": "STAR SHADES",
	"mustache": "MUSTACHE", "freckles": "FRECKLES", "heart_shades": "HEART SHADES"}
## Items a sticker unlocks (item -> sticker id), so the sticker book is also
## the way to a fancier closet, like PJ-Racing's parts. Everything else is
## open from the start. FREE_MODE opens the lot (for a grown-up, or a demo).
const UNLOCKS := {"cat_ears": "first_win", "propeller": "combo5", "wizard": "super",
	"star_shades": "perfect", "pirate": "super_finish", "heart_shades": "max_super",
	"crown": "tower", "halo": "party_champ"}
const FREE_MODE := false

## Silly names, "THE <ADJ> <NOUN>": two lists so the combos keep surprising.
const NICK_ADJ := ["TURBO", "MIGHTY", "SNEAKY", "COSMIC", "SPICY", "BOUNCY", "SUPER", "TINY", "MEGA",
	"WOBBLY", "THUNDER", "SPARKLY", "GROOVY", "NINJA", "ROCKET", "FUZZY"]
const NICK_NOUN := ["TACO", "PICKLE", "TORNADO", "MUFFIN", "DRAGON", "NOODLE", "MEATBALL", "COMET",
	"WAFFLE", "BURRITO", "PENGUIN", "NUGGET", "DINOSAUR", "BANANA", "PANCAKE", "HAMSTER"]

## The sticker book: one family collection, earned by whoever is playing.
## `sticker_catalog()` is the full list (the "beat a fighter" ones come from the
## roster, so a new fighter brings its own sticker). Each is {id, name, col}.
const FIXED_STICKERS := [
	["first_win", "FIRST WIN!", "ffd23f"],
	["combo5", "5-HIT COMBO", "ff8a1f"],
	["super", "SUPER!", "ff6fb5"],
	["max_super", "MAX SUPER", "e8322e"],
	["super_finish", "SUPER FINISH", "7b3fd1"],
	["perfect", "PERFECT!", "1fb8c4"],
	["big_kid", "BIG KID", "2a2a38"],
	["dressed", "DRESSED UP", "2fae4a"],
	["tower", "TOWER CLEARED", "c9a227"],
	["party_champ", "PARTY CHAMP", "2f6fe0"],
]
## id -> true for every sticker earned, and the ones not yet seen in the book
## (they put the NEW! badge on DRESS UP).
var stickers := {}
var new_stickers: Array = []

## id -> {"shirt": "rrggbb" or "", "pants", "shoes", "accent", "hat", "extra", "nick"}.
## An empty colour means "the fighter's own".
var outfits := {}
## Off in the tests, so a test run never writes the player's closet.
var persist := true
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	load_closet()


static func blank() -> Dictionary:
	return {"shirt": "", "pants": "", "shoes": "", "accent": "", "hat": "", "extra": "", "nick": ""}


func outfit(id: String) -> Dictionary:
	if not outfits.has(id):
		outfits[id] = blank()
	return outfits[id]


## Every colour key a clothing slot recolours on this fighter. The slot's
## anchor key (shorts beat pants, because Ulises' "pants" key is his bare
## thighs) plus every key that shares the anchor's default colour — Emilia's
## skirt and pants, Ulises' socks and shirt. Skin-coloured keys are never
## clothing, and keys owned by another slot's anchor stay with it, so Charlie's
## purple shirt and purple shorts are still two separate choices.
static func slot_keys(d: CharacterDef, slot: String) -> Array:
	var c := d.colors
	var anchor := slot
	if slot == "pants" and c.has("shorts"):
		anchor = "shorts"
	if not c.has(anchor):
		return []
	var skin: Color = c.get("skin", Color.BLACK)
	var col: Color = c[anchor]
	if col.is_equal_approx(skin):
		return []
	var others := {
		"shirt": ["pants", "shorts", "legs", "skirt"],
		"pants": ["shirt", "sleeve", "forearm"],
		"shoes": [],
		"accent": ["shirt", "pants", "shorts"],
	}
	var keys := [anchor]
	for k: String in c:
		if k == anchor or k in others.get(slot, []) or k in ["skin", "white", "eyes", "hair"]:
			continue
		var v: Color = c[k]
		if v.is_equal_approx(col) and not v.is_equal_approx(skin):
			keys.append(k)
	return keys


## Dresses `d` in its saved outfit: recolours the main palette (the mirror-match
## `alt_colors` stays the fighter's own, so two of the same kid still differ)
## and hands the hat, extra and nickname to the renderer through the def.
func apply(d: CharacterDef) -> void:
	var o: Dictionary = outfits.get(d.id, {})
	if o.is_empty():
		return
	var recol := d.colors.duplicate()
	for slot: String in SLOTS:
		var hex := str(o.get(slot, ""))
		if hex == "":
			continue
		var col := Color(hex)
		for k: String in slot_keys(d, slot):
			recol[k] = col
	d.colors = recol
	d.hat = str(o.get("hat", ""))
	d.extra = str(o.get("extra", ""))
	d.nickname = str(o.get("nick", ""))


## Cycles a clothing slot through "own colour" then the palette.
func cycle_color(id: String, slot: String, step: int) -> void:
	var o := outfit(id)
	var hex := str(o[slot])
	var at := -1
	for i in PALETTE.size():
		if hex != "" and PALETTE[i].is_equal_approx(Color(hex)):
			at = i
	# -1 is "own colour", 0..n-1 the palette.
	var n := PALETTE.size() + 1
	var next := posmod(at + 1 + step, n) - 1
	o[slot] = "" if next < 0 else PALETTE[next].to_html(false)


func cycle_list(id: String, key: String, list: Array, step: int) -> void:
	var o := outfit(id)
	var open := available(list)
	# An item worn before it was locked (an old save) still steps from its spot.
	var at := open.find(str(o[key]))
	if at < 0:
		at = 0
	o[key] = open[posmod(at + step, open.size())]


func unlocked(item: String) -> bool:
	return FREE_MODE or not UNLOCKS.has(item) or stickers.has(UNLOCKS[item])


## The items of `list` a kid can put on right now.
func available(list: Array) -> Array:
	return list.filter(func(it: String) -> bool: return unlocked(it))


## How many items of `list` are still waiting on a sticker.
func locked_count(list: Array) -> int:
	return list.size() - available(list).size()


## The item a sticker unlocks, as a display name ("CROWN"), or "".
func unlock_name(sticker: String) -> String:
	for item: String in UNLOCKS:
		if UNLOCKS[item] == sticker:
			return HAT_NAMES.get(item, EXTRA_NAMES.get(item, item.to_upper()))
	return ""


func new_nick(id: String) -> void:
	var o := outfit(id)
	var old := str(o["nick"])
	for i in 8:
		o["nick"] = "THE %s %s" % [NICK_ADJ[_rng.randi() % NICK_ADJ.size()], NICK_NOUN[_rng.randi() % NICK_NOUN.size()]]
		if o["nick"] != old:
			break


## A random outfit: every clothing slot, a hat, usually a face extra, and a
## fresh name. Never the same hat twice in a row, so the button always shows
## *something* change.
func surprise(id: String) -> void:
	var o := outfit(id)
	for slot: String in SLOTS:
		o[slot] = PALETTE[_rng.randi() % PALETTE.size()].to_html(false)
	var hats := available(HATS.slice(1))
	if hats.size() > 1:
		hats.erase(str(o["hat"]))
	o["hat"] = hats[_rng.randi() % hats.size()]
	var extras := available(EXTRAS)
	o["extra"] = extras[_rng.randi() % extras.size()]
	new_nick(id)


func reset(id: String) -> void:
	outfits[id] = blank()


func sticker_catalog() -> Array:
	var out := []
	for e in FIXED_STICKERS:
		out.append({"id": e[0], "name": e[1], "col": Color(e[2])})
	var ids: Array = GameState.CHARACTERS.duplicate()
	ids.append_array(GameState.LOCKED)
	for id: String in ids:
		var d := GameState.make_character(id)
		out.append({"id": "beat_" + id, "name": "BEAT " + d.display, "col": d.colors.get("shirt", Color.GRAY), "secret": d.hidden})
	return out


func sticker_info(id: String) -> Dictionary:
	for s: Dictionary in sticker_catalog():
		if s["id"] == id:
			return s
	return {"id": id, "name": id.to_upper(), "col": Color.GRAY}


## Gives a sticker. Returns true when it is new (and so worth a fanfare).
func award(id: String) -> bool:
	if stickers.has(id):
		return false
	stickers[id] = true
	new_stickers.append(id)
	save_closet()
	return true


## The stickers a finished match earns, from `GameState.last_match`. Only
## human winners and human players' feats count: a CPU's combo is not yours.
## Returns the ids that are new.
func award_for_match(last: Dictionary) -> Array:
	var got := []
	var mode := str(last.get("mode", ""))
	if mode == "demo":
		return got
	var humans := [0, 1] if mode in ["vs", "party"] else [0]
	var w := int(last.get("winner", -1))
	var chars: Array = last.get("chars", ["", ""])
	var stats: Array = last.get("stats", [{}, {}])
	var want := []
	if w in humans:
		want.append("first_win")
		want.append("beat_" + str(chars[1 - w]))
		if not Settings.easy_mode:
			want.append("big_kid")
		if mode == "arcade" and str(chars[1]) == GameState.BOSS_ID:
			want.append("tower")
	for i: int in humans:
		var st: Dictionary = stats[i]
		if int(st.get("combo", 0)) >= 5:
			want.append("combo5")
		if int(st.get("supers", 0)) >= 1:
			want.append("super")
		if int(st.get("max", 0)) >= 1:
			want.append("max_super")
		if bool(st.get("super_finish", false)):
			want.append("super_finish")
		if int(st.get("perfects", 0)) >= 1:
			want.append("perfect")
	for id: String in want:
		if award(id):
			got.append(id)
	return got


func save_closet() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	for id: String in outfits:
		cfg.set_value("outfits", id, outfits[id])
	cfg.set_value("stickers", "earned", stickers.keys())
	cfg.set_value("stickers", "new", new_stickers)
	cfg.save(SAVE_PATH)


func load_closet() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for id in cfg.get_value("stickers", "earned", []):
		stickers[str(id)] = true
	for id in cfg.get_value("stickers", "new", []):
		new_stickers.append(str(id))
	if not cfg.has_section("outfits"):
		return
	for id in cfg.get_section_keys("outfits"):
		var o = cfg.get_value("outfits", id, {})
		if o is Dictionary:
			var clean := blank()
			for k: String in clean:
				clean[k] = str((o as Dictionary).get(k, ""))
			outfits[id] = clean
