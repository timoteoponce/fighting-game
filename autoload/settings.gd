extends Node
## Player settings: volumes, match rules and stage choice. Saved to
## user://settings.cfg so they survive between runs. The options screen
## (scripts/ui/options_screen.gd) is the only writer; Sfx and Fight are
## the readers.

const SAVE_PATH := "user://settings.cfg"

## Volumes are stored linear (0.0-1.0) and applied as dB, so a slider
## reads naturally and 0.0 mutes instead of erroring.
var sfx_volume := 1.0
var voice_volume := 1.0
var music_volume := 1.0

## Match rules. Fight reads these in _ready(); the defaults match what the
## game shipped with before settings existed.
var rounds_to_win := 2
var timer_enabled := true

## "" = random stage each match, otherwise a key of Stage.KINDS.
var stage := ""

## Easy Fighting, the "Easy Driving" of PJ-Racing: on by default. Human
## fighters get a forgiving input assist (see `Fighter._easy_assist`), the CPU
## ladder tops out at NORMAL and the arcade never runs out of continues.
var easy_mode := true
## In-fight coach tips (`Coach`), and how many times each one has been shown,
## so a tip a kid has already seen a few times stops appearing.
var tips_enabled := true
var tips_seen := {}

## The fighter each player picked last time, by id, so fighter select opens
## on your own kid instead of making you scroll to them every time.
var last_chars: Array = ["", ""]


func _ready() -> void:
	load_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "voice", voice_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("match", "rounds_to_win", rounds_to_win)
	cfg.set_value("match", "timer", timer_enabled)
	cfg.set_value("match", "stage", stage)
	cfg.set_value("select", "last_chars", last_chars)
	cfg.set_value("assist", "easy", easy_mode)
	cfg.set_value("assist", "tips", tips_enabled)
	cfg.set_value("assist", "tips_seen", tips_seen)
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if cfg.has_section("audio"):
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		voice_volume = clampf(float(cfg.get_value("audio", "voice", voice_volume)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	if cfg.has_section("match"):
		rounds_to_win = clampi(int(cfg.get_value("match", "rounds_to_win", rounds_to_win)), 1, 3)
		timer_enabled = bool(cfg.get_value("match", "timer", timer_enabled))
		stage = str(cfg.get_value("match", "stage", stage))
	easy_mode = bool(cfg.get_value("assist", "easy", easy_mode))
	tips_enabled = bool(cfg.get_value("assist", "tips", tips_enabled))
	var seen = cfg.get_value("assist", "tips_seen", tips_seen)
	if seen is Dictionary:
		tips_seen = seen
	var lc = cfg.get_value("select", "last_chars", last_chars)
	if lc is Array and (lc as Array).size() == 2:
		last_chars = [str(lc[0]), str(lc[1])]


## Linear 0.0-1.0 to dB. 0.0 mutes: linear_to_db of a tiny positive value,
## so the math never sees a true zero.
static func lin2db(v: float) -> float:
	return linear_to_db(clampf(v, 0.0001, 1.0))
