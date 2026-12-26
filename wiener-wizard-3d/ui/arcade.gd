extends Node

# Recorded cues and the layered park music. Cues without a recording stay silent.
# Takes rotate and shift pitch, so frequent cues do not sound like a machine.
# pitch is the widest shift as a ratio. gap is the shortest time between plays in ms.
const CUES := {
	"jump": {"takes":[preload("res://ui/audio/jump_1.wav")],"db":-6.0,"pitch":1.08,"gap":50},
	"dash": {"takes":[preload("res://ui/audio/dash_1.wav"),preload("res://ui/audio/dash_2.wav")],"db":-5.0,"pitch":1.08,"gap":50},
	"pickup": {"takes":[preload("res://ui/audio/pickup_1.wav"),preload("res://ui/audio/pickup_2.wav")],"db":-9.0,"pitch":1.03,"gap":130},
	"cast": {"takes":[preload("res://ui/audio/cast_1.wav"),preload("res://ui/audio/cast_2.wav"),preload("res://ui/audio/cast_3.wav")],"db":-10.0,"pitch":1.08,"gap":130},
	"boss": {"takes":[preload("res://ui/audio/boss_1.wav"),preload("res://ui/audio/boss_2.wav")],"db":0.0,"pitch":1.0,"gap":50},
}
# Four parts of one 24-second loop. They are the same length to the sample and always
# play together. The mix only changes how loud each one is.
const LAYERS := [preload("res://ui/audio/midnight_carnival.ogg"),preload("res://ui/audio/midnight_bass.ogg"),
	preload("res://ui/audio/midnight_drums.ogg"),preload("res://ui/audio/midnight_guitar.ogg")]
enum {CARNIVAL=1,BASS=2,DRUMS=4,GUITAR=8}
const MUSIC_DB := -11.0
const FADE := 0.6 # seconds
const OPENING := 6.0 # seconds without drums as each wave starts
# Two limits keep the guitars from flickering around one crowd size.
const CROWD_IN := 90
const CROWD_OUT := 70
const LEVELS := [1.0,0.75,0.5,0.25,0.0]

var voices := {}
var last := {}
var effects := 1.0
var music := 1.0
var band:AudioStreamPlayer
var gains := [0.0,0.0,0.0,0.0]
var wave := 0
var opening := 0.0
var packed := false

func _ready():
	for cue in CUES:
		var spec:Dictionary = CUES[cue]
		var stream := AudioStreamRandomizer.new()
		for take in spec.takes: stream.add_stream(-1,take)
		stream.random_pitch = spec.pitch
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.max_polyphony = 3
		add_child(voice)
		voices[cue] = voice
	var score := AudioStreamSynchronized.new()
	score.stream_count = LAYERS.size()
	for i in LAYERS.size():
		LAYERS[i].loop = true
		score.set_sync_stream(i,LAYERS[i])
		score.set_sync_stream_volume(i,-80.0)
	band = AudioStreamPlayer.new()
	band.stream = score
	add_child(band)
	set_levels(effects,music)
	if not _silent(): band.play()

func _silent() -> bool:
	return DisplayServer.get_name()=="headless"

func set_levels(effects_level:float, music_level:float):
	effects = effects_level
	music = music_level
	for cue in voices: voices[cue].volume_db = CUES[cue].db+_db(effects)
	band.volume_db = MUSIC_DB+_db(music)

static func _db(level:float) -> float:
	return maxf(-80.0,linear_to_db(level))

static func next_level(level:float) -> float:
	return LEVELS[(LEVELS.find(level)+1)%LEVELS.size()]

static func label(level:float) -> String:
	return "%d%%" % roundi(level*100) if level>0 else "Off"

func play(cue: String):
	if _silent() or effects<=0 or not voices.has(cue): return
	var now := Time.get_ticks_msec()
	if now-last.get(cue,-1000) < CUES[cue].gap: return
	last[cue] = now
	voices[cue].play()

# Which layers suit this moment. Menus, pauses and shops keep only the carnival.
func layers(fighting:bool, now_wave:int, crowd:int, boss:bool, dt:float) -> int:
	if not fighting: return CARNIVAL
	if now_wave!=wave:
		wave = now_wave
		opening = OPENING
	opening = maxf(0,opening-dt)
	packed = crowd>=(CROWD_OUT if packed else CROWD_IN)
	if boss: return CARNIVAL|BASS|DRUMS|GUITAR
	if opening>0: return CARNIVAL|BASS
	return CARNIVAL|BASS|DRUMS|(GUITAR if packed else 0)

func blend(mask:int, dt:float):
	for i in gains.size():
		var goal := 1.0 if mask & (1<<i) else 0.0
		if gains[i]==goal: continue
		gains[i] = move_toward(gains[i],goal,dt/FADE)
		band.stream.set_sync_stream_volume(i,_db(gains[i]))

# Call before quitting. The mixer needs a moment of real time to release what was
# playing, or Godot reports it as leaked.
func finish_playback():
	if _silent(): return
	_stop()
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until: await get_tree().process_frame

func _stop():
	band.stop()
	for voice in voices.values(): voice.stop()

func _exit_tree():
	_stop()
