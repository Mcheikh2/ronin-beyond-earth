class_name SettingsPanel
extends Overlay
## Settings: volumes, window mode, resolution, interface scale and the mission brief. Every change
## applies at once and is written to user://settings.cfg.

var _values: Dictionary = {}


func _init() -> void:
	super(560.0)


func _ready() -> void:
	build()


func build() -> void:
	UI.clear(box)
	box.add_child(UI.caption("Written to user://settings.cfg"))
	box.add_child(UI.heading("SETTINGS", 30))
	var g := UI.grid(3, 16, 10)
	_slider(g, "Master volume", "master", Settings.master)
	_slider(g, "Music", "music", Settings.music)
	_slider(g, "Effects", "sfx", Settings.sfx)
	_choice(g, "Window", "window_mode", Settings.WINDOW_MODES, Settings.window_mode)
	var res: Array = []
	for r in Settings.RESOLUTIONS:
		var v: Vector2i = r
		res.append("%d x %d" % [v.x, v.y])
	_choice(g, "Resolution", "resolution", res, Settings.resolution)
	var scales: Array = []
	for s in Settings.UI_SCALES:
		scales.append("%d%%" % int(round(float(s) * 100.0)))
	_choice(g, "Interface scale", "ui_scale_index", scales, Settings.ui_scale_index)
	box.add_child(g)
	var tut := CheckBox.new()
	tut.text = "Show the mission brief in new games"
	tut.button_pressed = Settings.tutorial
	tut.toggled.connect(_on_tutorial)
	box.add_child(tut)
	box.add_child(UI.label("Resolution applies in windowed mode.", 12, Pal.DIM))
	box.add_child(UI.button("BACK", close, "AccentButton"))


func _slider(g: GridContainer, text: String, key: String, value: float) -> void:
	var l := UI.label(text, 14, Pal.CREAM)
	l.custom_minimum_size.x = 150
	g.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size.x = 260
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(_on_slider.bind(key))
	g.add_child(s)
	var v := UI.label("%d%%" % int(round(value * 100.0)), 14, Pal.WHITE)
	v.custom_minimum_size.x = 50
	_values[key] = v
	g.add_child(v)


func _choice(g: GridContainer, text: String, key: String, items: Array, index: int) -> void:
	var l := UI.label(text, 14, Pal.CREAM)
	g.add_child(l)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(index)
	ob.item_selected.connect(_on_choice.bind(key))
	g.add_child(ob)
	g.add_child(Control.new())


func _on_slider(value: float, key: String) -> void:
	Settings.set(key, value)
	(_values[key] as Label).text = "%d%%" % int(round(value * 100.0))
	Settings.apply()
	Settings.save_settings()
	if key == "sfx":
		Sound.play("click")


func _on_choice(index: int, key: String) -> void:
	Settings.set(key, index)
	Settings.apply()
	Settings.save_settings()


func _on_tutorial(on: bool) -> void:
	Settings.tutorial = on
	Settings.save_settings()
