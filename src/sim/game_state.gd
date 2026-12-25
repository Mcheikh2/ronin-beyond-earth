class_name GameState
extends RefCounted
## The whole mutable state of a game, as typed packed arrays, plus the immutable Galaxy it is played on.
## Rules live in the system classes (Orders, Economy, Combat, Diplomacy, Events, CivAI, TurnResolver);
## this class holds data, derived caches and queries. Empire 0 is the player.
##
## All randomness in play is drawn from streams keyed by (seed, cycle, purpose, entity) through [method rng],
## so no generator state exists between cycles: saving the arrays below is enough for a loaded game to
## continue exactly as the original would have.

const SCHEMA := 1

const K_UNKNOWN := 0
const K_CHARTED := 1
const K_VISITED := 2
const K_SURVEYED := 3

const TASK_IDLE := 0
const TASK_MOVE := 1
const TASK_SURVEY := 2
const TASK_NAMES := ["IDLE", "UNDER WAY", "SURVEYING"]

const LOG_INFO := 0
const LOG_EXPLORE := 1
const LOG_COLONY := 2
const LOG_RESEARCH := 3
const LOG_DIPLOMACY := 4
const LOG_COMBAT := 5
const LOG_EVENT := 6
const LOG_ECONOMY := 7
const LOG_WARNING := 8

const OUT_NONE := 0
const OUT_VICTORY := 1
const OUT_DEFEAT := 2

const LEDGER_PRODUCED := 0
const LEDGER_CONSUMED := 1
const LEDGER_SPENT := 2
const LEDGER_TRADED := 3
const LEDGER_EVENTS := 4
const LEDGER_KINDS := 5

const DESIGN_NAMES := [
	["PATHFINDER", "SETTLER", "PROSPECTOR", "PICKET"],
	["LISTENER", "SEEDHOLD", "QUARRY", "WARDSONG"],
	["SURVEYOR", "HABITAT BARGE", "DREDGE", "ESCORT"],
	["OUTRIDER", "BROODSHIP", "STONE TALON", "TALON"],
]

var galaxy: Galaxy
var seed_value: int = 0
var size_class: int = 1
var empire_count: int = 0
var turn: int = 1
var outcome: int = OUT_NONE
var outcome_kind: String = ""
var outcome_text: String = ""
var victory_mask: int = Rules.VIC_ALL

# --- empires (E) ---
var emp_species: PackedInt32Array = PackedInt32Array()
var emp_alive: PackedByteArray = PackedByteArray()
var emp_research: PackedInt32Array = PackedInt32Array()
var emp_research_bank: PackedInt32Array = PackedInt32Array()
var emp_debt_cycles: PackedInt32Array = PackedInt32Array()
var emp_array: PackedInt32Array = PackedInt32Array()          # -1 not started, else cycles built
var emp_dominance: PackedInt32Array = PackedInt32Array()
var emp_serial: PackedInt32Array = PackedInt32Array()
var emp_shortage: PackedByteArray = PackedByteArray()          # volatiles ran short last cycle
var emp_funding: PackedByteArray = PackedByteArray()           # laboratory grant level 0..FUNDING_MAX
var emp_carry: PackedFloat64Array = PackedFloat64Array()       # E * RES * 2 (production, consumption)
var emp_rcarry: PackedFloat64Array = PackedFloat64Array()      # research fraction
var stocks: PackedInt64Array = PackedInt64Array()              # E * RES
var ledger: PackedInt64Array = PackedInt64Array()              # E * RES * LEDGER_KINDS, this cycle
var ledger_last: PackedInt64Array = PackedInt64Array()         # the previous cycle's ledger
var research_last: PackedInt32Array = PackedInt32Array()       # research points earned last cycle
var tech_progress: PackedInt32Array = PackedInt32Array()       # E * T
var tech_done: PackedByteArray = PackedByteArray()             # E * T
var known: PackedByteArray = PackedByteArray()                 # E * S

# --- stars and planets (mutable parts) ---
var anomaly: PackedByteArray = PackedByteArray()               # S: anomaly still waiting for a survey

# --- colonies (C) ---
var col_planet: PackedInt32Array = PackedInt32Array()
var col_owner: PackedInt32Array = PackedInt32Array()
var col_pop: PackedFloat64Array = PackedFloat64Array()
var col_founded: PackedInt32Array = PackedInt32Array()
var col_plague: PackedInt32Array = PackedInt32Array()
var col_flare: PackedInt32Array = PackedInt32Array()
var col_siege: PackedInt32Array = PackedInt32Array()
var col_siege_by: PackedInt32Array = PackedInt32Array()
var col_home: PackedInt32Array = PackedInt32Array()            # empire whose homeworld this is, or -1

# --- outposts (O) ---
var out_owner: PackedInt32Array = PackedInt32Array()
var out_kind: PackedByteArray = PackedByteArray()              # 0 planet, 1 belt
var out_target: PackedInt32Array = PackedInt32Array()
var out_star: PackedInt32Array = PackedInt32Array()

# --- designs (D) ---
var des_owner: PackedInt32Array = PackedInt32Array()
var des_hull: PackedInt32Array = PackedInt32Array()
var des_mods: PackedInt32Array = PackedInt32Array()            # D * MAX_SLOTS, -1 empty
var des_name: PackedStringArray = PackedStringArray()
var des_obsolete: PackedByteArray = PackedByteArray()

# --- fleets (F) ---
var fl_owner: PackedInt32Array = PackedInt32Array()
var fl_star: PackedInt32Array = PackedInt32Array()
var fl_next: PackedInt32Array = PackedInt32Array()
var fl_progress: PackedFloat64Array = PackedFloat64Array()
var fl_dest: PackedInt32Array = PackedInt32Array()
var fl_path: Array[PackedInt32Array] = []
var fl_task: PackedByteArray = PackedByteArray()
var fl_auto: PackedByteArray = PackedByteArray()               # standing order: explore on its own
var fl_supply: PackedInt32Array = PackedInt32Array()
var fl_name: PackedStringArray = PackedStringArray()
var fl_alive: PackedByteArray = PackedByteArray()
var fl_prev: PackedInt32Array = PackedInt32Array()

# --- ships (H) ---
var sh_fleet: PackedInt32Array = PackedInt32Array()
var sh_design: PackedInt32Array = PackedInt32Array()
var sh_hp: PackedFloat64Array = PackedFloat64Array()
var sh_alive: PackedByteArray = PackedByteArray()
var sh_serial: PackedInt32Array = PackedInt32Array()

# --- build queue (Q) ---
var bq_owner: PackedInt32Array = PackedInt32Array()
var bq_design: PackedInt32Array = PackedInt32Array()
var bq_star: PackedInt32Array = PackedInt32Array()
var bq_left: PackedInt32Array = PackedInt32Array()

# --- diplomacy (E * E) ---
var dip_state: PackedByteArray = PackedByteArray()
var dip_treaty: PackedByteArray = PackedByteArray()
var dip_since: PackedInt32Array = PackedInt32Array()
var dip_truce: PackedInt32Array = PackedInt32Array()          # no war declaration before this cycle
var dip_nap: PackedInt32Array = PackedInt32Array()            # cycle the non-aggression treaty was signed
var mem_from: PackedInt32Array = PackedInt32Array()
var mem_to: PackedInt32Array = PackedInt32Array()
var mem_kind: PackedInt32Array = PackedInt32Array()
var mem_amount: PackedFloat64Array = PackedFloat64Array()

# --- markets ---
var shock_good: int = -1
var shock_mult: float = 1.0
var shock_until: int = 0

# --- events, logs and reports (plain Arrays of Dictionaries with primitive values) ---
var next_event_id: int = 1
var pending: Array = []        # choices waiting for an empire: {id, kind, e, star, arg, other, turn}
var log_entries: Array = []    # {t, e, k, s, x}
var reports: Array = []        # battle and first-contact reports
var trade_last: Array = []     # last cycle's trade flows

# --- derived, rebuilt by refresh() and never saved ---
var visible: PackedByteArray = PackedByteArray()               # E * S
var supplied: PackedByteArray = PackedByteArray()              # E * S
var star_owner: PackedInt32Array = PackedInt32Array()          # S
var planet_colony: PackedInt32Array = PackedInt32Array()       # P
var planet_outpost: PackedInt32Array = PackedInt32Array()      # P
var belt_outpost: PackedInt32Array = PackedInt32Array()        # B
var _design_cache: Array = []
var _fleet_ships: Array[PackedInt32Array] = []
var _ships_dirty: bool = true


# =====================================================================================================
# setup
# =====================================================================================================

## A new game: [param civs] AI civilisations (1..3) on a galaxy of [param size_in].
static func new_game(seed_in: int, size_in: int, civs: int, victories: int = Rules.VIC_ALL) -> GameState:
	var st := GameState.new()
	st.victory_mask = victories & Rules.VIC_ALL
	st._setup(seed_in, size_in, clampi(civs, 1, 3))
	return st


func _setup(seed_in: int, size_in: int, civs: int) -> void:
	seed_value = seed_in
	size_class = size_in
	empire_count = civs + 1
	galaxy = Galaxy.generate(seed_value, size_class, empire_count)
	_allocate()
	# The player is the Directorate; the AI species are drawn from the three in a seeded order.
	var order := [1, 2, 3]
	var pick := RoninRng.new(seed_value).derive_named("setup.species")
	pick.shuffle(order)
	emp_species[0] = 0
	for e in range(1, empire_count):
		emp_species[e] = int(order[e - 1])
	for e in empire_count:
		emp_alive[e] = 1
		emp_research[e] = -1
		emp_array[e] = -1
		set_stock(e, Rules.R_CREDITS, 250)
		set_stock(e, Rules.R_ORE, 120)
		set_stock(e, Rules.R_VOL, 60)
		set_stock(e, Rules.R_ISO, 0)
		var names: Array = DESIGN_NAMES[emp_species[e]]
		var scout := add_design(e, str(names[0]), Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR, Rules.M_LAB]))
		var settler := add_design(e, str(names[1]), Rules.H_LUGGER, PackedInt32Array([Rules.M_CHEM, Rules.M_POD, Rules.M_PILE, Rules.M_BLADDER, Rules.M_SENSOR]))
		add_design(e, str(names[2]), Rules.H_LUGGER, PackedInt32Array([Rules.M_CHEM, Rules.M_RIG, Rules.M_PILE, Rules.M_BLADDER, Rules.M_ARMOUR]))
		var picket := add_design(e, str(names[3]), Rules.H_FRIGATE, PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_DRIVER, Rules.M_DRIVER, Rules.M_ARMOUR, Rules.M_PILE]))
		var home := galaxy.home_star[e]
		var hp_index := galaxy.home_planet[e]
		var c := add_colony(e, hp_index, 6.0)
		col_home[c] = e
		known[e * galaxy.star_count + home] = K_SURVEYED
		var f1 := add_fleet(e, home, "SURVEY 1")
		add_ship(f1, scout)
		var f2 := add_fleet(e, home, "COLONY 1")
		add_ship(f2, settler)
		var f3 := add_fleet(e, home, "GUARD 1")
		add_ship(f3, picket)
		add_ship(f3, picket)
	# The Quiet Builders' Sentinels: neutral guards that never move.
	var warden := add_design(Rules.NEUTRAL, "WARDEN", Rules.H_FRIGATE, PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_DRIVER, Rules.M_DRIVER, Rules.M_ARMOUR, Rules.M_PILE]))
	var bastion := add_design(Rules.NEUTRAL, "BASTION", Rules.H_MONITOR, PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_LANCE, Rules.M_LANCE, Rules.M_ARMOUR, Rules.M_ARMOUR, Rules.M_SCREEN, Rules.M_TORUS, Rules.M_PILE]))
	for s in galaxy.star_count:
		var tier := galaxy.star_sentinel[s]
		if tier == 0:
			continue
		var f := add_fleet(Rules.NEUTRAL, s, "SENTINELS")
		for i in tier + 1:
			add_ship(f, warden)
		if tier >= 3:
			add_ship(f, bastion)
	for s in galaxy.star_count:
		anomaly[s] = galaxy.star_anomaly[s]
	refresh()


func _allocate() -> void:
	var e := empire_count
	var s := galaxy.star_count
	var t := Rules.TECHS.size()
	var r := Rules.RES_COUNT
	emp_species.resize(e)
	emp_alive.resize(e)
	emp_research.resize(e)
	emp_research_bank.resize(e)
	emp_debt_cycles.resize(e)
	emp_array.resize(e)
	emp_dominance.resize(e)
	emp_serial.resize(e)
	emp_shortage.resize(e)
	emp_funding.resize(e)
	emp_carry.resize(e * r * 2)
	emp_rcarry.resize(e)
	stocks.resize(e * r)
	ledger.resize(e * r * LEDGER_KINDS)
	ledger_last.resize(e * r * LEDGER_KINDS)
	research_last.resize(e)
	tech_progress.resize(e * t)
	tech_done.resize(e * t)
	known.resize(e * s)
	anomaly.resize(s)
	dip_state.resize(e * e)
	dip_treaty.resize(e * e)
	dip_since.resize(e * e)
	dip_truce.resize(e * e)
	dip_nap.resize(e * e)


# =====================================================================================================
# entity creation
# =====================================================================================================

func add_design(e: int, design_name: String, hull: int, mods: PackedInt32Array) -> int:
	des_owner.append(e)
	des_hull.append(hull)
	des_name.append(design_name)
	des_obsolete.append(0)
	for i in Rules.MAX_SLOTS:
		des_mods.append(mods[i] if i < mods.size() else -1)
	_design_cache.append(null)
	return des_owner.size() - 1


func add_colony(e: int, planet: int, pop: float) -> int:
	col_planet.append(planet)
	col_owner.append(e)
	col_pop.append(pop)
	col_founded.append(turn)
	col_plague.append(0)
	col_flare.append(0)
	col_siege.append(0)
	col_siege_by.append(-1)
	col_home.append(-1)
	return col_planet.size() - 1


func add_outpost(e: int, kind: int, target: int) -> int:
	out_owner.append(e)
	out_kind.append(kind)
	out_target.append(target)
	out_star.append(galaxy.planet_star[target] if kind == 0 else galaxy.belt_star[target])
	return out_owner.size() - 1


func add_fleet(e: int, star: int, fleet_name: String) -> int:
	fl_owner.append(e)
	fl_star.append(star)
	fl_next.append(-1)
	fl_progress.append(0.0)
	fl_dest.append(-1)
	fl_path.append(PackedInt32Array())
	fl_task.append(TASK_IDLE)
	fl_auto.append(0)
	fl_supply.append(4)
	fl_name.append(fleet_name)
	fl_alive.append(1)
	fl_prev.append(star)
	_ships_dirty = true
	return fl_owner.size() - 1


func add_ship(f: int, d: int) -> int:
	var e := fl_owner[f]
	var serial := 0
	if e >= 0:
		emp_serial[e] += 1
		serial = emp_serial[e]
	else:
		serial = sh_fleet.size() + 1
	sh_fleet.append(f)
	sh_design.append(d)
	sh_hp.append(float(design(d).hp))
	sh_alive.append(1)
	sh_serial.append(serial)
	_ships_dirty = true
	fl_supply[f] = fleet_max_supply(f)
	return sh_fleet.size() - 1


func kill_ship(h: int) -> void:
	sh_alive[h] = 0
	sh_hp[h] = 0.0
	_ships_dirty = true
	var f := sh_fleet[h]
	if ships_of(f).is_empty():
		kill_fleet(f)


func kill_fleet(f: int) -> void:
	fl_alive[f] = 0
	fl_path[f] = PackedInt32Array()
	fl_dest[f] = -1
	fl_next[f] = -1
	fl_task[f] = TASK_IDLE
	fl_auto[f] = 0
	for h in ships_of(f):
		sh_alive[h] = 0
	_ships_dirty = true


func add_log(e: int, kind: int, text: String, star: int = -1) -> void:
	log_entries.append({"t": turn, "e": e, "k": kind, "s": star, "x": text})
	if log_entries.size() > 600:
		log_entries = log_entries.slice(log_entries.size() - 600)


# =====================================================================================================
# queries
# =====================================================================================================

func idx(e: int, s: int) -> int:
	return e * galaxy.star_count + s


func stock(e: int, r: int) -> int:
	return stocks[e * Rules.RES_COUNT + r]


func set_stock(e: int, r: int, v: int) -> void:
	stocks[e * Rules.RES_COUNT + r] = v


## Change a stock and book the change in this cycle's ledger under [param kind] (LEDGER_*). Spending and
## consumption are booked as positive amounts under their own kinds.
func book(e: int, r: int, delta: int, kind: int) -> void:
	stocks[e * Rules.RES_COUNT + r] += delta
	var signed_kinds := kind == LEDGER_TRADED or kind == LEDGER_EVENTS or kind == LEDGER_PRODUCED
	ledger[(e * Rules.RES_COUNT + r) * LEDGER_KINDS + kind] += delta if signed_kinds else -delta


func can_afford(e: int, cost: PackedInt32Array) -> bool:
	for r in Rules.RES_COUNT:
		if cost[r] > 0 and stock(e, r) < cost[r]:
			return false
	return true


func pay(e: int, cost: PackedInt32Array) -> void:
	for r in Rules.RES_COUNT:
		if cost[r] != 0:
			book(e, r, -cost[r], LEDGER_SPENT)


func has_tech(e: int, t: int) -> bool:
	if e < 0:
		return true
	return tech_done[e * Rules.TECHS.size() + t] == 1


func tech_row(e: int) -> PackedByteArray:
	if e < 0:
		return PackedByteArray()
	var n := Rules.TECHS.size()
	return tech_done.slice(e * n, e * n + n)


func tech_count(e: int) -> int:
	var n := 0
	for t in Rules.TECHS.size():
		if has_tech(e, t):
			n += 1
	return n


func tech_available(e: int, t: int) -> bool:
	if has_tech(e, t):
		return false
	for r in Rules.TECHS[t]["req"]:
		if not has_tech(e, int(r)):
			return false
	return true


func design_mods(d: int) -> PackedInt32Array:
	var hull_slots: int = (Rules.HULLS[des_hull[d]]["slots"] as Array).size()
	return des_mods.slice(d * Rules.MAX_SLOTS, d * Rules.MAX_SLOTS + hull_slots)


func design(d: int) -> ShipDesign:
	if d < _design_cache.size() and _design_cache[d] != null:
		return _design_cache[d]
	while _design_cache.size() < des_owner.size():
		_design_cache.append(null)
	var sd := ShipDesign.compute(des_hull[d], design_mods(d), tech_row(des_owner[d]))
	_design_cache[d] = sd
	return sd


## Forget computed design stats of an empire (its technologies changed).
func invalidate_designs(e: int) -> void:
	for d in des_owner.size():
		if d < _design_cache.size() and des_owner[d] == e:
			_design_cache[d] = null


func designs_of(e: int, include_obsolete: bool = false) -> PackedInt32Array:
	var out := PackedInt32Array()
	for d in des_owner.size():
		if des_owner[d] == e and (include_obsolete or des_obsolete[d] == 0):
			out.append(d)
	return out


func _rebuild_fleet_index() -> void:
	_fleet_ships.resize(fl_owner.size())
	for f in fl_owner.size():
		_fleet_ships[f] = PackedInt32Array()
	for h in sh_fleet.size():
		if sh_alive[h] == 1:
			_fleet_ships[sh_fleet[h]].append(h)
	_ships_dirty = false


func ships_of(f: int) -> PackedInt32Array:
	if _ships_dirty or _fleet_ships.size() != fl_owner.size():
		_rebuild_fleet_index()
	return _fleet_ships[f]


func fleets_of(e: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for f in fl_owner.size():
		if fl_alive[f] == 1 and fl_owner[f] == e:
			out.append(f)
	return out


## Fleets parked at a star (not in transit).
func fleets_at(s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for f in fl_owner.size():
		if fl_alive[f] == 1 and fl_star[f] == s and fl_next[f] < 0:
			out.append(f)
	return out


func fleet_docked(f: int) -> bool:
	return fl_next[f] < 0


func fleet_speed(f: int) -> float:
	var sp := INF
	for h in ships_of(f):
		sp = minf(sp, design(sh_design[h]).speed)
	return 0.0 if sp == INF else sp


func fleet_attack(f: int) -> int:
	var a := 0
	for h in ships_of(f):
		a += design(sh_design[h]).attack
	return a


func fleet_strength(f: int) -> float:
	var s := 0.0
	for h in ships_of(f):
		var d := design(sh_design[h])
		s += float(d.attack) + sh_hp[h] * 0.25 + float(d.shield) * 3.0
	return s


func fleet_max_supply(f: int) -> int:
	var m := 1 << 30
	for h in ships_of(f):
		m = mini(m, design(sh_design[h]).supply)
	return 4 if m == 1 << 30 else m


func fleet_sensor(f: int) -> int:
	var m := 1
	for h in ships_of(f):
		m = maxi(m, design(sh_design[h]).sensor)
	return m


## First ship in the fleet with a capability: "survey", "colony" or "extract"; -1 when none.
func fleet_ship_with(f: int, role: String) -> int:
	for h in ships_of(f):
		var d := design(sh_design[h])
		if (role == "survey" and d.can_survey) or (role == "colony" and d.can_colonise) or (role == "extract" and d.can_extract):
			return h
	return -1


func ship_label(h: int) -> String:
	return "%s-%d" % [des_name[sh_design[h]], sh_serial[h]]


func colonies_of(e: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in col_owner.size():
		if col_owner[c] == e:
			out.append(c)
	return out


func outposts_of(e: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for o in out_owner.size():
		if out_owner[o] == e:
			out.append(o)
	return out


func colony_star(c: int) -> int:
	return galaxy.planet_star[col_planet[c]]


func home_colony(e: int) -> int:
	for c in col_home.size():
		if col_home[c] == e:
			return c
	return -1


func total_pop(e: int) -> float:
	var p := 0.0
	for c in col_owner.size():
		if col_owner[c] == e:
			p += col_pop[c]
	return p


## A shipyard star: the homeworld, or any colony of 3 or more.
func is_yard(e: int, s: int) -> bool:
	for c in col_owner.size():
		if col_owner[c] == e and colony_star(c) == s and (col_home[c] == e or col_pop[c] >= 3.0):
			return true
	return false


func yards_of(e: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in col_owner.size():
		if col_owner[c] == e and (col_home[c] == e or col_pop[c] >= 3.0):
			var s := colony_star(c)
			if not out.has(s):
				out.append(s)
	return out


## Habitability of a planet for an empire's species, with technology bonuses (0..1).
func habitability(e: int, planet: int) -> float:
	var sp: Dictionary = Rules.SPECIES[emp_species[e]]
	var h: float = float(sp["hab"][galaxy.planet_type[planet]])
	if h <= 0.0:
		return 0.0
	if has_tech(e, Rules.T_ECOLOGY) and h < 0.6:
		h += 0.15
	if has_tech(e, Rules.T_GENES):
		h += 0.2
	return minf(h, 1.0)


func max_pop(e: int, planet: int) -> float:
	var m := float(galaxy.planet_size[planet]) * 2.6 * habitability(e, planet)
	if has_tech(e, Rules.T_GENES):
		m *= 1.2
	return m


## Why a colony can or cannot be founded on [param planet] by [param e]; empty when it can.
func colonise_blocker(e: int, planet: int) -> String:
	var s := galaxy.planet_star[planet]
	if known[idx(e, s)] < K_SURVEYED:
		return "The system has not been surveyed."
	if planet_colony[planet] >= 0 or planet_outpost[planet] >= 0:
		return "The planet is already occupied."
	if star_owner[s] >= 0 and star_owner[s] != e:
		return "Another civilisation holds this system."
	if guarded(s):
		return "Sentinels guard this system."
	if habitability(e, planet) < 0.25:
		return "Habitability %.2f is below 0.25." % habitability(e, planet)
	return ""


func outpost_blocker(e: int, kind: int, target: int) -> String:
	var s := galaxy.planet_star[target] if kind == 0 else galaxy.belt_star[target]
	if known[idx(e, s)] < K_SURVEYED:
		return "The system has not been surveyed."
	if kind == 0 and (planet_colony[target] >= 0 or planet_outpost[target] >= 0):
		return "The planet is already occupied."
	if kind == 1 and belt_outpost[target] >= 0:
		return "The belt already has an outpost."
	if star_owner[s] >= 0 and star_owner[s] != e:
		return "Another civilisation holds this system."
	if guarded(s):
		return "Sentinels guard this system."
	return ""


func guarded(s: int) -> bool:
	for f in fleets_at(s):
		if fl_owner[f] == Rules.NEUTRAL:
			return true
	return false


func is_hostile(a: int, b: int) -> bool:
	if a == b:
		return false
	if a == Rules.NEUTRAL or b == Rules.NEUTRAL:
		return true
	return dip_state[a * empire_count + b] == Rules.D_WAR


func dstate(a: int, b: int) -> int:
	return dip_state[a * empire_count + b]


func has_treaty(a: int, b: int, bit: int) -> bool:
	return (dip_treaty[a * empire_count + b] & bit) != 0


func met(a: int, b: int) -> bool:
	return a != b and dip_state[a * empire_count + b] != Rules.D_UNMET


func empire_name(e: int) -> String:
	if e < 0:
		return "SENTINELS"
	return str(Rules.SPECIES[emp_species[e]]["name"])


func empire_short(e: int) -> String:
	if e < 0:
		return "SENTINELS"
	return str(Rules.SPECIES[emp_species[e]]["short"])


func personality(e: int) -> int:
	return int(Rules.SPECIES[emp_species[e]]["personality"])


## Military strength: what the empire's armed ships add to a battle line.
func military(e: int) -> float:
	var s := 0.0
	for f in fleets_of(e):
		s += fleet_strength(f) if fleet_attack(f) > 0 else 0.0
	return s


## Overall power used by the "wary of a dominant empire" opinion modifier.
func power(e: int) -> float:
	return military(e) + 6.0 * total_pop(e) + 12.0 * colonies_of(e).size() + 4.0 * tech_count(e)


## A random stream for one purpose in this cycle. Nothing about it is stored: the same seed, cycle,
## purpose and entity always give the same numbers.
func rng(purpose: String, entity: int = 0) -> RoninRng:
	var key := RoninRng.fnv1a64(purpose.to_utf8_buffer())
	return RoninRng.new(seed_value, RoninRng.mix64(key ^ RoninRng.mix64(turn * 1000003 + entity)))


# =====================================================================================================
# derived state
# =====================================================================================================

## Rebuild every derived array: occupancy, ownership, supply, visibility, knowledge and contacts.
func refresh() -> void:
	var S := galaxy.star_count
	planet_colony.resize(galaxy.planet_star.size())
	planet_colony.fill(-1)
	planet_outpost.resize(galaxy.planet_star.size())
	planet_outpost.fill(-1)
	belt_outpost.resize(galaxy.belt_star.size())
	belt_outpost.fill(-1)
	star_owner.resize(S)
	star_owner.fill(-1)
	for c in col_planet.size():
		planet_colony[col_planet[c]] = c
		star_owner[colony_star(c)] = col_owner[c]
	for o in out_owner.size():
		if out_kind[o] == 0:
			planet_outpost[out_target[o]] = o
		else:
			belt_outpost[out_target[o]] = o
		if star_owner[out_star[o]] < 0:
			star_owner[out_star[o]] = out_owner[o]
	while _design_cache.size() < des_owner.size():
		_design_cache.append(null)
	_ships_dirty = true
	_refresh_supply()
	_refresh_visibility()


func _refresh_supply() -> void:
	var S := galaxy.star_count
	supplied.resize(empire_count * S)
	supplied.fill(0)
	for e in empire_count:
		if emp_alive[e] == 0:
			continue
		var col_src := PackedInt32Array()
		for c in colonies_of(e):
			col_src.append(colony_star(c))
		var d2 := galaxy.hops_from(col_src, 2)
		var out_src := PackedInt32Array()
		for o in outposts_of(e):
			out_src.append(out_star[o])
		var d1 := galaxy.hops_from(out_src, 1)
		for s in S:
			if d2[s] >= 0 or d1[s] >= 0:
				supplied[e * S + s] = 1
	# Allies resupply each other's fleets.
	var own := supplied.duplicate()
	for a in empire_count:
		for b in empire_count:
			if a != b and has_treaty(a, b, Rules.TR_ALLIANCE):
				for s in S:
					if own[b * S + s] == 1:
						supplied[a * S + s] = 1


func _refresh_visibility() -> void:
	var S := galaxy.star_count
	visible.resize(empire_count * S)
	visible.fill(0)
	for e in empire_count:
		if emp_alive[e] == 0:
			continue
		var optics := 1 if has_tech(e, Rules.T_OPTICS) else 0
		# Group sources by range so each range needs one breadth-first search.
		var by_range := {}
		for c in colonies_of(e):
			_add_source(by_range, 2 + optics, colony_star(c))
		for o in outposts_of(e):
			_add_source(by_range, 1 + optics, out_star[o])
		for f in fleets_of(e):
			_add_source(by_range, fleet_sensor(f), fl_star[f])
			if fl_next[f] >= 0:
				_add_source(by_range, 0, fl_next[f])
			elif known[idx(e, fl_star[f])] < K_VISITED:
				known[idx(e, fl_star[f])] = K_VISITED
		var ranges: Array = by_range.keys()
		ranges.sort()
		for rr in ranges:
			var dist := galaxy.hops_from(by_range[rr], int(rr))
			for s in S:
				if dist[s] >= 0:
					visible[e * S + s] = 1
	# Allies share what they see.
	var own := visible.duplicate()
	for a in empire_count:
		for b in empire_count:
			if a != b and has_treaty(a, b, Rules.TR_ALLIANCE):
				for s in S:
					if own[b * S + s] == 1:
						visible[a * S + s] = 1
	for i in visible.size():
		if visible[i] == 1 and known[i] == K_UNKNOWN:
			known[i] = K_CHARTED
	_check_contacts()


func _add_source(by_range: Dictionary, r: int, s: int) -> void:
	if not by_range.has(r):
		by_range[r] = PackedInt32Array()
	var arr: PackedInt32Array = by_range[r]
	arr.append(s)
	by_range[r] = arr


## First contact: an empire sees another's colony, outpost or fleet.
func _check_contacts() -> void:
	var S := galaxy.star_count
	for a in empire_count:
		if emp_alive[a] == 0:
			continue
		for b in range(a + 1, empire_count):
			if emp_alive[b] == 0 or dip_state[a * empire_count + b] != Rules.D_UNMET:
				continue
			var seen := false
			for f in fl_owner.size():
				if fl_alive[f] == 0:
					continue
				var o := fl_owner[f]
				if (o == b and visible[a * S + fl_star[f]] == 1) or (o == a and visible[b * S + fl_star[f]] == 1):
					seen = true
					break
			if not seen:
				for s in S:
					var ow := star_owner[s]
					if (ow == b and visible[a * S + s] == 1) or (ow == a and visible[b * S + s] == 1):
						seen = true
						break
			if seen:
				Diplomacy.first_contact(self, a, b)


# =====================================================================================================
# serialisation
# =====================================================================================================

const SAVED_KEYS := [
	"emp_species", "emp_alive", "emp_research", "emp_research_bank", "emp_debt_cycles", "emp_array",
	"emp_dominance", "emp_serial", "emp_shortage", "emp_funding", "emp_carry", "emp_rcarry", "stocks", "ledger", "ledger_last",
	"research_last", "tech_progress", "tech_done", "known", "anomaly",
	"col_planet", "col_owner", "col_pop", "col_founded", "col_plague", "col_flare", "col_siege", "col_siege_by", "col_home",
	"out_owner", "out_kind", "out_target", "out_star",
	"des_owner", "des_hull", "des_mods", "des_name", "des_obsolete",
	"fl_owner", "fl_star", "fl_next", "fl_progress", "fl_dest", "fl_task", "fl_auto", "fl_supply", "fl_name", "fl_alive", "fl_prev",
	"sh_fleet", "sh_design", "sh_hp", "sh_alive", "sh_serial",
	"bq_owner", "bq_design", "bq_star", "bq_left",
	"dip_state", "dip_treaty", "dip_since", "dip_truce", "dip_nap",
	"mem_from", "mem_to", "mem_kind", "mem_amount",
]


func to_dict() -> Dictionary:
	var d := {
		"schema": SCHEMA,
		"seed": seed_value,
		"size": size_class,
		"empires": empire_count,
		"fingerprint": galaxy.fingerprint(),
		"turn": turn,
		"outcome": outcome,
		"outcome_kind": outcome_kind,
		"outcome_text": outcome_text,
		"victory_mask": victory_mask,
		"shock_good": shock_good,
		"shock_mult": shock_mult,
		"shock_until": shock_until,
		"next_event_id": next_event_id,
	}
	for key in SAVED_KEYS:
		d[key] = get(key)
	var paths: Array = []
	for p in fl_path:
		paths.append(p)
	d["fl_path"] = paths
	d["pending"] = pending.duplicate(true)
	d["log_entries"] = log_entries.duplicate(true)
	d["reports"] = reports.duplicate(true)
	d["trade_last"] = trade_last.duplicate(true)
	return d


## SHA-256 of the saved form: two games with the same digest are in the same state.
func digest() -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(var_to_bytes(to_dict()))
	return h.finish().hex_encode()


## Digest per saved field, to find where two runs diverged.
func section_digests() -> Dictionary:
	var out := {}
	var d := to_dict()
	for key in d.keys():
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(var_to_bytes(d[key]))
		out[key] = h.finish().hex_encode().substr(0, 16)
	return out
