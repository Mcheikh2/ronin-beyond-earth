class_name Diplomacy
extends RefCounted
## Contact, treaties, war and peace, and opinion. Opinion is never a hidden number: it is the sum of the
## named modifiers that [method opinion_breakdown] returns, which the diplomacy screen lists line by line.

const MEM_GIFT := 0
const MEM_BROKEN := 1
const MEM_SHIPS := 2
const MEM_IMPRESSION := 3
const MEM_WAR := 4
const MEM_EVENT := 5
const MEM_COLONY := 6
const MEM_CANCELLED := 7
const MEM_RACE := 8
const MEM_NAMES := ["Gifts received", "Broke a treaty", "Ships destroyed", "First impression", "Recent war",
	"Shared history", "Colony taken", "Cancelled a treaty", "Racing us to the archive"]
## Opinion points that fade per cycle, per memory kind.
const MEM_DECAY := [0.8, 0.4, 0.8, 0.2, 0.5, 0.4, 0.25, 0.5, 0.1]
const MEM_CAP := [30.0, 60.0, 40.0, 15.0, 40.0, 30.0, 50.0, 30.0, 40.0]

const TREATY_OPINION := [6, 10, 8, 15]
const ALLIANCE_MIN_NAP_CYCLES := 8
const PEACE_MIN_WAR_CYCLES := 5
const TRUCE_CYCLES := 15


static func _i(st: GameState, a: int, b: int) -> int:
	return a * st.empire_count + b


static func _set_state(st: GameState, a: int, b: int, state: int) -> void:
	st.dip_state[_i(st, a, b)] = state
	st.dip_state[_i(st, b, a)] = state
	st.dip_since[_i(st, a, b)] = st.turn
	st.dip_since[_i(st, b, a)] = st.turn


static func _set_treaty(st: GameState, a: int, b: int, bit: int, on: bool) -> void:
	var v := st.dip_treaty[_i(st, a, b)]
	v = (v | bit) if on else (v & ~bit)
	st.dip_treaty[_i(st, a, b)] = v
	st.dip_treaty[_i(st, b, a)] = v
	if bit == Rules.TR_NAP and on:
		st.dip_nap[_i(st, a, b)] = st.turn
		st.dip_nap[_i(st, b, a)] = st.turn


## Add an opinion memory held by [param holder] about [param target].
static func remember(st: GameState, holder: int, target: int, kind: int, amount: float) -> void:
	if holder < 0 or target < 0 or holder == target:
		return
	for m in st.mem_from.size():
		if st.mem_from[m] == holder and st.mem_to[m] == target and st.mem_kind[m] == kind:
			var cap: float = MEM_CAP[kind]
			st.mem_amount[m] = clampf(st.mem_amount[m] + amount, -cap, cap)
			return
	st.mem_from.append(holder)
	st.mem_to.append(target)
	st.mem_kind.append(kind)
	var cap2: float = MEM_CAP[kind]
	st.mem_amount.append(clampf(amount, -cap2, cap2))


## Memories fade each cycle; spent ones are removed.
static func decay(st: GameState) -> void:
	var keep := PackedInt32Array()
	for m in st.mem_from.size():
		var rate: float = MEM_DECAY[st.mem_kind[m]]
		var a := st.mem_amount[m]
		a = maxf(0.0, a - rate) if a > 0.0 else minf(0.0, a + rate)
		st.mem_amount[m] = a
		if absf(a) >= 0.05:
			keep.append(m)
	if keep.size() == st.mem_from.size():
		return
	var nf := PackedInt32Array()
	var nt := PackedInt32Array()
	var nk := PackedInt32Array()
	var na := PackedFloat64Array()
	for m in keep:
		nf.append(st.mem_from[m])
		nt.append(st.mem_to[m])
		nk.append(st.mem_kind[m])
		na.append(st.mem_amount[m])
	st.mem_from = nf
	st.mem_to = nt
	st.mem_kind = nk
	st.mem_amount = na


static func first_contact(st: GameState, a: int, b: int) -> void:
	_set_state(st, a, b, Rules.D_PEACE)
	for pair in [[a, b], [b, a]]:
		var holder: int = pair[0]
		var target: int = pair[1]
		if st.personality(holder) >= 0:
			var roll := st.rng("contact", holder * 16 + target).range_float(-6.0, 8.0)
			remember(st, holder, target, MEM_IMPRESSION, roll)
	var where := -1
	for s in st.galaxy.star_count:
		if st.visible[st.idx(a, s)] == 1 and (st.star_owner[s] == b):
			where = s
			break
	for e in [a, b]:
		var other: int = b if e == a else a
		st.add_log(e, GameState.LOG_DIPLOMACY, "First contact with the %s." % st.empire_name(other), where)
	if a == 0 or b == 0:
		var other_e: int = b if a == 0 else a
		st.reports.append({"type": "contact", "turn": st.turn, "other": other_e, "star": where})


## The named parts of the opinion [param a] holds of [param b]: an Array of [label, value] pairs.
static func opinion_breakdown(st: GameState, a: int, b: int) -> Array:
	var out: Array = []
	if a < 0 or b < 0 or a == b:
		return out
	var p := st.personality(a)
	if p >= 0:
		out.append(["Temperament (%s)" % Rules.PERSONALITIES[p]["name"], int(Rules.PERSONALITIES[p]["baseline"])])
	var aff: int = Rules.AFFINITY[st.emp_species[a]][st.emp_species[b]]
	if aff != 0:
		out.append(["How %s see %s" % [Rules.SPECIES[st.emp_species[a]]["people"], Rules.SPECIES[st.emp_species[b]]["people"]], aff])
	if st.has_tech(b, Rules.T_XENOLING):
		out.append(["They speak our language", 10])
	var overlap := 0
	var S := st.galaxy.star_count
	for s in S:
		if st.supplied[a * S + s] == 1 and st.supplied[b * S + s] == 1:
			overlap += 1
	if overlap > 0:
		out.append(["Shared border (%d systems)" % overlap, -mini(20, overlap * 2)])
	for k in 4:
		if st.has_treaty(a, b, Rules.TREATY_BITS[k]):
			out.append(["%s treaty" % Rules.TREATY_LABELS[k], int(TREATY_OPINION[k])])
	if st.dstate(a, b) == Rules.D_WAR:
		out.append(["At war", -40])
	for c in st.empire_count:
		if c != a and c != b and st.emp_alive[c] == 1 and st.dstate(a, c) == Rules.D_WAR and st.dstate(b, c) == Rules.D_WAR:
			out.append(["Common enemy: %s" % st.empire_short(c), 12])
			break
	var wary := wariness(st, a, b)
	if wary != 0:
		out.append(["Wary of their power", wary])
	for m in st.mem_from.size():
		if st.mem_from[m] == a and st.mem_to[m] == b:
			var v := int(round(st.mem_amount[m]))
			if v != 0:
				out.append([MEM_NAMES[st.mem_kind[m]], v])
	return out


## The anti-snowball modifier: every civilisation grows wary of an empire much stronger than the rest.
static func wariness(st: GameState, a: int, b: int) -> int:
	var p := st.personality(a)
	if p < 0:
		return 0
	var others := 0.0
	var n := 0
	for c in st.empire_count:
		if c != b and st.emp_alive[c] == 1:
			others += st.power(c)
			n += 1
	if n == 0:
		return 0
	var mean := others / float(n)
	if mean <= 0.0:
		return 0
	var ratio := st.power(b) / mean
	if ratio <= 1.4:
		return 0
	var fear: float = Rules.PERSONALITIES[p]["fear"]
	return -mini(30, int(round((ratio - 1.4) * 40.0 * fear)))


static func opinion(st: GameState, a: int, b: int) -> int:
	var total := 0
	for row in opinion_breakdown(st, a, b):
		total += int(row[1])
	return clampi(total, -100, 100)


## Why [param a] cannot propose [param bit] to [param b]; empty when it can.
static func proposal_blocker(st: GameState, a: int, b: int, bit: int) -> String:
	if not st.met(a, b) or st.emp_alive[b] == 0:
		return "No contact."
	if st.dstate(a, b) == Rules.D_WAR:
		return "You are at war."
	if st.has_treaty(a, b, bit):
		return "The treaty is already in force."
	if bit == Rules.TR_RESEARCH and not st.has_tech(a, Rules.T_XENOLING):
		return "Needs XENOLINGUISTICS."
	if bit == Rules.TR_ALLIANCE:
		if not st.has_tech(a, Rules.T_EXCHANGE):
			return "Needs CULTURAL EXCHANGE."
		if not st.has_treaty(a, b, Rules.TR_NAP):
			return "Needs a non-aggression treaty first."
		if st.turn - nap_since(st, a, b) < ALLIANCE_MIN_NAP_CYCLES:
			return "The non-aggression treaty must stand %d cycles first." % ALLIANCE_MIN_NAP_CYCLES
	return ""


## Cycle in which the current non-aggression treaty was signed.
static func nap_since(st: GameState, a: int, b: int) -> int:
	return st.dip_nap[_i(st, a, b)]


## Would AI [param b] accept [param bit] from [param a]? Returns [accept, reason].
static func ai_accepts(st: GameState, b: int, a: int, bit: int) -> Array:
	var p := st.personality(b)
	if p < 0:
		return [false, "Not an AI civilisation."]
	var k := Rules.TREATY_BITS.find(bit)
	var need: int = Rules.PERSONALITIES[p]["accept"][k]
	var op := opinion(st, b, a)
	if op < need:
		return [false, "The %s decline: their opinion of you is %d, they need %d." % [st.empire_short(b), op, need]]
	if bit == Rules.TR_ALLIANCE:
		for c in st.empire_count:
			if c != a and c != b and st.dstate(a, c) == Rules.D_WAR and st.has_treaty(b, c, Rules.TR_ALLIANCE):
				return [false, "The %s will not ally against their own ally." % st.empire_short(b)]
	return [true, "The %s accept (opinion %d, needed %d)." % [st.empire_short(b), op, need]]


static func sign(st: GameState, a: int, b: int, bit: int) -> void:
	_set_treaty(st, a, b, bit, true)
	var k := Rules.TREATY_BITS.find(bit)
	for e in [a, b]:
		var other: int = b if e == a else a
		st.add_log(e, GameState.LOG_DIPLOMACY, "%s treaty signed with the %s." % [Rules.TREATY_LABELS[k], st.empire_short(other)])


static func cancel(st: GameState, a: int, b: int, bit: int) -> void:
	if not st.has_treaty(a, b, bit):
		return
	_set_treaty(st, a, b, bit, false)
	remember(st, b, a, MEM_CANCELLED, -10.0)
	var k := Rules.TREATY_BITS.find(bit)
	for e in [a, b]:
		var other: int = b if e == a else a
		st.add_log(e, GameState.LOG_DIPLOMACY, "%s treaty with the %s cancelled." % [Rules.TREATY_LABELS[k], st.empire_short(other)])


static func war_blocker(st: GameState, a: int, b: int) -> String:
	if not st.met(a, b) or st.emp_alive[b] == 0:
		return "No contact."
	if st.dstate(a, b) == Rules.D_WAR:
		return "Already at war."
	if st.turn < st.dip_truce[_i(st, a, b)]:
		return "A truce holds until cycle %d." % st.dip_truce[_i(st, a, b)]
	return ""


static func declare_war(st: GameState, a: int, b: int) -> void:
	if st.has_treaty(a, b, Rules.TR_NAP):
		# Breaking a non-aggression treaty is remembered by everyone who knows the aggressor.
		remember(st, b, a, MEM_BROKEN, -30.0)
		for c in st.empire_count:
			if c != a and c != b and st.met(c, a):
				remember(st, c, a, MEM_BROKEN, -12.0)
	st.dip_treaty[_i(st, a, b)] = 0
	st.dip_treaty[_i(st, b, a)] = 0
	_set_state(st, a, b, Rules.D_WAR)
	st.add_log(a, GameState.LOG_DIPLOMACY, "War declared on the %s." % st.empire_short(b))
	st.add_log(b, GameState.LOG_DIPLOMACY, "The %s declared war on us." % st.empire_short(a))
	# Allies of the defender answer the call.
	for c in st.empire_count:
		if c == a or c == b or st.emp_alive[c] == 0:
			continue
		if st.has_treaty(b, c, Rules.TR_ALLIANCE) and not st.has_treaty(a, c, Rules.TR_ALLIANCE) and st.dstate(a, c) != Rules.D_WAR:
			st.dip_treaty[_i(st, a, c)] = 0
			st.dip_treaty[_i(st, c, a)] = 0
			_set_state(st, a, c, Rules.D_WAR)
			st.add_log(c, GameState.LOG_DIPLOMACY, "We join our ally the %s against the %s." % [st.empire_short(b), st.empire_short(a)])
			st.add_log(a, GameState.LOG_DIPLOMACY, "The %s join the war as allies of the %s." % [st.empire_short(c), st.empire_short(b)])


static func peace_blocker(st: GameState, a: int, b: int) -> String:
	if st.dstate(a, b) != Rules.D_WAR:
		return "You are not at war."
	var cycles := st.turn - st.dip_since[_i(st, a, b)]
	if cycles < PEACE_MIN_WAR_CYCLES:
		return "Peace talks need %d cycles of war; %d so far." % [PEACE_MIN_WAR_CYCLES, cycles]
	return ""


## Would AI [param b] accept peace from [param a]? Returns [accept, reason].
static func ai_accepts_peace(st: GameState, b: int, a: int) -> Array:
	var op := opinion(st, b, a)
	var cycles := st.turn - st.dip_since[_i(st, a, b)]
	var mine := st.military(b)
	var theirs := st.military(a)
	if theirs > mine * 1.25:
		return [true, "The %s accept: your fleets outweigh theirs." % st.empire_short(b)]
	if cycles >= 20:
		return [true, "The %s accept: %d cycles of war have worn them down." % [st.empire_short(b), cycles]]
	if op >= -55:
		return [true, "The %s accept (opinion %d)." % [st.empire_short(b), op]]
	return [false, "The %s refuse: opinion %d, and they believe they are winning." % [st.empire_short(b), op]]


static func make_peace(st: GameState, a: int, b: int) -> void:
	_set_state(st, a, b, Rules.D_PEACE)
	st.dip_truce[_i(st, a, b)] = st.turn + TRUCE_CYCLES
	st.dip_truce[_i(st, b, a)] = st.turn + TRUCE_CYCLES
	remember(st, a, b, MEM_WAR, -15.0)
	remember(st, b, a, MEM_WAR, -15.0)
	for e in [a, b]:
		var other: int = b if e == a else a
		st.add_log(e, GameState.LOG_DIPLOMACY, "Peace with the %s. A truce holds for %d cycles." % [st.empire_short(other), TRUCE_CYCLES])


## Allied with every living civilisation it has met, having met them all (the Concord victory).
static func concord(st: GameState, e: int) -> bool:
	var count := 0
	for c in st.empire_count:
		if c == e or st.emp_alive[c] == 0:
			continue
		if not st.met(e, c) or not st.has_treaty(e, c, Rules.TR_ALLIANCE):
			return false
		count += 1
	return count > 0
