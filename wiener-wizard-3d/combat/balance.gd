extends RefCounted

# The numbers to tune live in the CSV files in the balance folder. This reads
# them once, when the game starts. A missing or mistyped number is an error
# that names the file, row and column, and tests/balance.gd fails on it.
const FOLDER := "res://balance/"
# Tests lay fixed numbers over the live ones, so tuning cannot break them.
static var sample := OS.get_environment("WW_BALANCE") if OS.is_debug_build() else ""
static var sheets := {}
static var problems := []
static var used := {}

static func _problem(text:String):
	problems.append(text)
	push_error(text)

# Rows by their first column. Sheets with several rows for each name join the
# first two, such as "leftovers/damage".
static func sheet(name:String) -> Dictionary:
	if sheets.has(name): return sheets[name]
	var rows := _read(FOLDER,name)
	sheets[name] = rows
	if sample:
		var fixed := _read(sample,name)
		for key in fixed: if rows.has(key): rows[key].merge(fixed[key],true)
	return rows

static func _read(folder:String,name:String) -> Dictionary:
	var rows := {}
	var file := FileAccess.open(folder+name+".csv",FileAccess.READ)
	if not file:
		_problem("%s.csv is missing"%name)
		return rows
	var heads := []
	while not file.eof_reached():
		var cells:Array = Array(file.get_csv_line()).map(func(c): return c.strip_edges().trim_prefix("\ufeff"))
		if cells.all(func(c): return c==""): continue
		if not heads:
			heads = cells
			continue
		var key:String = cells[0]
		if heads[1] in ["setting","phase"]: key += "/"+cells[1]
		if rows.has(key): _problem("%s.csv has two rows for %s"%[name,key])
		if cells.size()!=heads.size(): _problem("%s.csv, %s: expected %d columns, found %d"%[name,key,heads.size(),cells.size()])
		var row := {}
		for i in mini(heads.size(),cells.size()): row[heads[i]] = cells[i]
		rows[key] = row
	return rows

# Blank cells are allowed only where a table says the value does not apply.
static func number(name:String,key:String,column:String,blank:=false) -> float:
	var row:Dictionary = sheet(name).get(key,{})
	used[name+"/"+key] = true
	var text:String = row.get(column,"")
	if text.is_valid_float(): return text.to_float()
	if text or not blank or not row.has(column): _problem("%s.csv, %s: %s needs a number, not '%s'"%[name,key,column,text])
	return 0.0

static func column(name:String,keys:Array,head:String,blank:=false) -> PackedFloat64Array:
	var values := PackedFloat64Array()
	for key in keys: values.append(number(name,key,head,blank))
	return values

static func rule(key:String) -> float:
	return number("rules",key,"value")

# One tome setting by rank. Rank 0 is always nothing.
static func ranks(key:String) -> PackedFloat64Array:
	var values := PackedFloat64Array([0.0])
	for rank in range(1,6): values.append(number("tomes",key,"rank_%d"%rank))
	return values

# Cooldowns are written in seconds to three decimals. Snap the ones that mean
# a whole number of 60 Hz ticks, so rounding never costs an extra tick.
static func seconds(value:float) -> float:
	var ticks := roundf(value*60)
	return ticks/60 if absf(value-ticks/60)<0.001 else value

# Drop the decimals from whole numbers, for card text and exact counts.
static func tidy(value:float):
	return int(value) if value==floorf(value) else snappedf(value,0.001)
