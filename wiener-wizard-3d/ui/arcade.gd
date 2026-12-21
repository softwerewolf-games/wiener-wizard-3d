extends Node

const SFX_ENABLED := false

# Each note sweeps from the first frequency to the second in the given milliseconds.
const NOTES = {
	"move": [[520,710,52]],
	"select": [[660,790,55],[988,1100,90]],
	"jump": [[290,740,155]],
	"dash": [[640,96,175]],
	"hit": [[175,58,165]],
	"cast": [[820,185,115]],
	"combo": [[392,510,72],[659,740,70],[988,1050,145]],
	"upgrade": [[440,440,90],[554,554,90],[659,659,90],[880,880,210]],
	"pickup": [[890,1350,69]],
	"down": [[392,330,155],[262,220,155],[165,65,320]],
	"boss": [[98,125,260],[98,125,260],[73,60,410]],
	"revive": [[392,494,98],[587,740,100],[784,988,250]],
	"victory": [[523,523,145],[659,659,145],[784,784,145],[1047,1047,335]]
}
const RATE = 22050
var voices := {}
var last := {}

func _ready():
	if not SFX_ENABLED:
		return
	var noise := RandomNumberGenerator.new()
	noise.seed = 174
	for cue in NOTES:
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		var samples := PackedByteArray()
		for note in NOTES[cue]:
			var count := int(note[2] * RATE / 1000.0)
			var offset := samples.size()
			samples.resize(offset + count*2)
			var phase := 0.0
			for i in count:
				var t := float(i)/count
				phase += TAU * lerpf(note[0],note[1],t)/RATE
				var sample := sin(phase) + 0.26*sin(phase*2) + 0.14*sin(phase*3)
				if cue in ["dash","hit","cast"]:
					var mix := 0.84 if cue == "dash" else 0.35
					sample = lerpf(sample, noise.randf_range(-1,1), mix)
				if cue in ["boss","combo","upgrade","victory"]:
					sample += 0.45*sin(phase*1.5)
				var gain := minf(1,i/85.0)*pow(1-t,1.35)
				samples.encode_s16(offset+2*i, int(13500*sample*gain))
		stream.data = samples
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.volume_db = -10 if cue in ["move","pickup","cast"] else -5
		add_child(voice)
		voices[cue] = voice

func play(cue: String):
	if DisplayServer.get_name()=="headless": return
	if not voices.has(cue): return
	var now := Time.get_ticks_msec()
	if now-last.get(cue,-1000) < (130 if cue in ["pickup","cast","combo"] else 50): return
	last[cue] = now
	voices[cue].play()

func finish_playback():
	for voice in voices.values():
		if voice.playing:
			await voice.finished

func _exit_tree():
	for voice in voices.values():
		if is_instance_valid(voice): voice.stop()
