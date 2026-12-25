class_name Autopilot
extends RefCounted
## Scripted decisions for the player's empire. The 200-cycle autoplay test, the benchmark and the capture
## tour use it to drive the real game through the player's own Orders. It reads only the state and keeps no
## memory of its own, so a saved and reloaded autoplay continues exactly as the original.

const RESEARCH_ORDER := [Rules.T_DEEPCORE, Rules.T_OPTICS, Rules.T_ECOLOGY, Rules.T_ION, Rules.T_XENOLING,
	Rules.T_LANCE, Rules.T_CRACKING, Rules.T_QUARANTINE, Rules.T_TANKAGE, Rules.T_FUSION, Rules.T_EXCHANGE,
	Rules.T_SCREEN, Rules.T_MONITOR, Rules.T_ISOTOPES, Rules.T_GENES, Rules.T_FOLD, Rules.T_TORPEDO,
	Rules.T_BASELINE]
const ME := 0


## Make this cycle's decisions for the player's empire.
static func play(st: GameState) -> void:
	if st.outcome != GameState.OUT_NONE or st.emp_alive[ME] == 0:
		return
	for ev in Events.pending_for(st, ME):
		var kind: int = ev["kind"]
		var option := 0
		if kind == Events.EV_DERELICT:
			option = int(ev["id"]) % 2
		Orders.choose_event(st, ME, int(ev["id"]), option)
	if st.emp_research[ME] < 0:
		for t in RESEARCH_ORDER:
			if st.tech_available(ME, int(t)):
				Orders.set_research(st, ME, int(t))
				break
	_designs(st)
	CivAI.merge_war_fleets(st, ME)
	for f in st.fleets_of(ME):
		match CivAI.fleet_role(st, f):
			CivAI.ROLE_SCOUT:
				if st.fl_auto[f] == 0:
					Orders.set_explore(st, ME, f, true)
			CivAI.ROLE_COLONY:
				CivAI.colony_step(st, ME, f)
			CivAI.ROLE_EXTRACT:
				CivAI.outpost_step(st, ME, f)
			CivAI.ROLE_WAR:
				CivAI.war_step(st, ME, f, {"expansion": 0.7})
	_build(st)
	if st.turn % 4 == 0:
		_diplomacy(st)
	var credits := st.stock(ME, Rules.R_CREDITS)
	var level := 0 if credits < 150 else (1 if credits < 500 else (2 if credits < 1500 else 3))
	if st.emp_funding[ME] != level:
		Orders.set_funding(st, ME, level)
	if Orders.array_blocker(st, ME) == "":
		Orders.start_array(st, ME)


static func _has_design(st: GameState, design_name: String) -> bool:
	for d in st.designs_of(ME, true):
		if st.des_name[d] == design_name:
			return true
	return false


static func _designs(st: GameState) -> void:
	if st.has_tech(ME, Rules.T_LANCE) and not _has_design(st, "LANCER"):
		Orders.save_design(st, ME, "LANCER", Rules.H_FRIGATE, PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM,
			Rules.M_LANCE, Rules.M_LANCE, Rules.M_ARMOUR, Rules.M_PILE]))
	if st.has_tech(ME, Rules.T_MONITOR) and not _has_design(st, "BULWARK"):
		var drive := Rules.M_ION if st.has_tech(ME, Rules.T_FUSION) else Rules.M_CHEM
		var reactor := Rules.M_TORUS if st.has_tech(ME, Rules.T_FUSION) else Rules.M_PILE
		Orders.save_design(st, ME, "BULWARK", Rules.H_MONITOR, PackedInt32Array([drive, drive, Rules.M_LANCE,
			Rules.M_LANCE, Rules.M_LANCE, Rules.M_ARMOUR, Rules.M_ARMOUR, reactor, Rules.M_PILE]))


static func _build(st: GameState) -> void:
	var queued := 0
	for q in st.bq_owner.size():
		if st.bq_owner[q] == ME:
			queued += 1
	if queued >= 2 or st.stock(ME, Rules.R_CREDITS) < 120:
		return
	var want := 3 + int(st.turn / 25.0) + 3 * CivAI.wars(st, ME)
	var d := CivAI.next_build(st, ME, want, 2)
	if d < 0:
		return
	var sd := st.design(d)
	if st.stock(ME, Rules.R_CREDITS) - sd.cost[Rules.R_CREDITS] < 60:
		return
	Orders.queue_build(st, ME, d, st.yards_of(ME)[0])


static func _diplomacy(st: GameState) -> void:
	for x in range(1, st.empire_count):
		if st.emp_alive[x] == 0 or not st.met(ME, x):
			continue
		if st.dstate(ME, x) == Rules.D_WAR:
			if Diplomacy.peace_blocker(st, ME, x) == "":
				Orders.propose_peace(st, ME, x)
			continue
		for bit in Rules.TREATY_BITS:
			if not st.has_treaty(ME, x, int(bit)) and Diplomacy.proposal_blocker(st, ME, x, int(bit)) == "":
				Orders.propose_treaty(st, ME, x, int(bit))
				break
