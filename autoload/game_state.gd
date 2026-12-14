extends Node
## Match setup shared between screens, plus screen switching and the roster.

signal screen_requested(screen: String)

const CPU_LEVELS := ["VERY EASY", "EASY", "NORMAL", "HARD"]
const CHARACTER_DIR := "res://characters"
## The hidden character the arcade ladder ends on. `LOCKED` holds every hidden
## fighter, so the boss stays a secret until you reach her.
const BOSS_ID := "luna"

## Every *selectable* character id, in roster order. Filled by scanning
## `characters/`, so adding a fighter is one new file — see `_scan_characters`.
var CHARACTERS: Array[String] = []
## Fighters with `hidden = true` (the arcade boss). In the registry, off the
## select screen.
var LOCKED: Array[String] = []

var mode := "vs"  # "vs", "cpu", "demo" (CPU vs CPU), "arcade" or "training"
var devices := [-1, -2]  # input device per player
var chars := ["ulises", "emilia"]
var cpu_level := 1  # EASY: a first match should be winnable
var stage := ""  # "" = random
var debug_full_meter := false  # --full-meter: start rounds with 3 hyper levels
## Where the options screen returns to. Only "title" for now; the pause menu
## uses an in-fight sub-menu instead of navigating here.
var options_return := "title"
## The stage the next match is played on, decided by `begin_match` so the VS
## screen can name it. `Fight` uses it once and clears it.
var match_stage := ""
## The last finished match, for the results screen: {"chars", "winner"
## (0, 1 or -1 for a draw), "stats" (Fight.match_stats), "mode"}.
var last_match := {}

# --- Arcade run ---------------------------------------------------------------
# A single-player gauntlet: pick a fighter, beat every other roster member in
# turn, then the hidden boss. Lives on the autoload so it survives the screen
# swaps between the ladder, each Fight and back.
var arcade_player := ""
var arcade_ladder: Array[String] = []
var arcade_index := 0
var arcade_continues := 0
## The rung the player just climbed *from*, so the tower screen can play the
## Mortal-Kombat-style climb animation on entry. -1 means no climb to play.
var arcade_climb_from := -1

# --- Party cup ----------------------------------------------------------------
# Two to four friends, everyone fights everyone once (two players fight three
# times, swapping sides). A win is 3 points, a loss 1, a draw 1 each, and a
# perfect round is a bonus point. Lives here so it survives the screen swaps.
const PARTY_COLORS: Array[Color] = [Color("3d8bff"), Color("ff4a3d"), Color("47d65a"), Color("ffd23d")]
var party_players: Array = []  # [{"dev": int, "char": String}, ...]
var party_bouts: Array = []  # [[player a, player b], ...]
var party_index := 0
var party_points: Array = []
var party_wins: Array = []
## Which page `PartyScreen` shows: "lobby", "standings" or "podium".
var party_stage := "lobby"

var _registry := {}  # id -> GDScript


func _ready() -> void:
	_scan_characters()


func goto(screen: String) -> void:
	screen_requested.emit(screen)


func make_character(id: String) -> CharacterDef:
	var script: GDScript = _registry.get(id)
	if script == null:
		push_warning("Unknown character '%s', falling back to %s" % [id, CHARACTERS[0]])
		script = _registry[CHARACTERS[0]]
	var d: CharacterDef = script.new()
	# Dressed in the closet outfit everywhere the fighter appears.
	Closet.apply(d)
	return d


## Every road into a fight: pick the stage now (Settings, then the --stage
## flag, then random) and show the VS screen, which hands over to the fight.
func begin_match() -> void:
	var id := Settings.stage if Stage.KINDS.has(Settings.stage) else ""
	if id == "":
		id = stage if Stage.KINDS.has(stage) else Stage.KINDS.pick_random()
	match_stage = id
	goto("vs")


func has_character(id: String) -> bool:
	return _registry.has(id)


# --- Arcade run ---------------------------------------------------------------

## Starts a fresh run as `player_id`. The ladder is every other selectable
## fighter in roster order, then the hidden boss, so it is derived from the
## scanned roster rather than a hand-written list.
func start_arcade(player_id: String) -> void:
	arcade_player = player_id
	arcade_ladder.clear()
	for id in CHARACTERS:
		if id != player_id:
			arcade_ladder.append(id)
	arcade_ladder.append(BOSS_ID)
	arcade_index = 0
	arcade_continues = 3
	arcade_climb_from = -1


## The id the player is up against right now, or "" once the run is over.
func arcade_opponent() -> String:
	if arcade_done():
		return ""
	return arcade_ladder[arcade_index]


func arcade_is_boss() -> bool:
	return not arcade_done() and arcade_ladder[arcade_index] == BOSS_ID


func arcade_advance() -> void:
	arcade_climb_from = arcade_index
	arcade_index += 1


func arcade_done() -> bool:
	return arcade_ladder.is_empty() or arcade_index >= arcade_ladder.size()


## How hard the current opponent thinks. The ladder ramps EASY -> NORMAL ->
## HARD, and the boss is always HARD, so a run gets tenser as it goes. With
## Easy Fighting on, the whole ramp is one step gentler: VERY EASY -> NORMAL,
## and the boss is NORMAL.
func arcade_level() -> int:
	var low := 0 if Settings.easy_mode else 1
	if arcade_ladder.is_empty():
		return low + 2
	var n := arcade_ladder.size()
	return clampi(low + int(round(2.0 * float(arcade_index) / maxf(1.0, float(n - 1)))), 0, CPU_LEVELS.size() - 1)


## Builds the roster from `characters/*.gd`. A file whose name starts with "_"
## (the template) is skipped, and so is anything that isn't a CharacterDef with
## an id. Exported builds may present scripts as `.gdc` or `.remap`, so those
## are folded back to the `.gd` path the engine actually loads, once each. A fighter with
## `hidden = true` goes into `LOCKED`, not `CHARACTERS`.
func _scan_characters() -> void:
	_registry.clear()
	CHARACTERS.clear()
	LOCKED.clear()
	var dir := DirAccess.open(CHARACTER_DIR)
	if dir == null:
		push_error("Cannot open %s" % CHARACTER_DIR)
		return
	var ids: Array[String] = []
	var entries := []  # [sort_order, id]
	# An export lists one script under two names (`x.gd.remap` and `x.gdc`),
	# which both fold back to `x.gd`. Load each folded path once.
	var seen := {}
	for file in dir.get_files():
		if file.begins_with("_"):
			continue
		var name := file
		if name.ends_with(".remap"):
			name = name.trim_suffix(".remap")
		elif name.ends_with(".gdc"):
			name = name.trim_suffix("c")
		if not name.ends_with(".gd") or seen.has(name):
			continue
		seen[name] = true
		var script := load(CHARACTER_DIR.path_join(name)) as GDScript
		if script == null:
			continue
		var def = script.new()
		if not (def is CharacterDef) or (def as CharacterDef).id == "":
			continue
		var cd := def as CharacterDef
		if _registry.has(cd.id):
			push_error("Two characters both claim the id '%s'" % cd.id)
			continue
		_registry[cd.id] = script
		if cd.hidden:
			LOCKED.append(cd.id)
			continue
		entries.append([cd.roster_order, cd.id])
	entries.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for e in entries:
		ids.append(e[1])
	CHARACTERS.assign(ids)
	if CHARACTERS.is_empty():
		push_error("No characters found in %s" % CHARACTER_DIR)


# --- Party cup ----------------------------------------------------------------

## Starts a cup for `players` ([{"dev", "char"}, ...], 2-4 of them).
func start_party(players: Array) -> void:
	party_players = players.duplicate(true)
	party_bouts.clear()
	var n := party_players.size()
	if n == 2:
		party_bouts = [[0, 1], [1, 0], [0, 1]]
	else:
		for a in n:
			for b in range(a + 1, n):
				party_bouts.append([a, b])
		# Spread the bouts out so nobody fights twice in a row when it can
		# be helped: alternate from the front and the back of the list.
		var spread := []
		while not party_bouts.is_empty():
			spread.append(party_bouts.pop_front())
			if not party_bouts.is_empty():
				spread.append(party_bouts.pop_back())
		party_bouts = spread
	party_index = 0
	party_points = []
	party_wins = []
	for i in n:
		party_points.append(0)
		party_wins.append(0)
	party_stage = "standings"


func party_bout() -> Array:
	return party_bouts[clampi(party_index, 0, party_bouts.size() - 1)]


## Points the current bout's two players and devices at the fight.
func party_setup_bout() -> void:
	var b := party_bout()
	mode = "party"
	chars = [party_players[b[0]]["char"], party_players[b[1]]["char"]]
	devices = [party_players[b[0]]["dev"], party_players[b[1]]["dev"]]


## Scores the bout that just ended (`win` is 0/1 within the bout, -1 a draw)
## and moves on; the last bout leads to the podium.
func party_record(win: int) -> void:
	if party_bouts.is_empty():
		return
	var b := party_bout()
	var stats: Array = last_match.get("stats", [{}, {}])
	if win < 0:
		party_points[b[0]] += 1
		party_points[b[1]] += 1
	else:
		party_points[b[win]] += 3
		party_points[b[1 - win]] += 1
		party_wins[b[win]] += 1
		if int((stats[win] as Dictionary).get("perfects", 0)) > 0:
			party_points[b[win]] += 1
	party_index += 1
	party_stage = "podium" if party_index >= party_bouts.size() else "standings"


## Player indexes, best first: points, then wins, then who joined first.
func party_table() -> Array:
	var order := []
	for i in party_players.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if party_points[a] != party_points[b]:
			return party_points[a] > party_points[b]
		if party_wins[a] != party_wins[b]:
			return party_wins[a] > party_wins[b]
		return a < b)
	return order
