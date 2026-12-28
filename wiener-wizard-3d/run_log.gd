extends RefCounted

# Records a run for balancing and debugging. The host writes one JSON object a
# line: events as they happen and a sample every few seconds. RUN_LOG.md lists
# every field, and tools/runs.py turns a recording into a report.
#
# Playtest builds record by themselves. They are the ones with BUILD.txt beside
# the game, and recordings go in a runs folder next to it, so Dropbox carries
# them home. Anything else records only with --record.
const VERSION := 1
const EVERY := 5.0 # Seconds of play in a sample.
const CLOSE := 12.0
const MAX_ERRORS := 40
const Book = preload("res://combat/spellbook.gd")
const Build = preload("res://combat/build.gd")
const Rules = preload("res://combat/rules.gd")
const Grounds = preload("res://arena/grounds.gd")
const STATIONS := {Grounds.STATION_RELIC:"gold_chest",Grounds.STATION_CHEST:"chest",Grounds.STATION_SHRINE:"high_striker",
	Grounds.STATION_RUSH_BELL:"rush_bell",Grounds.STATION_SIZZLE_PRESS:"sizzle_press",Grounds.STATION_BOSS_BELL:"last_call_bell",
	Grounds.STATION_PEPPER:"ghost_pepper",Grounds.STATION_ORDER:"double_order"}
const ACTIONS := ["touch","bite","rush","spit","slam","wall_of_fire","pan","leap"]

# Script errors can come from any thread, so they wait here for the next sample.
class Catcher extends Logger:
	var lock := Mutex.new()
	var found := {}
	func _log_error(function:String,file:String,line:int,code:String,rationale:String,_editor:bool,type:int,_traces:Array[ScriptBacktrace]):
		lock.lock()
		var key := "%s:%d %s %s"%[file,line,function,rationale if rationale else code]
		if found.has(key) or found.size()<MAX_ERRORS: found[key] = [found.get(key,[0])[0]+1,type]
		lock.unlock()
	func take() -> Dictionary:
		lock.lock()
		var out := found
		found = {}
		lock.unlock()
		return out

var game
var path := ""
var seen := {} # Tallies for each wizard since the last sample.
var world := {}
var since := 0.0
var began := 0
var over := false
var late := false # The next pick was made by the timer.
var catcher := Catcher.new()
var _lines := PackedStringArray()
var _task := -1

static func folder() -> String:
	var flags := OS.get_cmdline_user_args()
	if "--record" in flags: return ProjectSettings.globalize_path("res://").path_join("../artifacts/runs").simplify_path()
	var home := OS.get_executable_path().get_base_dir()
	return home.path_join("runs") if "--bot" not in flags and FileAccess.file_exists(home.path_join("BUILD.txt")) else ""

static func revision() -> String:
	var file := FileAccess.open(OS.get_executable_path().get_base_dir().path_join("BUILD.txt"),FileAccess.READ)
	while file and not file.eof_reached():
		var line := file.get_line()
		if line.begins_with("Revision "): return line.trim_prefix("Revision ")
	return "development"

func _init(session,into:String):
	game = session
	began = Time.get_ticks_msec()
	var stamp := Time.get_datetime_string_from_system().replace("T","_").replace(":","-")
	var file := "%s_%s.jsonl"%[stamp,"solo" if game.kind=="solo" else "coop"]
	# A read-only folder must not cost the recording.
	for place in [into,ProjectSettings.globalize_path("user://runs")]:
		DirAccess.make_dir_recursive_absolute(place)
		path = place.path_join(file)
		if _write(""): break
	OS.add_logger(catcher)
	_clear()
	var heat:int = game.heat
	note("start",{"version":VERSION,"revision":revision(),"date":Time.get_datetime_string_from_system(true)+"Z","kind":game.kind,"endless":game.endless,
		"heat":heat,"park":game.map_seed,"radius":snappedf(game.park.grounds.radius,1),"every":EVERY,
		"system":{"os":OS.get_name(),"gpu":RenderingServer.get_video_adapter_name(),"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y]},
		"wizards":game.order.map(_wizard)})
	flush()

func _wizard(id:int) -> Dictionary:
	var p = game.players[id]
	var prizes := {}
	for i in p.ranks.size(): if p.ranks[i]: prizes[game.Progress.PRIZES[i][0]] = p.ranks[i]
	return {"slot":game.slot(id),"hero":game.Progress.HEROES[p.hero][0],"prizes":prizes}.merged(build(id))

# Spells, tomes and items a wizard holds, and what they add up to.
func build(id:int) -> Dictionary:
	var p = game.players[id]
	var tomes := {}
	for tome in p.build.tomes.ranks: tomes[_tome(tome)] = p.build.tomes.ranks[tome]
	var items := {}
	for code in p.build.loot: items[Build.ITEMS[code][0]] = items.get(Build.ITEMS[code][0],0)+1
	return {"spells":p.build.held.map(_spell),"tomes":tomes,"items":items,"level":p.level,"tickets":p.build.tickets,
		"max_hp":_tidy(p.max_hp),"power":_fine(p.power),"haste":_fine(p.haste),"speed":_fine(p.speed_mult)}

static func _tidy(n:float) -> float: return snappedf(n,0.1)
static func _fine(n:float) -> float: return snappedf(n,0.001)
static func _tome(id:int) -> String: return Build.Tomes.BOOKS[id][0]
static func _spell(slot) -> String:
	return "%s %d"%[Build.RECIPES[-1-slot.x][0] if slot.x<0 else Book.SPELLS[slot.x].title,slot.y]

static func card(choice:Dictionary) -> String:
	match choice.get("kind","stat"):
		"tome": return "tome: %s %d"%[_tome(choice.code),choice.rank]
		"spell":
			return "spell: "+Book.SPELLS[choice.code].title+(" upgrade" if choice.get("upgrade",false) else " new")
		"fusion": return "fusion: "+Build.RECIPES[choice.recipe][0]
	return "stat: %s %s"%[choice.get("key","?"),choice.get("amount","")]

func _clear():
	world = {"spawned":{},"killed":{},"fled":0,"kill_time":{},"frames":0,"frame_ms":0.0,"worst_ms":0.0}
	seen.clear()

func _tally(id:int) -> Dictionary:
	if not seen.has(id): seen[id] = {"dealt":{},"boss":{},"wasted":0.0,"took":{},"healed":{},"spare":0.0,"dodged":0,
		"low":INF,"hurt":0.0,"dist":0.0,"top":0.0,"slide":0.0,"at":null}
	return seen[id]

static func _add(book:Dictionary,key:String,n):
	book[key] = book.get(key,0)+n

# Something that happened, with the run clock and the real time since the start.
func note(event:String,data:={}):
	var line := {"e":event,"t":_tidy(game.elapsed),"clock":_tidy((Time.get_ticks_msec()-began)/1000.0)}
	_lines.append(JSON.stringify(line.merged(data),"",false))

func about(event:String,id:int,data:={}):
	note(event,{"who":game.slot(id)}.merged(data))

func spawned(e):
	_add(world.spawned,Rules.ENEMIES[e.type],1)

func dealt(id:int,source:String,lost:float,spare:float,e):
	if not e.has("struck"): e.struck = game.elapsed
	if not game.players.has(id): id = -1 # Fire and lightning in the park belong to nobody.
	var mine := _tally(id)
	_add(mine.dealt,source,lost)
	if e.type>=Rules.BILL: _add(mine.boss,source,lost)
	mine.wasted += maxf(0,spare)

func killed(e):
	var type:String = Rules.ENEMIES[e.type]
	_add(world.killed,type,1)
	_add(world.kill_time,type,game.elapsed-e.get("struck",game.elapsed))
	if e.has("title"): note("boss_down",{"name":e.title,"seconds":_tidy(game.elapsed-e.get("born",game.elapsed)),"hp":roundi(e.full)})

func _cause(menace:Dictionary) -> String:
	if menace.has("cause"): return menace.cause
	return Rules.ENEMIES[menace.type]+" "+ACTIONS[menace.action] if menace.has("type") else "unknown"

# Single hits are written out. Burn and poison tick too often for that.
func struck(id:int,lost:float,menace:Dictionary,hit:=true):
	var p = game.players[id]
	var mine := _tally(id)
	var cause := _cause(menace)
	_add(mine.took,cause,lost)
	mine.low = minf(mine.low,p.hp)
	if hit: about("hit",id,{"by":cause,"lost":_tidy(lost),"hp":_tidy(p.hp)})
	if p.hp<=0: about("down",id,{"by":cause,"alive":game.combat.enemies.size()})

func healed(id:int,source:String,gained:float,spare:float):
	var mine := _tally(id)
	_add(mine.healed,source,gained)
	mine.spare += spare

func picked(id:int,offer:Array,index:int,reason:String):
	about("pick",id,{"why":reason,"offer":offer.map(card),"took":index}.merged({"timeout":true} if late else {}).merged(build(id)))
	late = false

func station(id:int,kind:int,cost:int):
	about("station",id,{"name":STATIONS[kind],"cost":cost,"tickets":game.tickets_of(id)})

func frame(dt:float):
	world.frames += 1
	world.frame_ms += dt*1000
	world.worst_ms = maxf(world.worst_ms,dt*1000)

func tick(dt:float):
	for id in game.order:
		var p = game.players[id]
		var mine := _tally(id)
		mine.low = minf(mine.low,p.hp)
		if p.hp<p.max_hp*0.5: mine.hurt += dt
		var pace := Vector2(p.velocity.x,p.velocity.z).length()
		mine.top = maxf(mine.top,pace)
		mine.dist += pace*dt
		if p.sliding: mine.slide += dt
	since += dt
	if since>=EVERY: sample()

static func _round(book:Dictionary) -> Dictionary:
	var out := {}
	for key in book: if book[key]>=0.05: out[key] = _tidy(book[key])
	return out

func sample():
	if since<=0: return
	var combat = game.combat
	var rows := []
	for id in seen:
		var mine:Dictionary = seen[id]
		var row := {"who":game.slot(id) if game.players.has(id) else -1,"dealt":_round(mine.dealt),"boss":_round(mine.boss),"wasted":roundi(mine.wasted)}
		if game.players.has(id):
			var p = game.players[id]
			var near := 0
			for e in combat.enemies.values(): near += int(e.pos.distance_squared_to(p.position)<CLOSE*CLOSE)
			row.merge({"hp":_tidy(p.hp),"max_hp":_tidy(p.max_hp),"low":_tidy(minf(mine.low,p.hp)),"under_half":_tidy(mine.hurt),
				"took":_round(mine.took),"healed":_round(mine.healed),"spare_healing":_tidy(mine.spare),"dodged":mine.dodged,
				"level":p.level,"tickets":p.build.tickets,"power":_fine(p.power),"near":near,
				"pos":[roundi(p.position.x),roundi(p.position.y),roundi(p.position.z)],
				"speed":_tidy(mine.dist/since),"top_speed":_tidy(mine.top),"slide":_tidy(mine.slide)})
		rows.append(row)
	var line := {"seconds":_tidy(since),"stage":combat.stage,"wave":combat.wave,"last_call":combat.last_call,"toughness":_fine(combat.toughness(combat.effective_time())),
		"alive":combat.enemies.size(),"shots":combat.shots.size(),"fields":combat.fields.size(),
		"spawned":world.spawned,"killed":world.killed,"fled":world.fled,"kill_time":_round(world.kill_time),"wizards":rows,
		"frame_ms":_tidy(world.frame_ms/maxi(1,world.frames)),"worst_ms":_tidy(world.worst_ms),
		"tick_ms":_fine(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000)}
	if combat.enemies.has(combat.boss_id):
		var at:Vector3 = combat.enemies[combat.boss_id].pos
		var gaps:Array = game.players.values().filter(func(p): return p.hp>0).map(func(p): return at.distance_to(p.position))
		line.boss = [combat.boss_name,_fine(combat.boss_ratio),roundi(gaps.min()) if gaps else -1]
	note("sample",line)
	var errors := catcher.take()
	for error in errors: note("error",{"text":error,"count":errors[error][0]})
	since = 0.0
	_clear()
	flush()

# Write on another thread, and never keep the file open, so neither the disk
# nor Dropbox can hold up a frame.
func flush():
	if _task>=0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _lines.is_empty(): return
	var text := "\n".join(_lines)+"\n"
	_lines.clear()
	_task = WorkerThreadPool.add_task(_write.bind(text))

func _write(text:String) -> bool:
	# Dropbox may be reading it. Try for a moment before giving up on a piece.
	for attempt in 20:
		var file := FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		if file:
			file.seek_end()
			file.store_string(text)
			return true
		if not text: break
		OS.delay_msec(50)
	return false

func finish(result:String):
	if over: return
	sample()
	note("end",{"result":result,"stage":game.combat.stage,"kills":game.combat.kills,"wizards":game.order.map(_wizard)})
	over = true
	close()

func close():
	if catcher: OS.remove_logger(catcher)
	catcher = null
	if _task>=0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _lines: _write("\n".join(_lines)+"\n")
	_lines.clear()
