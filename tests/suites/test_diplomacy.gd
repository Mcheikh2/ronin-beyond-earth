extends "res://tests/test_case.gd"
## Diplomacy states: contact, treaties and their order, war and its consequences, peace and truce,
## alliances calling allies to arms, opinion as a visible sum, proposals to the player.


func test_civilisations_start_unmet_and_meet_once() -> void:
	var st := new_game(31)
	for e in range(1, st.empire_count):
		eq(st.dstate(0, e), Rules.D_UNMET, "civilisation %d starts unmet" % e)
	check(Orders.propose_treaty(st, 0, 1, Rules.TR_NAP)["ok"] == false, "no treaty before contact")
	var reports_before := st.reports.size()
	meet(st, 0, 1)
	eq(st.dstate(0, 1), Rules.D_PEACE, "contact opens relations at peace")
	eq(st.dstate(1, 0), Rules.D_PEACE, "relations are symmetric")
	eq(st.reports.size(), reports_before + 1, "first contact files a report for the player")
	eq(str(st.reports[st.reports.size() - 1]["type"]), "contact", "the report is a contact report")


func test_contact_happens_when_empires_see_each_other() -> void:
	var st := new_game(32)
	# Park a player scout at civilisation 1's home: the next refresh sees their colony.
	var f := st.fleets_of(0)[0]
	st.fl_star[f] = st.galaxy.home_star[1]
	st.refresh()
	check(st.met(0, 1), "seeing a colony makes contact")


func test_treaties_follow_their_order() -> void:
	var st := new_game(33)
	meet(st, 0, 1)
	has_text(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_RESEARCH), "XENOLINGUISTICS", "research pacts need xenolinguistics")
	has_text(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_ALLIANCE), "CULTURAL EXCHANGE", "alliances need cultural exchange")
	learn_all(st, 0)
	has_text(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_ALLIANCE), "non-aggression", "alliances need a non-aggression treaty first")
	Diplomacy.sign(st, 0, 1, Rules.TR_NAP)
	check(st.has_treaty(0, 1, Rules.TR_NAP) and st.has_treaty(1, 0, Rules.TR_NAP), "treaties bind both sides")
	has_text(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_ALLIANCE), "must stand", "a young non-aggression treaty is not enough")
	Diplomacy.sign(st, 0, 1, Rules.TR_TRADE)
	st.turn += Diplomacy.ALLIANCE_MIN_NAP_CYCLES
	eq(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_ALLIANCE), "", "after eight cycles an alliance may be proposed (signing trade did not reset the clock)")
	has_text(Diplomacy.proposal_blocker(st, 0, 1, Rules.TR_NAP), "already", "a treaty in force cannot be signed twice")


func test_ai_answers_by_opinion() -> void:
	var st := new_game(34)
	meet(st, 0, 1)
	var p := st.personality(1)
	var need: int = Rules.PERSONALITIES[p]["accept"][0]
	# Push opinion well below the bar, then well above it, through memories the breakdown shows.
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_BROKEN, -60.0)
	var no := Diplomacy.ai_accepts(st, 1, 0, Rules.TR_NAP)
	check(not bool(no[0]), "a civilisation that dislikes us refuses (%s)" % str(no[1]))
	has_text(str(no[1]), "need %d" % need, "the refusal says what opinion is needed")
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_BROKEN, 60.0)
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_GIFT, 30.0)
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_EVENT, 30.0)
	var yes := Orders.propose_treaty(st, 0, 1, Rules.TR_NAP)
	check(bool(yes["ok"]), "a civilisation that likes us accepts: %s" % str(yes["msg"]))
	check(st.has_treaty(0, 1, Rules.TR_NAP), "and the treaty is in force")


func test_war_breaks_treaties_and_is_remembered() -> void:
	var st := new_game(35)
	meet(st, 0, 1)
	meet(st, 0, 2)
	meet(st, 1, 2)
	Diplomacy.sign(st, 0, 1, Rules.TR_NAP)
	Diplomacy.sign(st, 0, 1, Rules.TR_TRADE)
	var op_victim := Diplomacy.opinion(st, 1, 0)
	var op_witness := Diplomacy.opinion(st, 2, 0)
	var res := Orders.declare_war(st, 0, 1)
	check(bool(res["ok"]), "war can be declared: %s" % str(res["msg"]))
	eq(st.dstate(0, 1), Rules.D_WAR, "at war")
	eq(st.dip_treaty[0 * st.empire_count + 1], 0, "every treaty ends with war")
	check(Diplomacy.opinion(st, 1, 0) <= op_victim - 40, "the victim's opinion falls by war and the broken treaty (%d -> %d)" % [op_victim, Diplomacy.opinion(st, 1, 0)])
	check(Diplomacy.opinion(st, 2, 0) < op_witness, "witnesses remember a broken treaty (%d -> %d)" % [op_witness, Diplomacy.opinion(st, 2, 0)])
	check(st.is_hostile(0, 1) and st.is_hostile(1, 0), "war makes both sides hostile")
	check(not st.is_hostile(0, 2), "a third party stays at peace")


func test_peace_needs_time_and_brings_a_truce() -> void:
	var st := new_game(36)
	meet(st, 0, 1)
	Diplomacy.declare_war(st, 0, 1)
	has_text(Diplomacy.peace_blocker(st, 0, 1), "cycles of war", "peace talks need some cycles of war")
	st.turn += Diplomacy.PEACE_MIN_WAR_CYCLES
	eq(Diplomacy.peace_blocker(st, 0, 1), "", "after five cycles peace may be offered")
	Diplomacy.make_peace(st, 0, 1)
	eq(st.dstate(0, 1), Rules.D_PEACE, "peace")
	has_text(Diplomacy.war_blocker(st, 0, 1), "truce", "a truce forbids a new war at once")
	st.turn += Diplomacy.TRUCE_CYCLES
	eq(Diplomacy.war_blocker(st, 0, 1), "", "the truce ends")


func test_allies_answer_the_call() -> void:
	var st := new_game(37)
	meet(st, 0, 1)
	meet(st, 0, 2)
	meet(st, 1, 2)
	Diplomacy.sign(st, 0, 2, Rules.TR_NAP)
	Diplomacy.sign(st, 0, 2, Rules.TR_ALLIANCE)
	Diplomacy.declare_war(st, 1, 0)
	eq(st.dstate(1, 0), Rules.D_WAR, "the aggressor is at war with its target")
	eq(st.dstate(1, 2), Rules.D_WAR, "and with its target's ally")
	eq(st.dstate(0, 2), Rules.D_PEACE, "the allies stay at peace with each other")


func test_opinion_is_the_sum_of_its_reasons() -> void:
	var st := new_game(38)
	meet(st, 0, 1)
	meet(st, 1, 2)
	Diplomacy.sign(st, 0, 1, Rules.TR_NAP)
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_GIFT, 7.0)
	var rows := Diplomacy.opinion_breakdown(st, 1, 0)
	var total := 0
	var labels := PackedStringArray()
	for row in rows:
		total += int(row[1])
		labels.append(str(row[0]))
	eq(Diplomacy.opinion(st, 1, 0), clampi(total, -100, 100), "opinion is the clamped sum of the listed reasons")
	check(" | ".join(labels).contains("Non-aggression treaty"), "treaties are listed")
	check(" | ".join(labels).contains("Gifts received"), "memories are listed")
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_BROKEN, -1000.0)
	check(Diplomacy.opinion(st, 1, 0) >= -100, "opinion never falls below -100")


func test_memories_fade() -> void:
	var st := new_game(39)
	meet(st, 0, 1)
	Diplomacy.remember(st, 1, 0, Diplomacy.MEM_GIFT, 4.0)
	var n := st.mem_from.size()
	for i in 10:
		Diplomacy.decay(st)
	check(st.mem_from.size() < n, "a small gift is forgotten after ten cycles")


func test_proposals_to_the_player_wait_for_an_answer() -> void:
	var st := new_game(40)
	meet(st, 0, 1)
	var res := Orders.propose_treaty(st, 1, 0, Rules.TR_NAP)
	check(bool(res["ok"]), "a civilisation can propose to the player")
	var open := Events.pending_for(st, 0)
	eq(open.size(), 1, "the proposal waits as an event card")
	check(not st.has_treaty(0, 1, Rules.TR_NAP), "nothing is signed before the answer")
	var ans := Orders.choose_event(st, 0, int(open[0]["id"]), 0)
	check(bool(ans["ok"]), "the player can accept")
	check(st.has_treaty(0, 1, Rules.TR_NAP), "accepting signs the treaty")
	Orders.propose_treaty(st, 1, 0, Rules.TR_TRADE)
	TurnResolver.end_turn(st)
	check(not st.has_treaty(0, 1, Rules.TR_TRADE), "a proposal left open is declined when the cycle ends")


func test_concord_needs_every_civilisation_met_and_allied() -> void:
	var st := new_game(41)
	check(not Diplomacy.concord(st, 0), "no concord with nobody met")
	for e in range(1, st.empire_count):
		meet(st, 0, e)
		Diplomacy.sign(st, 0, e, Rules.TR_NAP)
		if e < st.empire_count - 1:
			Diplomacy.sign(st, 0, e, Rules.TR_ALLIANCE)
	check(not Diplomacy.concord(st, 0), "one civilisation not allied: no concord")
	Diplomacy.sign(st, 0, st.empire_count - 1, Rules.TR_ALLIANCE)
	check(Diplomacy.concord(st, 0), "everyone met and allied: concord")
