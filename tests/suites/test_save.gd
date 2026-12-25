extends "res://tests/test_case.gd"
## Save and load: a loaded game continues exactly like the original; damaged, truncated, foreign,
## wrong-typed and newer files are refused with a clear message; writes are atomic and keep a backup.

const DIR := "user://test_saves"


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		DirAccess.make_dir_recursive_absolute(DIR)
		return
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


## The save layout around an arbitrary payload (for files the game itself would never write).
func _wrap(payload: PackedByteArray, version: int = SaveIO.FORMAT_VERSION) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(payload)
	var head := StreamPeerBuffer.new()
	head.big_endian = false
	head.put_data(SaveIO.MAGIC.to_ascii_buffer())
	head.put_u32(version)
	head.put_u64(payload.size())
	head.put_data(h.finish())
	var out := head.data_array
	out.append_array(payload)
	return out


func _refused(bytes: PackedByteArray, part: String, label: String) -> void:
	var res := SaveIO.decode(bytes)
	if check(not bool(res["ok"]), "%s is refused" % label):
		has_text(str(res["msg"]), part, "%s: the message explains why" % label)
		check(res["state"] == null, "%s: no state comes out" % label)


func _game() -> GameState:
	var st := new_game(81)
	play(st, 30)
	return st


func test_round_trip_keeps_every_field() -> void:
	var st := _game()
	var bytes := SaveIO.encode(st)
	var res := SaveIO.decode(bytes)
	check(bool(res["ok"]), "a fresh save loads: %s" % str(res["msg"]))
	var back: GameState = res["state"]
	eq(back.digest(), st.digest(), "the loaded state matches the saved one field for field")
	eq(back.turn, st.turn, "cycle")
	note("save of a small galaxy at cycle %d: %d bytes" % [st.turn, bytes.size()])


func test_a_loaded_game_continues_identically() -> void:
	_clean()
	var st := new_game(82)
	play(st, 40)
	var path := DIR + "/continue.rbe"
	var saved := SaveIO.save(st, path)
	check(bool(saved["ok"]), "the game saves: %s" % str(saved["msg"]))
	var res := SaveIO.load_file(path)
	if not check(bool(res["ok"]), "the save loads: %s" % str(res["msg"])):
		return
	var other: GameState = res["state"]
	play(st, 40)
	play(other, 40)
	eq(other.turn, st.turn, "both games reached the same cycle")
	var same := other.digest() == st.digest()
	check(same, "the loaded game and the original are identical forty cycles later")
	if not same:
		var a := st.section_digests()
		var b := other.section_digests()
		var diff := PackedStringArray()
		for k in a.keys():
			if a[k] != b.get(k):
				diff.append(str(k))
		note("fields that diverged: " + ", ".join(diff))
	_clean()


func test_damaged_files_are_refused() -> void:
	var bytes := SaveIO.encode(_game())
	var flipped := bytes.duplicate()
	flipped[SaveIO.HEADER_SIZE + 200] = flipped[SaveIO.HEADER_SIZE + 200] ^ 0xFF
	_refused(flipped, "damaged", "a file with one flipped byte")
	_refused(bytes.slice(0, bytes.size() >> 1), "truncated", "a file cut in half")
	_refused(bytes.slice(0, 20), "truncated", "a file shorter than its header")
	var longer := bytes.duplicate()
	longer.append_array(PackedByteArray([0, 0, 0]))
	_refused(longer, "unexpected bytes", "a file with bytes after its data")


func test_foreign_and_newer_files_are_refused() -> void:
	var junk := "\u0089PNG not a save at all, just some text that is long enough to pass the header check".to_utf8_buffer()
	_refused(junk, "not a Ronin", "a foreign file")
	_refused(PackedByteArray(), "truncated", "an empty file")
	var st := _game()
	var newer := _wrap(var_to_bytes(st.to_dict()), SaveIO.FORMAT_VERSION + 1)
	_refused(newer, "newer version", "a file from a newer format")
	var d := st.to_dict()
	d["schema"] = GameState.SCHEMA + 1
	_refused(SaveIO.encode_dict(d), "newer version", "a state from a newer schema")
	_refused(_wrap(var_to_bytes([1, 2, 3])), "not a game state", "a valid file holding an array")


func test_wrong_types_and_values_are_refused() -> void:
	var st := _game()
	var base := st.to_dict()
	var d := base.duplicate()
	d["stocks"] = PackedInt32Array([1, 2, 3])
	_refused(SaveIO.encode_dict(d), "wrong type", "stocks stored as 32-bit integers")
	d = base.duplicate()
	d["turn"] = "12"
	_refused(SaveIO.encode_dict(d), "wrong type", "the cycle stored as text")
	d = base.duplicate()
	d.erase("known")
	_refused(SaveIO.encode_dict(d), "lacks", "a state without its charts")
	d = base.duplicate()
	var owners: PackedInt32Array = (d["col_owner"] as PackedInt32Array).duplicate()
	owners[0] = 9
	d["col_owner"] = owners
	_refused(SaveIO.encode_dict(d), "outside", "a colony owned by a civilisation that does not exist")
	d = base.duplicate()
	var stocks: PackedInt64Array = (d["stocks"] as PackedInt64Array).duplicate()
	stocks[Rules.R_ORE] = -5
	d["stocks"] = stocks
	_refused(SaveIO.encode_dict(d), "negative", "a negative stock of ore")
	d = base.duplicate()
	var pops: PackedFloat64Array = (d["col_pop"] as PackedFloat64Array).duplicate()
	pops[0] = NAN
	d["col_pop"] = pops
	_refused(SaveIO.encode_dict(d), "outside", "a population that is not a number")
	d = base.duplicate()
	d["seed"] = int(d["seed"]) + 1
	_refused(SaveIO.encode_dict(d), "does not match its seed", "a galaxy that does not match its seed")
	d = base.duplicate()
	var paths: Array = (d["fl_path"] as Array).duplicate()
	var far := 0
	var dist := st.galaxy.hops_from(PackedInt32Array([st.fl_star[0]]))
	for s in st.galaxy.star_count:
		if dist[s] > dist[far]:
			far = s
	paths[0] = PackedInt32Array([far])
	d["fl_path"] = paths
	_refused(SaveIO.encode_dict(d), "no lane joins", "a route that jumps across the galaxy")
	d = base.duplicate()
	var pend: Array = []
	pend.append({"id": 1, "kind": 99, "e": 0, "star": -1, "arg": 0, "other": -1, "turn": 1})
	d["pending"] = pend
	_refused(SaveIO.encode_dict(d), "out of range", "an event of an unknown kind")
	# A battle side without the colony flag and damage figure the reports sheet reads (review, wave 2).
	d = base.duplicate()
	var side := {"owner": 0, "name": "SOL", "ships": 1, "lost": 0, "hp0": 10.0, "hp1": 10.0}
	d["reports"] = [{"type": "battle", "turn": 3, "star": 0, "lines": PackedStringArray(), "summary": PackedStringArray(),
		"outcome": "", "sides": [side], "series": [], "rounds": 0, "winner": 0}]
	_refused(SaveIO.encode_dict(d), "battle side is malformed", "a battle side without its colony flag")
	side["colony"] = false
	side["dealt"] = 0.0
	var res := SaveIO.decode(SaveIO.encode_dict(d))
	check(bool(res["ok"]), "the same report with every field loads: %s" % str(res["msg"]))


func test_saving_is_atomic_and_keeps_a_backup() -> void:
	_clean()
	var path := DIR + "/slot.rbe"
	var st := new_game(83)
	play(st, 5)
	var first_turn := st.turn
	check(bool(SaveIO.save(st, path)["ok"]), "first save")
	check(not FileAccess.file_exists(SaveIO.backup_path(path)), "no backup before a second save")
	play(st, 3)
	check(bool(SaveIO.save(st, path)["ok"]), "second save over the first")
	check(not FileAccess.file_exists(path + ".tmp"), "no temporary file is left behind")
	var bak := SaveIO.load_file(SaveIO.backup_path(path))
	check(bool(bak["ok"]), "the backup loads: %s" % str(bak["msg"]))
	if bool(bak["ok"]):
		eq((bak["state"] as GameState).turn, first_turn, "the backup holds the previous save")
	var cur := SaveIO.load_file(path)
	eq((cur["state"] as GameState).turn, st.turn, "the save holds the newest state")
	_clean()


func test_load_menu_descriptions() -> void:
	_clean()
	var path := DIR + "/menu.rbe"
	eq(SaveIO.describe(path), "EMPTY", "an empty slot")
	var st := new_game(84)
	SaveIO.save(st, path)
	has_text(SaveIO.describe(path), "CYCLE 001", "a save shows its cycle")
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() - 1] = bytes[bytes.size() - 1] ^ 0x55
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	eq(SaveIO.describe(path), "DAMAGED", "a damaged save")
	var g := FileAccess.open(path, FileAccess.WRITE)
	g.store_string("hello")
	g.close()
	eq(SaveIO.describe(path), "NOT A SAVE", "a foreign file")
	var missing := SaveIO.load_file(DIR + "/nothing.rbe")
	check(not bool(missing["ok"]), "loading a missing file fails cleanly")
	_clean()
