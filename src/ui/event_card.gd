class_name EventCard
extends Overlay
## Decisions waiting for the Directorate (a derelict found, a treaty proposed, a peace offered), one card
## at a time. Left open, a decision takes its first option when the cycle ends, except proposals and
## peace offers, which are declined.

var session: Session


func _init() -> void:
	super(640.0)


func show_next(s: Session) -> bool:
	session = s
	UI.clear(box)
	var waiting := Events.pending_for(s.st, 0)
	if waiting.is_empty():
		return false
	var ev: Dictionary = waiting[0]
	var info := Events.describe(s.st, ev)
	var star := int(ev["star"])
	box.add_child(UI.caption("Decision %d of %d   cycle %03d%s" % [1, waiting.size(), int(ev["turn"]), ("   " + s.st.galaxy.star_name[star]) if star >= 0 else ""], Pal.ORANGE))
	box.add_child(UI.heading(str(info["title"]), 28))
	box.add_child(UI.para(str(info["text"]), 600, 16, Pal.CREAM))
	box.add_child(UI.gap(4))
	var options: Array = info["options"]
	for i in options.size():
		var b := UI.button("%d   %s" % [i + 1, options[i]], _choose.bind(int(ev["id"]), i), "AccentButton" if i == 0 else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)
	var later := UI.button("DECIDE LATER", close, "FlatButton")
	box.add_child(later)
	var kind := int(ev["kind"])
	var default_note := "declined" if kind == Events.EV_PROPOSAL or kind == Events.EV_PEACE else "answered with option 1"
	box.add_child(UI.label("Left open, it is %s when the cycle ends." % default_note, 12, Pal.DIM))
	return true


func _choose(id: int, option: int) -> void:
	var res := Orders.choose_event(session.st, 0, id, option)
	session.order(res)
	Sound.play("event")
	if not show_next(session):
		close()
