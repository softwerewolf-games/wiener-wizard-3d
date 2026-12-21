extends RefCounted

const DIGITS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

static func encode(id:int) -> String:
	var result := ""
	for i in range(12,-1,-1):
		if i in [8,4]: result += "-"
		result += DIGITS[(id >> (i*5)) & (15 if i == 12 else 31)]
	return result

static func decode(text:String) -> int:
	var code := text.strip_edges().to_upper().replace("-","").replace(" ","")
	code = code.replace("O","0").replace("I","1").replace("L","1")
	if code.length() != 13: return 0
	var id := 0
	for i in 13:
		var digit := DIGITS.find(code[i])
		if digit < 0 or (i==0 and digit>=16): return 0
		id = (id << 5) | digit
	return id

static func from_args(args:PackedStringArray) -> String:
	var index := args.find("+connect")
	return args[index+1] if index >= 0 and index+1 < args.size() else ""
