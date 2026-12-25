extends Node
## Sound (autoload "Sound"): the generated chart-room loop on the Music bus and short cues on the SFX bus.
## The cues are made at start-up; the loop takes about a second to synthesise, so a worker thread makes it
## while the title screen shows. Nothing is generated in headless runs, where there is nothing to hear.

var _music: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _task := -1
var _music_buf := PackedFloat32Array()
var _next := 0
var enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	Settings.ensure_buses()
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for n in Synth.SFX_NAMES:
		_streams[n] = Synth.to_stream(Synth.sfx(n), false)
	_task = WorkerThreadPool.add_task(_make_music, false, "ronin music")


func _make_music() -> void:
	_music_buf = Synth.music()


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_music.stream = Synth.to_stream(_music_buf, true)
		_music.play()


func play(name: String) -> void:
	if not enabled or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.play()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
