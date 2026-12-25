class_name LedgerSheet
extends Sheet
## The treasury's books: this cycle's expected income and costs line by line, last cycle's closing
## ledger per good (which always balances against the stock), local market prices and trade routes.

var _left: VBoxContainer
var _right: VBoxContainer


func _ready() -> void:
	var row := UI.hbox(30)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	_left = UI.vbox(6)
	_left.custom_minimum_size.x = 640
	row.add_child(UI.scroll(_left))
	_right = UI.vbox(6)
	row.add_child(UI.scroll(_right))


func refresh() -> void:
	if session == null or _left == null:
		return
	var st := session.st
	set_heading("LEDGER", "CYCLE %03d   %d COLONIES   %d OUTPOSTS" % [st.turn, st.colonies_of(0).size(), st.outposts_of(0).size()])
	UI.clear(_left)
	UI.clear(_right)
	var inc := Economy.income(st, 0)
	_left.add_child(UI.caption("Expected this cycle"))
	var g := UI.grid(3, 18, 3)
	var lines: Array = inc["lines"]
	for r in Rules.RES_COUNT:
		var any := false
		for line in lines:
			if int(line[1]) == r:
				any = true
		if not any:
			continue
		var head := UI.label(Rules.RES_NAMES[r], 13, Pal.WHITE, Pal.mono_bold())
		head.custom_minimum_size.x = 380
		g.add_child(head)
		g.add_child(UI.label("", 13))
		g.add_child(UI.label("", 13))
		var net := 0.0
		for line in lines:
			if int(line[1]) != r:
				continue
			var v := float(line[2])
			net += v
			var l := UI.label("   " + str(line[0]), 13, Pal.CREAM)
			g.add_child(l)
			g.add_child(_num(v))
			g.add_child(UI.label("", 13))
		g.add_child(UI.label("   NET", 13, Pal.DIM))
		g.add_child(UI.label("", 13))
		g.add_child(_num(net, true))
	_left.add_child(g)
	var rp := float(inc["research"])
	_left.add_child(UI.label("RESEARCH  +%.1f points%s" % [rp, ("  (%d research pacts)" % int(inc["pacts"])) if int(inc["pacts"]) > 0 else ""], 13, Pal.CREAM))
	var ncol := st.colonies_of(0).size()
	if ncol > Economy.ADMIN_FREE:
		_left.add_child(UI.para("Administration: past %d colonies each new world costs %d%% of taxes and research in overhead. Now keeping %d%%." % [Economy.ADMIN_FREE, int(Economy.ADMIN_STEP * 100.0), int(round(Economy.admin_efficiency(ncol) * 100.0))], 620, 13, Pal.DIM))
	if st.emp_debt_cycles[0] > 0:
		_left.add_child(UI.label("IN DEBT %d OF %d CYCLES: BANKRUPTCY ENDS THE GAME" % [st.emp_debt_cycles[0], Rules.BANKRUPT_CYCLES], 14, Pal.ALERT))
	_closing_ledger()
	_markets()


func _num(v: float, strong: bool = false) -> Label:
	var t := "%+.1f" % v if absf(v) >= 0.05 else "0.0"
	var l := UI.label(t, 13, Pal.ALERT if v < -0.05 else (Pal.WHITE if strong else Pal.CREAM))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size.x = 90
	return l


## Last cycle's ledger: opening stock + produced - consumed - spent + traded + events = closing stock.
func _closing_ledger() -> void:
	var st := session.st
	_right.add_child(UI.caption("Last cycle's books (whole units)"))
	var g := UI.grid(7, 14, 3)
	for h in ["", "PRODUCED", "CONSUMED", "SPENT", "TRADED", "EVENTS", "STOCK"]:
		var c := UI.caption(h)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(c)
	for r in Rules.RES_COUNT:
		g.add_child(UI.label(Rules.RES_SHORT[r], 13, Pal.WHITE, Pal.mono_bold()))
		var base := r * GameState.LEDGER_KINDS
		for k in GameState.LEDGER_KINDS:
			var v := int(st.ledger_last[base + k])
			var shown := v if k == GameState.LEDGER_PRODUCED or k == GameState.LEDGER_TRADED or k == GameState.LEDGER_EVENTS else -v
			var l := UI.label(Pal.signed(shown) if shown != 0 else "-", 13, Pal.ALERT if shown < 0 else Pal.CREAM)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.custom_minimum_size.x = 78
			g.add_child(l)
		var s := UI.label(Pal.num(st.stock(0, r)), 13, Pal.WHITE)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s.custom_minimum_size.x = 78
		g.add_child(s)
	_right.add_child(g)
	_right.add_child(UI.para("Spent covers ships, outposts and the Array; traded covers trade routes and gifts; events covers windfalls, salvage and losses.", 600, 12, Pal.DIM))


func _markets() -> void:
	var st := session.st
	_right.add_child(UI.hline())
	_right.add_child(UI.caption("Local prices in credits"))
	var partners: Array[int] = []
	for e in range(1, st.empire_count):
		if st.emp_alive[e] == 1 and st.has_treaty(0, e, Rules.TR_TRADE):
			partners.append(e)
	var g := UI.grid(2 + partners.size(), 18, 3)
	g.add_child(UI.caption("Good"))
	g.add_child(UI.caption("Ours"))
	for e in partners:
		g.add_child(UI.caption(st.empire_short(e), Pal.civ(st, e)))
	for r in range(1, Rules.RES_COUNT):
		g.add_child(UI.label(Rules.RES_NAMES[r], 13, Pal.CREAM))
		g.add_child(UI.label("%.2f" % Economy.price(st, 0, r), 13, Pal.WHITE))
		for e in partners:
			g.add_child(UI.label("%.2f" % Economy.price(st, e, r), 13, Pal.civ(st, e)))
	_right.add_child(g)
	if st.shock_good >= 0 and st.turn <= st.shock_until:
		_right.add_child(UI.label("MARKET SHOCK: %s prices x%.1f until cycle %d" % [Rules.RES_NAMES[st.shock_good], st.shock_mult, st.shock_until], 13, Pal.ORANGE))
	_right.add_child(UI.caption("Trade last cycle"))
	var any := false
	for t in st.trade_last:
		var td: Dictionary = t
		var a := int(td["from"])
		var b := int(td["to"])
		if a != 0 and b != 0:
			continue
		any = true
		if a < 0:
			_right.add_child(UI.label("Route revenue with the %s: +%d credits" % [st.empire_short(int(td.get("partner", 0))), int(td["cr"])], 13, Pal.CREAM))
		elif a == 0:
			_right.add_child(UI.label("Sold %d %s to the %s at %.2f: +%d credits" % [int(td["v"]), Rules.RES_NAMES[int(td["r"])].to_lower(), st.empire_short(b), float(td["p"]), int(td["cr"])], 13, Pal.CREAM))
		else:
			_right.add_child(UI.label("Bought %d %s from the %s at %.2f: -%d credits" % [int(td["v"]), Rules.RES_NAMES[int(td["r"])].to_lower(), st.empire_short(a), float(td["p"]), int(td["cr"])], 13, Pal.CREAM))
	if not any:
		_right.add_child(UI.label("No trade routes ran. A trade treaty opens one.", 13, Pal.DIM))
