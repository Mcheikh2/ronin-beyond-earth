class_name DesignerSheet
extends Sheet
## The ship designer: pick a hull, fill its slots, watch the figures change and save the result as a new
## class. A saved class is fixed (ships in service keep it); retiring one takes it off the build lists.

var hull := Rules.H_FRIGATE
var mods := PackedInt32Array()
## The class loaded into the editor, or -1 for a new drawing.
var current := -1
var blueprint: Blueprint
var _list: VBoxContainer
var _hulls: HBoxContainer
var _slots: GridContainer
var _figures: VBoxContainer
var _name: LineEdit


func _ready() -> void:
	var row := UI.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 280
	left.add_child(UI.caption("Classes in service"))
	_list = UI.vbox(2)
	left.add_child(UI.scroll(_list))
	left.add_child(UI.button("NEW DRAWING", _new_drawing))
	row.add_child(left)
	var mid := UI.vbox(10)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blueprint = Blueprint.new()
	blueprint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(blueprint)
	var hrow := UI.hbox(8)
	var hl := UI.caption("Hull")
	hl.custom_minimum_size.x = 60
	hrow.add_child(hl)
	_hulls = UI.hbox(6)
	hrow.add_child(_hulls)
	mid.add_child(hrow)
	_slots = UI.grid(4, 10, 6)
	mid.add_child(_slots)
	row.add_child(mid)
	var right := UI.vbox(8)
	right.custom_minimum_size.x = 350
	_figures = UI.vbox(6)
	right.add_child(_figures)
	right.add_child(UI.spacer(false))
	right.add_child(UI.caption("Class name"))
	_name = LineEdit.new()
	_name.max_length = Orders.NAME_MAX
	_name.placeholder_text = "NAME THE CLASS"
	_name.text_submitted.connect(_on_name_submitted)
	right.add_child(_name)
	right.add_child(UI.button("SAVE CLASS", _save, "AccentButton"))
	right.add_child(UI.para("Saved classes are fixed: ships already built keep theirs. Improve a class by saving a new one and retiring the old.", 340, 13, Pal.DIM))
	row.add_child(right)


func refresh() -> void:
	if session == null or _list == null:
		return
	if mods.is_empty():
		var ds := session.st.designs_of(0)
		if ds.is_empty():
			_set_hull(Rules.H_FRIGATE)
		else:
			load_design(ds[ds.size() - 1])
			return
	_refresh_list()
	_refresh_hulls()
	_refresh_slots()
	_refresh_figures()


## Copy a saved class into the editor.
func load_design(d: int) -> void:
	var st := session.st
	current = d
	hull = st.des_hull[d]
	mods = st.design_mods(d)
	_name.text = ""
	_name.placeholder_text = "NEW NAME FOR A COPY OF %s" % st.des_name[d]
	refresh()


func _new_drawing() -> void:
	current = -1
	_name.text = ""
	_name.placeholder_text = "NAME THE CLASS"
	_set_hull(hull)


## Switch hull: drives keep the best drive we know, every other slot starts empty.
func _set_hull(h: int) -> void:
	var st := session.st
	hull = h
	var slots: Array = Rules.HULLS[h]["slots"]
	mods = PackedInt32Array()
	var drive := Rules.M_CHEM
	if st.has_tech(0, Rules.T_FOLD):
		drive = Rules.M_FOLD
	elif st.has_tech(0, Rules.T_ION):
		drive = Rules.M_ION
	for s in slots:
		mods.append(drive if int(s) == Rules.SLOT_DRIVE else -1)
	current = -1
	Sound.play("click")
	refresh()


func _refresh_list() -> void:
	var st := session.st
	UI.clear(_list)
	for d in st.designs_of(0):
		var sd := st.design(d)
		var line := UI.hbox(4)
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.toggle_mode = true
		b.button_pressed = d == current
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%-15s %s" % [st.des_name[d], sd.role()]
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.tooltip_text = "%s hull, %s, speed %.1f, attack %d" % [Rules.HULLS[st.des_hull[d]]["name"], Orders.cost_text(sd.cost), sd.speed, sd.attack]
		b.pressed.connect(load_design.bind(d))
		line.add_child(b)
		var r := UI.button("RETIRE", _retire.bind(d), "FlatButton")
		r.add_theme_font_size_override("font_size", 11)
		r.tooltip_text = "Take %s off the build lists" % st.des_name[d]
		line.add_child(r)
		_list.add_child(line)


func _refresh_hulls() -> void:
	var st := session.st
	UI.clear(_hulls)
	for h in Rules.HULLS.size():
		var row: Dictionary = Rules.HULLS[h]
		var b := Button.new()
		b.text = str(row["name"])
		b.toggle_mode = true
		b.button_pressed = h == hull
		b.focus_mode = Control.FOCUS_NONE
		var t := int(row["tech"])
		if t >= 0 and not st.has_tech(0, t):
			b.disabled = true
			b.tooltip_text = "Needs %s" % Rules.tech_name(t)
		else:
			b.tooltip_text = "%d slots, mass %d, %d hull points, %d ore + %d credits" % [(row["slots"] as Array).size(), row["mass"], row["hp"], row["ore"], row["credits"]]
		b.pressed.connect(_set_hull.bind(h))
		_hulls.add_child(b)


func _refresh_slots() -> void:
	var st := session.st
	UI.clear(_slots)
	var slots: Array = Rules.HULLS[hull]["slots"]
	for i in slots.size():
		var kind := int(slots[i])
		var cap := UI.caption("%02d %s" % [i + 1, Rules.SLOT_NAMES[kind]], Pal.ORANGE if kind == Rules.SLOT_DRIVE else Pal.DIM)
		cap.custom_minimum_size.x = 110
		_slots.add_child(cap)
		var ob := OptionButton.new()
		ob.fit_to_longest_item = false
		ob.clip_text = true
		ob.custom_minimum_size.x = 240
		ob.focus_mode = Control.FOCUS_NONE
		ob.add_item("EMPTY", 0)
		var sel := 0
		for m in Rules.MODULES.size():
			var row: Dictionary = Rules.MODULES[m]
			if int(row["slot"]) != kind:
				continue
			var t := int(row["tech"])
			var known := t < 0 or st.has_tech(0, t)
			ob.add_item(str(row["name"]) if known else "%s  LOCKED" % row["name"], m + 1)
			var at := ob.item_count - 1
			ob.set_item_tooltip(at, module_summary(m) if known else "Needs %s. %s" % [Rules.tech_name(t), module_summary(m)])
			if not known:
				ob.set_item_disabled(at, true)
			if mods[i] == m:
				sel = at
		ob.select(sel)
		ob.item_selected.connect(_on_slot.bind(i, ob))
		_slots.add_child(ob)


## One line of figures for a module, for tooltips.
static func module_summary(m: int) -> String:
	var row: Dictionary = Rules.MODULES[m]
	var parts: PackedStringArray = ["mass %d" % int(row["mass"])]
	for key in ["thrust", "attack", "hp", "shield", "supply", "sensor"]:
		var v := int(row.get(key, 0))
		if v != 0:
			parts.append("%s %d" % [key, v])
	var p := int(row["power"])
	if p != 0:
		parts.append("power %+d" % p)
	var cost := PackedInt32Array([int(row.get("credits", 0)), int(row.get("ore", 0)), int(row.get("vol", 0)), int(row.get("iso", 0))])
	parts.append("costs " + Orders.cost_text(cost))
	return ", ".join(parts)


func _on_slot(index: int, slot: int, ob: OptionButton) -> void:
	mods[slot] = ob.get_item_id(index) - 1
	Sound.play("click")
	_refresh_figures()


func _refresh_figures() -> void:
	var st := session.st
	var sd := ShipDesign.compute(hull, mods, st.tech_row(0))
	blueprint.show_design(hull, mods, sd)
	UI.clear(_figures)
	_figures.add_child(UI.caption("Figures of this drawing"))
	var rows: Array = [
		["Role", sd.role()],
		["Mass", "%d" % sd.mass],
		["Thrust", "%d" % sd.thrust],
		["Speed", "%.1f LY per cycle" % sd.speed],
		["Power", "%+d spare" % sd.power, Pal.ALERT if sd.power < 0 else Pal.CREAM],
		["Hull points", "%d" % sd.hp],
		["Attack", "%d per round" % sd.attack],
		["Screens", ("-%d per hit taken" % sd.shield) if sd.shield > 0 else "none"],
		["Sensors", "%d lane%s" % [sd.sensor, "" if sd.sensor == 1 else "s"]],
		["Supply", "%d cycles beyond our lanes" % sd.supply],
		["Cost", Orders.cost_text(sd.cost)],
		["Upkeep", "%d credits per cycle" % sd.upkeep],
		["Build time", "%d cycle%s" % [sd.build_cycles, "" if sd.build_cycles == 1 else "s"]],
	]
	_figures.add_child(Sheet.facts(rows, 110))
	if sd.is_valid():
		_figures.add_child(UI.label("BUILDABLE", 13, Pal.ORANGE))
	else:
		for e in sd.errors:
			_figures.add_child(UI.para(e, 340, 13, Pal.ALERT))


func _on_name_submitted(_text: String) -> void:
	_save()


func _save() -> void:
	var st := session.st
	var text := _name.text
	if text.strip_edges() == "" and current >= 0:
		text = "%s II" % st.des_name[current]
	var res := Orders.save_design(st, 0, text, hull, mods)
	if session.order(res):
		Sound.play("research")
		current = int(res.get("design", -1))
		_name.text = ""
		refresh()


func _retire(d: int) -> void:
	if session.order(Orders.retire_design(session.st, 0, d)):
		if current == d:
			current = -1
		refresh()
