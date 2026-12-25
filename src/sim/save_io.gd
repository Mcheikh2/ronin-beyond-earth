class_name SaveIO
extends RefCounted
## Save files. Layout: the 8 bytes "RBESAVE1", a little-endian u32 format version, a u64 payload size, the
## 32-byte SHA-256 of the payload, then the payload: the state as Godot's binary Variant encoding, never with
## objects. The galaxy is not stored: it is regenerated from its seed and checked against a fingerprint.
##
## Writing goes to "<path>.tmp", which is read back and compared before it is renamed over the save; the
## previous save is first copied to "<path>.bak". Loading refuses, with a message a player can act on,
## files that are missing, too large, truncated, foreign, damaged (checksum), from a newer version, or whose
## fields have the wrong type, size or range. Nothing in a refused file reaches the game.

const MAGIC := "RBESAVE1"
const FORMAT_VERSION := 1
const HEADER_SIZE := 52
const MAX_FILE := 64 * 1024 * 1024
const SAVE_DIR := "user://saves"
## Where slots and the autosave go. Tests point it elsewhere so they never touch a player's saves.
static var save_dir := SAVE_DIR

const I32 := TYPE_PACKED_INT32_ARRAY
const I64 := TYPE_PACKED_INT64_ARRAY
const F64 := TYPE_PACKED_FLOAT64_ARRAY
const U8 := TYPE_PACKED_BYTE_ARRAY
const STR := TYPE_PACKED_STRING_ARRAY

## Saved field -> [type, size rule]. Size rules: "E", "S", "ER", "ER2", "ERK", "ET", "ES", "EE", "C", "O",
## "D", "DM", "F", "H", "Q", "M".
const FIELDS := {
	"emp_species": [I32, "E"], "emp_alive": [U8, "E"], "emp_research": [I32, "E"], "emp_research_bank": [I32, "E"],
	"emp_debt_cycles": [I32, "E"], "emp_array": [I32, "E"], "emp_dominance": [I32, "E"], "emp_serial": [I32, "E"],
	"emp_shortage": [U8, "E"], "emp_funding": [U8, "E"], "emp_carry": [F64, "ER2"], "emp_rcarry": [F64, "E"], "stocks": [I64, "ER"],
	"ledger": [I64, "ERK"], "ledger_last": [I64, "ERK"], "research_last": [I32, "E"], "tech_progress": [I32, "ET"],
	"tech_done": [U8, "ET"], "known": [U8, "ES"], "anomaly": [U8, "S"],
	"col_planet": [I32, "C"], "col_owner": [I32, "C"], "col_pop": [F64, "C"], "col_founded": [I32, "C"],
	"col_plague": [I32, "C"], "col_flare": [I32, "C"], "col_siege": [I32, "C"], "col_siege_by": [I32, "C"],
	"col_home": [I32, "C"],
	"out_owner": [I32, "O"], "out_kind": [U8, "O"], "out_target": [I32, "O"], "out_star": [I32, "O"],
	"des_owner": [I32, "D"], "des_hull": [I32, "D"], "des_mods": [I32, "DM"], "des_name": [STR, "D"],
	"des_obsolete": [U8, "D"],
	"fl_owner": [I32, "F"], "fl_star": [I32, "F"], "fl_next": [I32, "F"], "fl_progress": [F64, "F"],
	"fl_dest": [I32, "F"], "fl_task": [U8, "F"], "fl_auto": [U8, "F"], "fl_supply": [I32, "F"], "fl_name": [STR, "F"],
	"fl_alive": [U8, "F"], "fl_prev": [I32, "F"],
	"sh_fleet": [I32, "H"], "sh_design": [I32, "H"], "sh_hp": [F64, "H"], "sh_alive": [U8, "H"], "sh_serial": [I32, "H"],
	"bq_owner": [I32, "Q"], "bq_design": [I32, "Q"], "bq_star": [I32, "Q"], "bq_left": [I32, "Q"],
	"dip_state": [U8, "EE"], "dip_treaty": [U8, "EE"], "dip_since": [I32, "EE"], "dip_truce": [I32, "EE"],
	"dip_nap": [I32, "EE"],
	"mem_from": [I32, "M"], "mem_to": [I32, "M"], "mem_kind": [I32, "M"], "mem_amount": [F64, "M"],
}

const SCALARS := {
	"schema": TYPE_INT, "seed": TYPE_INT, "size": TYPE_INT, "empires": TYPE_INT, "fingerprint": TYPE_STRING,
	"turn": TYPE_INT, "outcome": TYPE_INT, "victory_mask": TYPE_INT, "outcome_kind": TYPE_STRING, "outcome_text": TYPE_STRING,
	"shock_good": TYPE_INT, "shock_mult": TYPE_FLOAT, "shock_until": TYPE_INT, "next_event_id": TYPE_INT,
	"fl_path": TYPE_ARRAY, "pending": TYPE_ARRAY, "log_entries": TYPE_ARRAY, "reports": TYPE_ARRAY,
	"trade_last": TYPE_ARRAY,
}


static func slot_path(slot: int) -> String:
	return "%s/slot%d.rbe" % [save_dir, slot]


static func autosave_path() -> String:
	return "%s/autosave.rbe" % save_dir


# --- encoding ---------------------------------------------------------------------------------------

## Encode a game. Derived state is settled first (refresh), so the game that goes on after a save and the
## game loaded from it start from exactly the same arrays.
static func encode(st: GameState) -> PackedByteArray:
	st.refresh()
	return encode_dict(st.to_dict())


## Wrap a state dictionary in the save layout. Public so tests can build damaged or foreign saves.
static func encode_dict(d: Dictionary) -> PackedByteArray:
	var payload := var_to_bytes(d)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(payload)
	var digest := h.finish()
	var head := StreamPeerBuffer.new()
	head.big_endian = false
	head.put_data(MAGIC.to_ascii_buffer())
	head.put_u32(FORMAT_VERSION)
	head.put_u64(payload.size())
	head.put_data(digest)
	var out := head.data_array
	out.append_array(payload)
	return out


## Decode and validate. Returns {"ok": bool, "msg": String, "state": GameState or null}.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() > MAX_FILE:
		return _fail("The file is too large to be a save (%d bytes)." % bytes.size())
	if bytes.size() < HEADER_SIZE:
		return _fail("The save is truncated: %d bytes, shorter than its header." % bytes.size())
	if bytes.slice(0, 8).get_string_from_ascii() != MAGIC:
		return _fail("This is not a Ronin: Beyond Earth save.")
	var head := StreamPeerBuffer.new()
	head.big_endian = false
	head.data_array = bytes.slice(8, HEADER_SIZE)
	var version := head.get_u32()
	var size := head.get_u64()
	var digest := head.get_data(32)[1] as PackedByteArray
	if version > FORMAT_VERSION:
		return _fail("This save was made by a newer version of the game (format %d; this build reads up to %d)." % [version, FORMAT_VERSION])
	if version < 1:
		return _fail("The save's format number (%d) is not valid." % version)
	var available := bytes.size() - HEADER_SIZE
	if size < 0 or size > available:
		return _fail("The save is truncated: it should hold %d bytes of data but has %d." % [size, available])
	if size < available:
		return _fail("The save has %d unexpected bytes after its data." % (available - size))
	var payload := bytes.slice(HEADER_SIZE)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(payload)
	if h.finish() != digest:
		return _fail("The save is damaged: its checksum does not match its contents.")
	var data: Variant = bytes_to_var(payload)
	if typeof(data) != TYPE_DICTIONARY:
		return _fail("The save's contents are not a game state.")
	return from_dict(data)


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg, "state": null}


# --- validation -----------------------------------------------------------------------------------

static func _check_range(d: Dictionary, key: String, lo: int, hi: int) -> String:
	var arr: Variant = d[key]
	for v in arr:
		if int(v) < lo or int(v) > hi:
			return "Field %s holds %d, outside %d..%d." % [key, int(v), lo, hi]
	return ""


static func _check_floats(d: Dictionary, key: String, lo: float, hi: float) -> String:
	var arr: PackedFloat64Array = d[key]
	for v in arr:
		if is_nan(v) or is_inf(v) or v < lo or v > hi:
			return "Field %s holds %s, outside %s..%s." % [key, str(v), str(lo), str(hi)]
	return ""


static func _dict_ints(item: Variant, keys: Array) -> bool:
	if typeof(item) != TYPE_DICTIONARY:
		return false
	for k in keys:
		if not (item as Dictionary).has(k) or typeof(item[k]) != TYPE_INT:
			return false
	return true


## Build a state from a decoded dictionary after checking every field.
static func from_dict(d: Dictionary) -> Dictionary:
	if typeof(d.get("schema")) == TYPE_INT and int(d["schema"]) > GameState.SCHEMA:
		return _fail("This save was made by a newer version of the game (state schema %d; this build reads %d)." % [d["schema"], GameState.SCHEMA])
	for key in SCALARS.keys():
		if not d.has(key):
			return _fail("The save lacks the field %s." % key)
		if typeof(d[key]) != int(SCALARS[key]):
			return _fail("The save's field %s has the wrong type." % key)
	if int(d["schema"]) != GameState.SCHEMA:
		return _fail("The save's state schema %d is not supported." % d["schema"])
	var size_class: int = d["size"]
	var empires: int = d["empires"]
	if size_class < 0 or size_class >= Galaxy.SIZE_STARS.size():
		return _fail("The save names an unknown galaxy size.")
	if empires < 2 or empires > 4:
		return _fail("The save names %d civilisations; 2 to 4 are possible." % empires)
	var turn: int = d["turn"]
	if turn < 1 or turn > 100000:
		return _fail("The save's cycle number is not valid.")
	var g := Galaxy.generate(int(d["seed"]), size_class, empires)
	if g.fingerprint() != str(d["fingerprint"]):
		return _fail("The save's galaxy does not match its seed: it was made by another version of the generator or edited.")
	for key in FIELDS.keys():
		if not d.has(key):
			return _fail("The save lacks the field %s." % key)
		if typeof(d[key]) != int(FIELDS[key][0]):
			return _fail("The save's field %s has the wrong type." % key)
	var E := empires
	var S := g.star_count
	var R := Rules.RES_COUNT
	var T := Rules.TECHS.size()
	var sizes := {
		"E": E, "S": S, "ER": E * R, "ER2": E * R * 2, "ERK": E * R * GameState.LEDGER_KINDS, "ET": E * T,
		"ES": E * S, "EE": E * E,
		"C": (d["col_planet"] as PackedInt32Array).size(), "O": (d["out_owner"] as PackedInt32Array).size(),
		"D": (d["des_owner"] as PackedInt32Array).size(), "F": (d["fl_owner"] as PackedInt32Array).size(),
		"H": (d["sh_fleet"] as PackedInt32Array).size(), "Q": (d["bq_owner"] as PackedInt32Array).size(),
		"M": (d["mem_from"] as PackedInt32Array).size(),
	}
	sizes["DM"] = int(sizes["D"]) * Rules.MAX_SLOTS
	for key in FIELDS.keys():
		var want: int = sizes[FIELDS[key][1]]
		var have: int = d[key].size()
		if have != want:
			return _fail("The save's field %s has %d entries where %d belong." % [key, have, want])
	var P := g.planet_star.size()
	var B := g.belt_star.size()
	var C: int = sizes["C"]
	var D: int = sizes["D"]
	var F: int = sizes["F"]
	var checks := [
		_check_range(d, "emp_species", 0, Rules.SPECIES.size() - 1), _check_range(d, "emp_alive", 0, 1),
		_check_range(d, "emp_research", -1, T - 1), _check_range(d, "emp_research_bank", 0, 1 << 30),
		_check_range(d, "emp_debt_cycles", 0, 1 << 20), _check_range(d, "emp_array", -1, Rules.ARRAY_CYCLES),
		_check_range(d, "emp_dominance", 0, 1 << 20), _check_range(d, "emp_serial", 0, 1 << 30),
		_check_range(d, "emp_shortage", 0, 1), _check_range(d, "research_last", 0, 1 << 30),
		_check_range(d, "emp_funding", 0, Rules.FUNDING_MAX),
		_check_range(d, "tech_done", 0, 1), _check_range(d, "tech_progress", 0, 100000),
		_check_range(d, "known", 0, GameState.K_SURVEYED), _check_range(d, "anomaly", 0, Galaxy.ANOMALY_NAMES.size() - 1),
		_check_range(d, "col_planet", 0, P - 1), _check_range(d, "col_owner", 0, E - 1),
		_check_range(d, "col_founded", 0, turn), _check_range(d, "col_plague", 0, 100), _check_range(d, "col_flare", 0, 100),
		_check_range(d, "col_siege", 0, 100), _check_range(d, "col_siege_by", -1, E - 1), _check_range(d, "col_home", -1, E - 1),
		_check_range(d, "out_owner", 0, E - 1), _check_range(d, "out_kind", 0, 1), _check_range(d, "out_star", 0, S - 1),
		_check_range(d, "des_owner", -1, E - 1), _check_range(d, "des_hull", 0, Rules.HULLS.size() - 1),
		_check_range(d, "des_mods", -1, Rules.MODULES.size() - 1), _check_range(d, "des_obsolete", 0, 1),
		_check_range(d, "fl_owner", -1, E - 1), _check_range(d, "fl_star", 0, S - 1), _check_range(d, "fl_next", -1, S - 1),
		_check_range(d, "fl_dest", -1, S - 1), _check_range(d, "fl_task", 0, GameState.TASK_NAMES.size() - 1),
		_check_range(d, "fl_auto", 0, 1), _check_range(d, "fl_supply", 0, 1000), _check_range(d, "fl_alive", 0, 1),
		_check_range(d, "fl_prev", 0, S - 1),
		_check_range(d, "sh_fleet", 0, F - 1), _check_range(d, "sh_design", 0, D - 1), _check_range(d, "sh_alive", 0, 1),
		_check_range(d, "sh_serial", 0, 1 << 30),
		_check_range(d, "bq_owner", 0, E - 1), _check_range(d, "bq_design", 0, D - 1), _check_range(d, "bq_star", 0, S - 1),
		_check_range(d, "bq_left", 0, 1000),
		_check_range(d, "dip_state", 0, Rules.D_WAR), _check_range(d, "dip_treaty", 0, 15),
		_check_range(d, "mem_from", 0, E - 1), _check_range(d, "mem_to", 0, E - 1),
		_check_range(d, "mem_kind", 0, Diplomacy.MEM_NAMES.size() - 1),
		_check_floats(d, "col_pop", 0.0, 10000.0), _check_floats(d, "fl_progress", 0.0, 100000.0),
		_check_floats(d, "sh_hp", 0.0, 100000.0), _check_floats(d, "mem_amount", -1000.0, 1000.0),
		_check_floats(d, "emp_carry", -1.0, 1.0e9), _check_floats(d, "emp_rcarry", -1.0, 1.0e9),
	]
	for why in checks:
		if str(why) != "":
			return _fail("The save is not valid: " + str(why))
	var shock_mult: float = d["shock_mult"]
	if is_nan(shock_mult) or is_inf(shock_mult) or shock_mult <= 0.0 or shock_mult > 100.0:
		return _fail("The save is not valid: the market shock factor is out of range.")
	if int(d["shock_good"]) < -1 or int(d["shock_good"]) >= Rules.RES_COUNT or int(d["next_event_id"]) < 1:
		return _fail("The save is not valid: market or event counters are out of range.")
	if int(d["victory_mask"]) < 0 or int(d["victory_mask"]) > Rules.VIC_ALL:
		return _fail("The save is not valid: unknown victory settings.")
	if int(d["outcome"]) < 0 or int(d["outcome"]) > GameState.OUT_DEFEAT:
		return _fail("The save is not valid: unknown outcome.")
	var stocks: PackedInt64Array = d["stocks"]
	for e in E:
		for r in range(1, R):
			if stocks[e * R + r] < 0:
				return _fail("The save is not valid: a stock of goods is negative.")
	if (d["emp_species"] as PackedInt32Array)[0] != 0:
		return _fail("The save is not valid: the player's species is wrong.")
	# Cross-references that ranges alone do not catch.
	var out_kind: PackedByteArray = d["out_kind"]
	var out_target: PackedInt32Array = d["out_target"]
	var out_star: PackedInt32Array = d["out_star"]
	for o in out_kind.size():
		var lim := P if out_kind[o] == 0 else B
		if out_target[o] < 0 or out_target[o] >= lim:
			return _fail("The save is not valid: an outpost points at nothing.")
		var real_star := g.planet_star[out_target[o]] if out_kind[o] == 0 else g.belt_star[out_target[o]]
		if real_star != out_star[o]:
			return _fail("The save is not valid: an outpost is filed under the wrong star.")
	var seen_planets := {}
	for p in (d["col_planet"] as PackedInt32Array):
		if seen_planets.has(p):
			return _fail("The save is not valid: two colonies share a planet.")
		seen_planets[p] = true
	var fl_star: PackedInt32Array = d["fl_star"]
	var fl_next: PackedInt32Array = d["fl_next"]
	var fl_progress: PackedFloat64Array = d["fl_progress"]
	for f in F:
		if fl_next[f] >= 0:
			if not g.neighbours(fl_star[f]).has(fl_next[f]):
				return _fail("The save is not valid: a fleet travels between stars that no lane joins.")
			if fl_progress[f] > g.lane_length(fl_star[f], fl_next[f]) + 0.001:
				return _fail("The save is not valid: a fleet is past the end of its lane.")
	var paths: Array = d["fl_path"]
	if paths.size() != F:
		return _fail("The save's fleet routes do not match its fleets.")
	for f in F:
		var p: Variant = paths[f]
		if typeof(p) != I32:
			return _fail("The save's fleet routes have the wrong type.")
		# A route runs lane by lane from where the fleet is (or is heading).
		var prev := fl_next[f] if fl_next[f] >= 0 else fl_star[f]
		for s in (p as PackedInt32Array):
			if s < 0 or s >= S:
				return _fail("The save's fleet routes point outside the galaxy.")
			if not g.neighbours(prev).has(s):
				return _fail("The save's fleet routes jump between stars that no lane joins.")
			prev = s
	for ev in (d["pending"] as Array):
		if not _dict_ints(ev, ["id", "kind", "e", "star", "arg", "other", "turn"]):
			return _fail("The save's pending events are malformed.")
		if int(ev["kind"]) < 0 or int(ev["kind"]) >= Events.EVENT_TITLES.size() or int(ev["e"]) < 0 or int(ev["e"]) >= E \
				or int(ev["star"]) < -1 or int(ev["star"]) >= S or int(ev["other"]) < -1 or int(ev["other"]) >= E:
			return _fail("The save's pending events are out of range.")
		if int(ev["kind"]) == Events.EV_PROPOSAL and not Rules.TREATY_BITS.has(int(ev["arg"])):
			return _fail("The save's pending proposal names no treaty.")
	for entry in (d["log_entries"] as Array):
		if not _dict_ints(entry, ["t", "e", "k", "s"]) or typeof(entry.get("x")) != TYPE_STRING:
			return _fail("The save's log is malformed.")
		if int(entry["s"]) < -1 or int(entry["s"]) >= S:
			return _fail("The save's log points outside the galaxy.")
	for rep in (d["reports"] as Array):
		var why := _check_report(rep, E, S)
		if why != "":
			return _fail("The save's reports are malformed: " + why)
	for tr in (d["trade_last"] as Array):
		if not _dict_ints(tr, ["from", "to", "r", "v", "cr"]) or typeof(tr.get("p")) != TYPE_FLOAT:
			return _fail("The save's trade record is malformed.")
		if int(tr["r"]) < 0 or int(tr["r"]) >= R or int(tr["to"]) < 0 or int(tr["to"]) >= E or int(tr["from"]) < -1 or int(tr["from"]) >= E:
			return _fail("The save's trade record is out of range.")
		if (tr as Dictionary).has("partner") and (typeof(tr["partner"]) != TYPE_INT or int(tr["partner"]) < 0 or int(tr["partner"]) >= E):
			return _fail("The save's trade record names no partner.")
	# Everything checks out: build the state.
	var st := GameState.new()
	st.galaxy = g
	st.seed_value = d["seed"]
	st.size_class = size_class
	st.empire_count = E
	st.turn = turn
	st.outcome = d["outcome"]
	st.outcome_kind = d["outcome_kind"]
	st.outcome_text = d["outcome_text"]
	st.victory_mask = d["victory_mask"]
	st.shock_good = d["shock_good"]
	st.shock_mult = shock_mult
	st.shock_until = d["shock_until"]
	st.next_event_id = d["next_event_id"]
	for key in GameState.SAVED_KEYS:
		st.set(key, d[key])
	var typed: Array[PackedInt32Array] = []
	for p in paths:
		typed.append(p)
	st.fl_path = typed
	st.pending = (d["pending"] as Array).duplicate(true)
	st.log_entries = (d["log_entries"] as Array).duplicate(true)
	st.reports = (d["reports"] as Array).duplicate(true)
	st.trade_last = (d["trade_last"] as Array).duplicate(true)
	st.refresh()
	return {"ok": true, "msg": "Loaded cycle %d." % turn, "state": st}


static func _check_report(rep: Variant, E: int, S: int) -> String:
	if typeof(rep) != TYPE_DICTIONARY or typeof(rep.get("type")) != TYPE_STRING:
		return "a report has no type"
	var r: Dictionary = rep
	if typeof(r.get("turn")) != TYPE_INT or typeof(r.get("star")) != TYPE_INT or int(r["star"]) < -1 or int(r["star"]) >= S:
		return "a report has no valid cycle or star"
	match str(r["type"]):
		"contact":
			if typeof(r.get("other")) != TYPE_INT or int(r["other"]) < 0 or int(r["other"]) >= E:
				return "a contact report names no civilisation"
		"battle":
			if typeof(r.get("lines")) != STR or typeof(r.get("summary")) != STR or typeof(r.get("outcome")) != TYPE_STRING:
				return "a battle report lacks its text"
			if typeof(r.get("sides")) != TYPE_ARRAY or typeof(r.get("series")) != TYPE_ARRAY or typeof(r.get("rounds")) != TYPE_INT \
					or typeof(r.get("winner")) != TYPE_INT:
				return "a battle report lacks its sides"
			var nsides := (r["sides"] as Array).size()
			for side in (r["sides"] as Array):
				if typeof(side) != TYPE_DICTIONARY or typeof(side.get("owner")) != TYPE_INT or typeof(side.get("name")) != TYPE_STRING \
						or typeof(side.get("ships")) != TYPE_INT or typeof(side.get("lost")) != TYPE_INT \
						or typeof(side.get("hp0")) != TYPE_FLOAT or typeof(side.get("hp1")) != TYPE_FLOAT \
						or typeof(side.get("colony")) != TYPE_BOOL or typeof(side.get("dealt")) != TYPE_FLOAT:
					return "a battle side is malformed"
				if int(side["owner"]) < -1 or int(side["owner"]) >= E:
					return "a battle side names no civilisation"
			for row in (r["series"] as Array):
				if typeof(row) != TYPE_ARRAY or (row as Array).size() != nsides:
					return "a battle chart row is malformed"
				for v in (row as Array):
					if typeof(v) != TYPE_FLOAT or is_nan(float(v)) or is_inf(float(v)):
						return "a battle chart value is not a number"
		_:
			return "unknown report type"
	return ""


# --- files ------------------------------------------------------------------------------------------

## Save atomically. Returns {"ok", "msg"}.
static func save(st: GameState, path: String) -> Dictionary:
	var bytes := encode(st)
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var mk := DirAccess.make_dir_recursive_absolute(dir)
		if mk != OK:
			return {"ok": false, "msg": "Could not create the save folder (error %d)." % mk}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "msg": "Could not write the save (error %d)." % FileAccess.get_open_error()}
	f.store_buffer(bytes)
	var werr := f.get_error()
	f.close()
	if werr != OK or FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "msg": "The save could not be written completely; the previous save is untouched."}
	if FileAccess.file_exists(path):
		var cp := DirAccess.copy_absolute(path, backup_path(path))
		if cp != OK:
			DirAccess.remove_absolute(tmp)
			return {"ok": false, "msg": "Could not keep a backup of the previous save (error %d); nothing was changed." % cp}
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK and FileAccess.file_exists(path):
		# A rename that refuses to replace: the backup copy above already holds the previous save.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		return {"ok": false, "msg": "Could not move the new save into place (error %d)." % err}
	return {"ok": true, "msg": "Saved cycle %d." % st.turn}


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail("There is no save there.")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return _fail("The save could not be opened (error %d)." % FileAccess.get_open_error())
	var length := f.get_length()
	if length > MAX_FILE:
		f.close()
		return _fail("The file is too large to be a save (%d bytes)." % length)
	var bytes := f.get_buffer(length)
	f.close()
	return decode(bytes)


## A short description of a save for the load menu. Checks the header and checksum but does not build
## the state, so a file described as a save can still be refused by [method load_file] on its contents.
static func describe(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "EMPTY"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "UNREADABLE"
	var length := f.get_length()
	if length > MAX_FILE:
		f.close()
		return "NOT A SAVE"
	var bytes := f.get_buffer(length)
	f.close()
	if bytes.size() < HEADER_SIZE or bytes.slice(0, 8).get_string_from_ascii() != MAGIC:
		return "NOT A SAVE"
	var head := StreamPeerBuffer.new()
	head.big_endian = false
	head.data_array = bytes.slice(8, HEADER_SIZE)
	var version := head.get_u32()
	var size := head.get_u64()
	var digest := head.get_data(32)[1] as PackedByteArray
	if version > FORMAT_VERSION:
		return "NEWER VERSION"
	if size != bytes.size() - HEADER_SIZE:
		return "DAMAGED"
	var payload := bytes.slice(HEADER_SIZE)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(payload)
	if h.finish() != digest:
		return "DAMAGED"
	var data: Variant = bytes_to_var(payload)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("turn")) != TYPE_INT or typeof(data.get("seed")) != TYPE_INT \
			or typeof(data.get("size")) != TYPE_INT:
		return "DAMAGED"
	var size_name := "?"
	if int(data["size"]) >= 0 and int(data["size"]) < Galaxy.SIZE_NAMES.size():
		size_name = Galaxy.SIZE_NAMES[int(data["size"])]
	return "CYCLE %03d  %s  SEED %d" % [int(data["turn"]), size_name, int(data["seed"])]


## The backup kept beside a save: the save as it was before the last write.
static func backup_path(path: String) -> String:
	return path + ".bak"
