extends Node

# The layered park music is four parts of one 24-second loop. They are the same length to the sample and always
# play together. The mix only changes how loud each one is.
const LAYERS := [preload("res://ui/audio/midnight_carnival.ogg"),preload("res://ui/audio/midnight_bass.ogg"),
	preload("res://ui/audio/midnight_drums.ogg"),preload("res://ui/audio/midnight_guitar.ogg")]
enum {CARNIVAL=1,BASS=2,DRUMS=4,GUITAR=8}
const MUSIC_DB := -11.0
const FADE_IN := 0.6 # seconds
const FADE_OUT := 4.0 # Losing a layer should be a drift, not a drop.
# The squad earns the rest of the band by dealing damage. Pace is damage as a share of the
# enemies arriving, so 1.0 keeps up with the crowd at any point in a run. Each layer joins
# at its own pace and leaves at a lower one, so it does not flicker.
const JOIN := [0.0,0.2,0.5,0.85]
const LEAVE := 0.75 # of the pace it joined at
const MEMORY := 4.0 # seconds a burst of damage takes to fade
const LEVELS := [1.0,0.75,0.5,0.25,0.0]

var music := 1.0
var band:AudioStreamPlayer
var gains := [0.0,0.0,0.0,0.0]
var pace := 0.0
var seen := 0.0
var playing := CARNIVAL

func _ready():
	var score := AudioStreamSynchronized.new()
	score.stream_count = LAYERS.size()
	for i in LAYERS.size():
		LAYERS[i].loop = true
		score.set_sync_stream(i,LAYERS[i])
		score.set_sync_stream_volume(i,-80.0)
	band = AudioStreamPlayer.new()
	band.stream = score
	add_child(band)
	set_music(music)
	if not _silent(): band.play()

func _silent() -> bool:
	return DisplayServer.get_name()=="headless"

func set_music(level:float):
	music = level
	band.volume_db = MUSIC_DB+_db(music)

static func _db(level:float) -> float:
	return maxf(-80.0,linear_to_db(level))

static func next_level(level:float) -> float:
	return LEVELS[(LEVELS.find(level)+1)%LEVELS.size()]

static func label(level:float) -> String:
	return "%d%%" % roundi(level*100) if level>0 else "Off"

# Every cue is silent until it has a recording worth playing.
func play(_cue: String): pass

# Which layers the squad has earned. Outside a run only the carnival plays. Pauses,
# upgrades and chests hold the band exactly where it was.
func layers(running:bool, fighting:bool, carnage:float, dt:float) -> int:
	var dealt := maxf(0,carnage-seen)
	seen = carnage
	if not running:
		pace = 0.0
		playing = CARNIVAL
	if not running or not fighting: return playing
	pace = (pace+dealt/MEMORY)*exp(-dt/MEMORY)
	for i in JOIN.size():
		var layer := 1<<i
		if pace>=JOIN[i]*(LEAVE if playing & layer else 1.0): playing |= layer
		else: playing &= ~layer
	return playing

func blend(mask:int, dt:float):
	for i in gains.size():
		var goal := 1.0 if mask & (1<<i) else 0.0
		if gains[i]==goal: continue
		gains[i] = move_toward(gains[i],goal,dt/(FADE_IN if goal>gains[i] else FADE_OUT))
		band.stream.set_sync_stream_volume(i,_db(gains[i]))

# Call before quitting. The mixer needs a moment of real time to release what was
# playing, or Godot reports it as leaked.
func finish_playback():
	if _silent(): return
	band.stop()
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until: await get_tree().process_frame

func _exit_tree():
	band.stop()
