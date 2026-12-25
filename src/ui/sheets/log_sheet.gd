class_name LogSheet
extends Sheet
## The Directorate's log, newest first, filtered by kind. Entries tied to a star open it on the chart.

signal show_star(s: int)

const FILTERS := [["ALL", -1], ["EXPLORATION", GameState.LOG_EXPLORE], ["COLONIES", GameState.LOG_COLONY],
	["RESEARCH", GameState.LOG_RESEARCH], ["DIPLOMACY", GameState.LOG_DIPLOMACY], ["COMBAT", GameState.LOG_COMBAT],
	["EVENTS", GameState.LOG_EVENT], ["WARNINGS", GameState.LOG_WARNING]]
const SHOWN_MAX := 300

var _filter := -1
var _bar: HBoxContainer
var _rows: VBoxContainer


func _ready() -> void:
	_bar = UI.hbox(6)
	body.add_child(_bar)
	_rows = UI.vbox(1)
	body.add_child(UI.scroll(_rows))


func refresh() -> void:
	if session == null or _rows == null:
		return
	var st := session.st
	UI.clear(_bar)
	for item in FILTERS:
		var b := Button.new()
		b.text = str(item[0])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = int(item[1]) == _filter
		b.pressed.connect(_set_filter.bind(int(item[1])))
		_bar.add_child(b)
	UI.clear(_rows)
	var n := 0
	for i in range(st.log_entries.size() - 1, -1, -1):
		var e: Dictionary = st.log_entries[i]
		if int(e["e"]) != 0:
			continue
		var k := int(e["k"])
		if _filter >= 0 and k != _filter:
			continue
		var b2 := Button.new()
		b2.theme_type_variation = "FlatButton"
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b2.focus_mode = Control.FOCUS_NONE
		b2.text = "%03d   %s" % [int(e["t"]), str(e["x"])]
		b2.add_theme_font_size_override("font_size", 13)
		b2.add_theme_color_override("font_color", Hud.log_color(k))
		b2.clip_text = true
		var s := int(e["s"])
		if s >= 0:
			b2.tooltip_text = "Show %s on the chart" % st.galaxy.star_name[s]
			b2.pressed.connect(_show.bind(s))
		_rows.add_child(b2)
		n += 1
		if n >= SHOWN_MAX:
			break
	set_heading("LOG", "%d ENTRIES SHOWN" % n)


func _set_filter(k: int) -> void:
	_filter = k
	refresh()


func _show(s: int) -> void:
	show_star.emit(s)
