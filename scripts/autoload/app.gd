extends Node
## Autoload "App": persistent save data plus the current navigation session.

const SAVE_PATH := "user://color_sort_save.json"
const SAVE_VERSION := 1

const SCENE_MAIN := "res://scenes/main_menu.tscn"
const SCENE_GAME := "res://scenes/game.tscn"
const SCENE_RANDOM := "res://scenes/random_setup.tscn"
const SCENE_EDITOR := "res://scenes/editor.tscn"
const SCENE_MY_LEVELS := "res://scenes/my_levels.tscn"
const SCENE_SETTINGS := "res://scenes/settings.tscn"
const SCENE_STATS := "res://scenes/stats.tscn"
const SCENE_ARCHIVE := "res://scenes/daily_archive.tscn"
const SCENE_TIME_ATTACK := "res://scenes/time_attack.tscn"

const WEEKDAYS := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Time Attack difficulty tiers: a fresh random puzzle per attempt, best time saved.
const TIME_ATTACK_TIERS: Array = [
	{"id": "easy", "name": "Easy", "colors": 5, "capacity": 4, "empties": 2, "strength": 1.6},
	{"id": "medium", "name": "Medium", "colors": 7, "capacity": 4, "empties": 2, "strength": 2.2},
	{"id": "hard", "name": "Hard", "colors": 9, "capacity": 5, "empties": 2, "strength": 2.8},
]

# --- persisted state ---
var campaign_level: int = 1
var campaign_best_moves: Dictionary = {}   # str(level) -> best moves
var custom_levels: Array = []              # Array of Dictionaries
var random_prefs: Dictionary = {"colors": 5, "capacity": 4, "empties": 2, "shuffle": 1, "hidden": 0}
var random_mods: Dictionary = {"no_undo": false, "no_hints": false, "no_powerups": false}
var editor_draft: Dictionary = {}          # {} = no draft
var stats: Dictionary = {"random_solved": 0, "custom_solved": 0, "daily_solved": 0, "total_moves": 0, "time_attack_solved": 0, "challenge_solved": 0}
var sound_on: bool = true

# --- settings / accessibility ---
var sfx_volume: float = 0.8
var music_volume: float = 0.6
var anim_fast: bool = false
var colorblind: bool = false
var theme_id: String = "midnight"
var skin_id: String = "classic"

# --- daily challenge ---
var daily_done_date: String = ""
var daily_streak: int = 0
var daily_best_streak: int = 0
var daily_results: Dictionary = {}         # date "YYYY-MM-DD" -> best moves
var time_attack_best: Dictionary = {}      # tier id -> best time in ms

# --- session (not persisted) ---
var pending_level: LevelData = null
var pending_origin: String = "campaign"
var pending_return_scene: String = SCENE_MAIN
var pending_campaign_number: int = 0
var pending_level_id: String = ""
var navigation_enabled: bool = true   # tests disable this to stay on one scene
var last_requested_scene: String = ""

var _save_scheduled: bool = false


func _ready() -> void:
	load_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


# ------------------------------------------------------------------ save/load

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	campaign_level = maxi(1, int(d.get("campaign_level", 1)))
	campaign_best_moves = {}
	var best_raw: Variant = d.get("campaign_best_moves", {})
	if best_raw is Dictionary:
		var best_dict: Dictionary = best_raw
		for k in best_dict.keys():
			campaign_best_moves[str(k)] = int(best_dict[k])
	custom_levels = []
	var cl_raw: Variant = d.get("custom_levels", [])
	if cl_raw is Array:
		for entry in cl_raw:
			var clean: Dictionary = _sanitize_custom(entry)
			if not clean.is_empty():
				custom_levels.append(clean)
	var prefs_raw: Variant = d.get("random_prefs", {})
	if prefs_raw is Dictionary:
		var pd: Dictionary = prefs_raw
		random_prefs = {
			"colors": clampi(int(pd.get("colors", 5)), 3, 12),
			"capacity": clampi(int(pd.get("capacity", 4)), 2, 6),
			"empties": clampi(int(pd.get("empties", 2)), 1, 3),
			"shuffle": clampi(int(pd.get("shuffle", 1)), 0, 3),
			"hidden": clampi(int(pd.get("hidden", 0)), 0, 1),
		}
	var mods_raw: Variant = d.get("random_mods", {})
	if mods_raw is Dictionary:
		var md: Dictionary = mods_raw
		random_mods = {
			"no_undo": bool(md.get("no_undo", false)),
			"no_hints": bool(md.get("no_hints", false)),
			"no_powerups": bool(md.get("no_powerups", false)),
		}
	var draft_raw: Variant = d.get("editor_draft", {})
	if draft_raw is Dictionary and not (draft_raw as Dictionary).is_empty():
		var dd: Dictionary = draft_raw
		var draft: Dictionary = {
			"id": str(dd.get("id", "")),
			"name": str(dd.get("name", "")),
			"capacity": clampi(int(dd.get("capacity", 4)), 2, 6),
			"bottle_caps": _sanitize_caps(dd.get("bottle_caps", [])),
			"hidden": bool(dd.get("hidden", false)),
			"bottles": _sanitize_bottles(dd.get("bottles", [])),
		}
		if not (draft["bottles"] as Array).is_empty():
			editor_draft = draft
	var stats_raw: Variant = d.get("stats", {})
	if stats_raw is Dictionary:
		var sd: Dictionary = stats_raw
		stats = {
			"random_solved": int(sd.get("random_solved", 0)),
			"custom_solved": int(sd.get("custom_solved", 0)),
			"daily_solved": int(sd.get("daily_solved", 0)),
			"total_moves": int(sd.get("total_moves", 0)),
			"time_attack_solved": int(sd.get("time_attack_solved", 0)),
			"challenge_solved": int(sd.get("challenge_solved", 0)),
		}
	sound_on = bool(d.get("sound_on", true))
	sfx_volume = clampf(float(d.get("sfx_volume", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(d.get("music_volume", 0.6)), 0.0, 1.0)
	anim_fast = bool(d.get("anim_fast", false))
	colorblind = bool(d.get("colorblind", false))
	theme_id = str(d.get("theme_id", "midnight"))
	skin_id = str(d.get("skin_id", "classic"))
	daily_done_date = str(d.get("daily_done_date", ""))
	daily_streak = maxi(0, int(d.get("daily_streak", 0)))
	daily_best_streak = maxi(daily_streak, int(d.get("daily_best_streak", 0)))
	daily_results = {}
	var dr_raw: Variant = d.get("daily_results", {})
	if dr_raw is Dictionary:
		var drd: Dictionary = dr_raw
		for k in drd.keys():
			daily_results[str(k)] = int(drd[k])
	time_attack_best = {}
	var ta_raw: Variant = d.get("time_attack_best", {})
	if ta_raw is Dictionary:
		var tad: Dictionary = ta_raw
		for k in tad.keys():
			var ms: int = int(tad[k])
			if ms > 0:
				time_attack_best[str(k)] = ms


func save() -> void:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"campaign_level": campaign_level,
		"campaign_best_moves": campaign_best_moves,
		"custom_levels": custom_levels,
		"random_prefs": random_prefs,
		"random_mods": random_mods,
		"editor_draft": editor_draft,
		"stats": stats,
		"sound_on": sound_on,
		"sfx_volume": sfx_volume,
		"music_volume": music_volume,
		"anim_fast": anim_fast,
		"colorblind": colorblind,
		"theme_id": theme_id,
		"skin_id": skin_id,
		"daily_done_date": daily_done_date,
		"daily_streak": daily_streak,
		"daily_best_streak": daily_best_streak,
		"daily_results": daily_results,
		"time_attack_best": time_attack_best,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


func request_save() -> void:
	if _save_scheduled:
		return
	_save_scheduled = true
	_deferred_save.call_deferred()


func _deferred_save() -> void:
	_save_scheduled = false
	save()


func _sanitize_bottles(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for rb in raw:
			var units: Array = []
			if rb is Array:
				for u in rb:
					units.append(clampi(int(u), 0, GamePalette.color_count() - 1))
			out.append(units)
	return out


func _sanitize_caps(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for c in raw:
			out.append(clampi(int(c), 2, 8))
	return out


func _sanitize_custom(entry: Variant) -> Dictionary:
	if not (entry is Dictionary):
		return {}
	var e: Dictionary = entry
	var bottles: Array = _sanitize_bottles(e.get("bottles", []))
	if bottles.is_empty():
		return {}
	var out: Dictionary = {
		"id": str(e.get("id", "lvl_%d" % Time.get_ticks_usec())),
		"name": str(e.get("name", "Untitled")),
		"capacity": clampi(int(e.get("capacity", 4)), 2, 6),
		"bottles": bottles,
		"created": int(e.get("created", 0)),
		"cleared": bool(e.get("cleared", false)),
	}
	# Keep individual bottle sizes only when they actually differ.
	var caps: Array = _sanitize_caps(e.get("bottle_caps", []))
	if caps.size() == bottles.size() and not caps.is_empty():
		var uniform_sizes: bool = true
		var first: int = int(caps[0])
		for c in caps:
			if int(c) != first:
				uniform_sizes = false
				break
		if not uniform_sizes:
			out["bottle_caps"] = caps
	if bool(e.get("hidden", false)):
		out["hidden"] = true
	return out


# --------------------------------------------------------------- navigation

func goto_scene(scene_path: String) -> void:
	last_requested_scene = scene_path
	if not navigation_enabled:
		return
	get_tree().change_scene_to_file(scene_path)


func start_level(level: LevelData, origin: String, return_scene: String = SCENE_MAIN, campaign_number: int = 0, level_id: String = "") -> void:
	pending_level = level
	pending_origin = origin
	pending_return_scene = return_scene
	pending_campaign_number = campaign_number
	pending_level_id = level_id
	goto_scene(SCENE_GAME)


func start_campaign(level_number: int = -1) -> void:
	var n: int = level_number if level_number >= 1 else campaign_level
	start_level(Campaign.get_level(n), "campaign", SCENE_MAIN, n)


func start_random(level: LevelData) -> void:
	start_level(level, "random", SCENE_RANDOM)


# ------------------------------------------------------------ campaign logic

func complete_campaign_level(level_number: int, moves: int) -> Dictionary:
	var key: String = str(level_number)
	var had_best: bool = campaign_best_moves.has(key)
	var old_best: int = int(campaign_best_moves.get(key, 0))
	var new_best: bool = (not had_best) or moves < old_best
	if new_best:
		campaign_best_moves[key] = moves
	if level_number >= campaign_level:
		campaign_level = level_number + 1
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	save()
	return {"new_best": new_best, "best": int(campaign_best_moves[key]), "had_best": had_best}


func best_moves_for(level_number: int) -> int:
	return int(campaign_best_moves.get(str(level_number), -1))


func campaign_cleared_count() -> int:
	return campaign_best_moves.size()


func record_random_solved(moves: int = 0, challenge: bool = false) -> void:
	stats["random_solved"] = int(stats.get("random_solved", 0)) + 1
	if challenge:
		stats["challenge_solved"] = int(stats.get("challenge_solved", 0)) + 1
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	save()


# ------------------------------------------------------------- custom levels

func get_custom(id: String) -> Dictionary:
	for entry in custom_levels:
		if str((entry as Dictionary).get("id", "")) == id:
			return entry
	return {}


func find_custom_by_name(level_name: String, except_id: String = "") -> Dictionary:
	for entry in custom_levels:
		var e: Dictionary = entry
		if str(e.get("name", "")) == level_name and str(e.get("id", "")) != except_id:
			return e
	return {}


func add_or_update_custom(entry: Dictionary) -> void:
	var id: String = str(entry.get("id", ""))
	for i in custom_levels.size():
		if str((custom_levels[i] as Dictionary).get("id", "")) == id:
			custom_levels[i] = entry
			save()
			return
	custom_levels.append(entry)
	save()


func delete_custom(id: String) -> void:
	for i in range(custom_levels.size() - 1, -1, -1):
		if str((custom_levels[i] as Dictionary).get("id", "")) == id:
			custom_levels.remove_at(i)
	if not editor_draft.is_empty() and str(editor_draft.get("id", "")) == id:
		editor_draft = {}
	save()


func mark_custom_cleared(id: String, moves: int = 0) -> void:
	for entry in custom_levels:
		var e: Dictionary = entry
		if str(e.get("id", "")) == id:
			e["cleared"] = true
	stats["custom_solved"] = int(stats.get("custom_solved", 0)) + 1
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	save()


func level_data_from_custom(entry: Dictionary) -> LevelData:
	var ld: LevelData = LevelData.from_dict({
		"name": entry.get("name", "Untitled"),
		"capacity": entry.get("capacity", 4),
		"bottles": entry.get("bottles", []),
		"bottle_caps": entry.get("bottle_caps", []),
		"hidden": entry.get("hidden", false),
	})
	ld.source = "custom"
	ld.meta = {"custom_id": str(entry.get("id", ""))}
	return ld


# --------------------------------------------------------------- editor draft

func set_editor_draft(draft: Dictionary) -> void:
	editor_draft = draft
	request_save()


func clear_editor_draft() -> void:
	editor_draft = {}
	request_save()


func set_sound_on(on: bool) -> void:
	sound_on = on
	save()


# ------------------------------------------------------------ daily challenge

func today_string() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func yesterday_string() -> String:
	# Work from the LOCAL calendar date so timezones never shift the result.
	var d: Dictionary = Time.get_date_dict_from_system()
	var noon: int = int(Time.get_unix_time_from_datetime_dict({
		"year": int(d["year"]), "month": int(d["month"]), "day": int(d["day"]),
		"hour": 12, "minute": 0, "second": 0,
	}))
	var y: Dictionary = Time.get_date_dict_from_unix_time(noon - 86400)
	return "%04d-%02d-%02d" % [int(y["year"]), int(y["month"]), int(y["day"])]


func daily_done_today() -> bool:
	return daily_done_date == today_string()


## Today's daily puzzle: deterministic from the date, so everyone gets the
## same layout on the same day.
func daily_level() -> LevelData:
	return daily_level_for(today_string())


## The daily puzzle for any date ("YYYY-MM-DD"); used by today's daily and the
## Daily Archive.
func daily_level_for(date_str: String) -> LevelData:
	var parts: PackedStringArray = date_str.split("-")
	var y: int = int(parts[0]) if parts.size() >= 1 else 2000
	var m: int = int(parts[1]) if parts.size() >= 2 else 1
	var dd: int = int(parts[2]) if parts.size() >= 3 else 1
	var seed_v: int = y * 10000 + m * 100 + dd
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var colors: int = rng.randi_range(5, 8)
	var cap: int = rng.randi_range(3, 5)
	var strengths: Array = [1.6, 2.2, 2.8]
	var strength: float = float(strengths[rng.randi_range(0, 2)])
	var target: int = int(round(strength * float(colors * cap)))
	var ld: LevelData = LevelGenerator.generate_random(seed_v * 7 + 31337, cap, colors, 2, target)
	ld.level_name = "Daily Challenge"
	ld.source = "daily"
	ld.hidden = dd % 5 == 0
	ld.meta = {"daily": date_str}
	return ld


func start_daily() -> void:
	start_level(daily_level(), "daily", SCENE_MAIN)


func complete_daily(date_str: String, moves: int) -> Dictionary:
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	var best_info: Dictionary = _record_daily_best(date_str, moves)
	if daily_done_date == date_str:
		save()
		return {"new": false, "streak": daily_streak, "new_best": best_info["new_best"], "best": best_info["best"]}
	var streak: int = 1
	if daily_done_date == yesterday_string():
		streak = daily_streak + 1
	daily_done_date = date_str
	daily_streak = streak
	daily_best_streak = maxi(daily_best_streak, streak)
	stats["daily_solved"] = int(stats.get("daily_solved", 0)) + 1
	save()
	return {"new": true, "streak": streak, "new_best": best_info["new_best"], "best": best_info["best"]}


func _record_daily_best(date_str: String, moves: int) -> Dictionary:
	var had: bool = daily_results.has(date_str)
	var old_best: int = int(daily_results.get(date_str, 0))
	var new_best: bool = (not had) or moves < old_best
	if new_best:
		daily_results[date_str] = moves
	return {"new_best": new_best, "best": int(daily_results.get(date_str, moves))}


# -------------------------------------------------------------- daily archive

## The previous `count` daily dates, newest first (yesterday backwards).
func recent_daily_dates(count: int = 30) -> Array:
	var out: Array = []
	var d: Dictionary = Time.get_date_dict_from_system()
	var noon: int = int(Time.get_unix_time_from_datetime_dict({
		"year": int(d["year"]), "month": int(d["month"]), "day": int(d["day"]),
		"hour": 12, "minute": 0, "second": 0,
	}))
	for i in range(1, count + 1):
		var dd: Dictionary = Time.get_date_dict_from_unix_time(noon - 86400 * i)
		out.append("%04d-%02d-%02d" % [int(dd["year"]), int(dd["month"]), int(dd["day"])])
	return out


func _date_dict(date_str: String) -> Dictionary:
	var parts: PackedStringArray = date_str.split("-")
	var y: int = int(parts[0]) if parts.size() >= 1 else 2000
	var m: int = int(parts[1]) if parts.size() >= 2 else 1
	var dd: int = int(parts[2]) if parts.size() >= 3 else 1
	var unix: int = int(Time.get_unix_time_from_datetime_dict({
		"year": y, "month": m, "day": dd, "hour": 12, "minute": 0, "second": 0,
	}))
	return Time.get_datetime_dict_from_unix_time(unix)


## "Tue  ·  Dec 23" (adds the year when it is not the current year).
func daily_date_label(date_str: String) -> String:
	var d: Dictionary = _date_dict(date_str)
	var wd: int = clampi(int(d.get("weekday", 0)), 0, 6)
	var mo: int = clampi(int(d.get("month", 1)), 1, 12)
	var label: String = "%s  ·  %s %d" % [WEEKDAYS[wd], MONTHS[mo - 1], int(d.get("day", 1))]
	var today_d: Dictionary = Time.get_date_dict_from_system()
	if int(d.get("year", 0)) != int(today_d["year"]):
		label += ", %d" % int(d.get("year", 0))
	return label


func daily_date_short(date_str: String) -> String:
	var d: Dictionary = _date_dict(date_str)
	var mo: int = clampi(int(d.get("month", 1)), 1, 12)
	return "%s %d" % [MONTHS[mo - 1], int(d.get("day", 1))]


func daily_hidden_for(date_str: String) -> bool:
	var parts: PackedStringArray = date_str.split("-")
	var dd: int = int(parts[2]) if parts.size() >= 3 else 0
	return dd % 5 == 0


func daily_archive_best(date_str: String) -> int:
	return int(daily_results.get(date_str, -1))


func start_daily_archive(date_str: String) -> void:
	start_level(daily_level_for(date_str), "daily_archive", SCENE_ARCHIVE)


## Archive replays never touch today's state or the streak.
func complete_daily_archive(date_str: String, moves: int) -> Dictionary:
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	var best_info: Dictionary = _record_daily_best(date_str, moves)
	save()
	return best_info


# ---------------------------------------------------------------- time attack

func time_attack_tier(tier_id: String) -> Dictionary:
	for t in TIME_ATTACK_TIERS:
		if str((t as Dictionary)["id"]) == tier_id:
			return t
	return TIME_ATTACK_TIERS[0]


func time_attack_best_for(tier_id: String) -> int:
	return int(time_attack_best.get(tier_id, 0))


func start_time_attack(tier_id: String) -> void:
	var tier: Dictionary = time_attack_tier(tier_id)
	var colors: int = int(tier["colors"])
	var cap: int = int(tier["capacity"])
	var empties: int = int(tier["empties"])
	var target: int = int(round(float(tier["strength"]) * float(colors * cap)))
	var ld: LevelData = LevelGenerator.generate_random(randi(), cap, colors, empties, target)
	ld.level_name = "Time Attack"
	ld.source = "time_attack"
	ld.meta = {"tier": str(tier["id"])}
	start_level(ld, "time_attack", SCENE_TIME_ATTACK)


func complete_time_attack(tier_id: String, ms: int, moves: int) -> Dictionary:
	stats["total_moves"] = int(stats.get("total_moves", 0)) + moves
	stats["time_attack_solved"] = int(stats.get("time_attack_solved", 0)) + 1
	ms = maxi(1, ms)
	var old_best: int = int(time_attack_best.get(tier_id, 0))
	var new_best: bool = old_best <= 0 or ms < old_best
	if new_best:
		time_attack_best[tier_id] = ms
	save()
	return {"new_best": new_best, "best": int(time_attack_best.get(tier_id, ms))}


## "m:ss.t" for milliseconds ("0:07.3", "1:13.4").
func format_time_ms(ms: int) -> String:
	var t: int = maxi(0, int(round(float(ms) / 100.0)))
	var tenths: int = t % 10
	var secs: int = (t / 10) % 60
	var mins: int = t / 600
	return "%d:%02d.%d" % [mins, secs, tenths]


# ---------------------------------------------------------- challenge mods

## Human-readable summary of active challenge modifiers ("" when none).
func mods_summary(mods: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if bool(mods.get("no_undo", false)):
		parts.append("No undo")
	if bool(mods.get("no_hints", false)):
		parts.append("No hints")
	if bool(mods.get("no_powerups", false)):
		parts.append("No power-up")
	return "  ·  ".join(parts)


# ------------------------------------------------------------ themes & skins

func is_theme_unlocked(id: String) -> bool:
	return campaign_cleared_count() >= int(UiKit.background_theme(id)["unlock"])


func is_skin_unlocked(id: String) -> bool:
	return campaign_cleared_count() >= int(UiKit.bottle_skin(id)["unlock"])


func set_theme(id: String) -> bool:
	if not is_theme_unlocked(id):
		return false
	theme_id = id
	save()
	return true


func set_skin(id: String) -> bool:
	if not is_skin_unlocked(id):
		return false
	skin_id = id
	save()
	return true

