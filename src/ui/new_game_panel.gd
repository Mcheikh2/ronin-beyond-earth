class_name NewGamePanel
extends Overlay
## A new campaign: the galaxy seed (the same seed always makes the same galaxy), its size, how many
## civilisations share it, which victories count, and whether the mission brief shows.

signal start_requested(seed_value: int, size_class: int, civs: int, victories: int, brief: bool)

var _seed: LineEdit
var _size: OptionButton
var _civs: OptionButton
var _vic: Array[CheckBox] = []
var _brief: CheckBox
var _msg: Label


func _init() -> void:
	super(620.0)


func _ready() -> void:
	box.add_child(UI.caption("New campaign"))
	box.add_child(UI.heading("THE DIRECTORATE'S CHARTER", 28))
	var g := UI.grid(2, 16, 10)
	g.add_child(_cap("Galaxy seed"))
	var srow := UI.hbox(8)
	_seed = LineEdit.new()
	_seed.custom_minimum_size.x = 200
	_seed.max_length = 9
	_seed.text = str(1 + randi() % 999999)
	srow.add_child(_seed)
	srow.add_child(UI.button("RANDOM", _random_seed, "FlatButton"))
	g.add_child(srow)
	g.add_child(_cap("Galaxy size"))
	_size = OptionButton.new()
	for i in Galaxy.SIZE_NAMES.size():
		_size.add_item("%s   %d stars" % [Galaxy.SIZE_NAMES[i], Galaxy.SIZE_STARS[i]])
	_size.select(Galaxy.SIZE_STANDARD)
	g.add_child(_size)
	g.add_child(_cap("Civilisations"))
	_civs = OptionButton.new()
	for n in [1, 2, 3]:
		_civs.add_item("%d besides us" % n)
	_civs.select(2)
	g.add_child(_civs)
	box.add_child(g)
	box.add_child(UI.caption("Victories that count (defeats always do)"))
	for i in Rules.VICTORY_NAMES.size():
		var cb := CheckBox.new()
		cb.text = str(Rules.VICTORY_NAMES[i])
		cb.button_pressed = true
		_vic.append(cb)
		box.add_child(cb)
	_brief = CheckBox.new()
	_brief.text = "Show the mission brief (first steps)"
	_brief.button_pressed = Settings.tutorial
	box.add_child(_brief)
	_msg = UI.label("", 13, Pal.ALERT)
	box.add_child(_msg)
	var row := UI.hbox(8)
	row.add_child(UI.button("BEGIN", begin, "AccentButton"))
	row.add_child(UI.button("BACK", close, "FlatButton"))
	box.add_child(row)


func _cap(text: String) -> Label:
	var l := UI.label(text, 14, Pal.CREAM)
	l.custom_minimum_size.x = 150
	return l


func _random_seed() -> void:
	_seed.text = str(1 + randi() % 999999)


## The charter as chosen: [seed, size, civilisations, victory mask, brief], or an empty array with the
## reason shown when the seed is not a number.
func charter() -> Array:
	var t := _seed.text.strip_edges()
	if not t.is_valid_int() or int(t) < 0:
		_msg.text = "The seed must be a whole number from 0 to 999999999."
		return []
	var mask := 0
	for i in _vic.size():
		if _vic[i].button_pressed:
			mask |= 1 << i
	return [int(t), _size.selected, _civs.selected + 1, mask, _brief.button_pressed]


func set_seed(v: int) -> void:
	_seed.text = str(v)


func begin() -> void:
	var c := charter()
	if c.is_empty():
		Sound.play("error")
		return
	start_requested.emit(int(c[0]), int(c[1]), int(c[2]), int(c[3]), bool(c[4]))
