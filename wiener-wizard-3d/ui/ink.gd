extends Control

const INK := Color("251736")
const PLUM := Color("422550")
const PAPER := Color("fff5da")
const GOLD := Color("ffcf38")
const RED := Color("ff495e")
const MINT := Color("54f6d1")
const PURPLE := Color("996aff")
const NIGHT := Color("201534ee")
const PALETTE := [Color("ff5442"),Color("ff9c29"),Color("34b5ff"),Color("ffda34"),Color("80f0ff"),Color("98e45a")]
var bold := FontVariation.new()
var body := FontVariation.new()
var styles := {}

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.95
	body.base_font = ThemeDB.fallback_font
	body.variation_embolden = 0.37

func box(r: Rect2, fill: Color, radius := 12, border := 0, edge := INK):
	var key = [fill,radius,border,edge]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.set_border_width_all(border)
		style.border_color = edge
		styles[key] = style
	draw_style_box(styles[key],r)

# Use the visual center line as the y coordinate, with optional shrink-to-fit.
func words(s: String,x: float,y: float,pt: int,color := PAPER,align := HORIZONTAL_ALIGNMENT_LEFT,limit := 0.0,heavy := true,stroke := 0):
	var f := bold if heavy else body
	var width := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if limit>0 and width>limit:
		pt = maxi(10,floori(pt*limit/width))
		width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var pos := Vector2(x-width*(align*0.5),y+(f.get_ascent(pt)-f.get_descent(pt))*0.5).round()
	if stroke: draw_string_outline(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,stroke,INK)
	draw_string(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func centered(s: String,x: float,y: float,pt: int,color := PAPER,limit := 0.0,stroke := 0):
	words(s,x,y,pt,color,HORIZONTAL_ALIGNMENT_CENTER,limit,true,stroke)

func poly(points: Array, color: Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func line(points: Array, color: Color, width: float):
	for i in range(1,points.size()):
		draw_line(points[i-1],points[i],color,width,true)
	for p in points: draw_circle(p,width*0.5,color,true,-1,true)

func sparkle(p: Vector2,r: float,col: Color):
	var star := PackedVector2Array()
	for i in 8:
		star.append(p+Vector2.from_angle(i*PI/4)*r*(1 if i%2==0 else 0.32))
	draw_colored_polygon(star,col)

# Letter skeletons in sign-painter coordinates. Stroke the entire row per layer
# so the outline and the extrusion merge between adjacent letters.
const LETTERS = {
	"W": [123,[[0,0,18,74,46,13,64,74,92,0]]],
	"I": [50,[[0,0,19,0],[10,0,10,74],[0,74,19,74]]],
	"E": [78,[[50,0,0,0,0,74,50,74],[0,36,38,36]]],
	"N": [89,[[0,74,0,0,58,74,58,0]]],
	"R": [85,[[0,74,0,0,33,0,46,4,52,13,52,24,46,34,32,39,0,39],[26,41,55,74]]],
	"Z": [83,[[0,0,54,0,0,74,54,74]]],
	"A": [97,[[0,74,31,0,39,0,65,74],[13,52,54,52]]],
	"D": [87,[[0,0,23,0,41,5,53,18,57,38,53,57,41,69,23,74,0,74,0,0]]]
}

func logo(p: Vector2,t: float):
	draw_set_transform(p+Vector2(0,3*sin(t*2)), -0.069)
	for row in 2:
		var paths := []
		var cursor := 19.0 if row==0 else 0.0
		for letter in ["WIENER","WIZARD"][row]:
			for shape in LETTERS[letter][1]:
				var path := PackedVector2Array()
				for j in range(0,shape.size(),2):
					var y: float = shape[j+1]
					path.append(Vector2(cursor+shape[j]-0.098*y,y+row*107))
				paths.append(path)
			cursor += LETTERS[letter][0]
		for coat in [[11,42,INK],[0,40,INK],[5,30,Color("bf293d")],[0,27,Color("ff7950") if row==0 else Color("f6991a")],[-3,23,PAPER if row==0 else GOLD]]:
			draw_set_transform(p+Vector2(0,3*sin(t*2)+coat[0]),-0.069)
			for path in paths:
				line(Array(path),coat[2],coat[1])
	draw_set_transform(p,-0.069)
	for pos in [Vector2(-15,37),Vector2(536,1),Vector2(539,99),Vector2(-32,156)]:
		var radius := 17+4*sin(pos.x+t*3)
		sparkle(pos,radius+6,INK)
		sparkle(pos,radius,GOLD if pos.x>0 else PAPER)
	draw_set_transform(Vector2.ZERO)

func heart(p: Vector2,col: Color):
	draw_circle(p+Vector2(-6,-4),7,col,true,-1,true)
	draw_circle(p+Vector2(6,-4),7,col,true,-1,true)
	poly([p+Vector2(-12,0),p+Vector2(12,0),p+Vector2(0,13)],col)

func icon(kind: String,p: Vector2,col: Color):
	match kind:
		"roster":
			draw_arc(p+Vector2(0,-4),9,0,TAU,24,col,4,true)
			for d in [-1,1]:
				poly([p+Vector2(1*d,5),p+Vector2(8*d,2),p+Vector2(12*d,14),p+Vector2(6*d,11),p+Vector2(3*d,15)],col)
		"solo":
			poly([p+Vector2(-9,-13),p+Vector2(12,0),p+Vector2(-9,13)],col)
		"host":
			for x in [-7,7]:
				draw_circle(p+Vector2(x,-6),5.5,col,true,-1,true)
				draw_arc(p+Vector2(x,10),6,PI,TAU,14,col,6,true)
		"join":
			line([p+Vector2(-1,-12),p+Vector2(11,-12),p+Vector2(11,12),p+Vector2(-1,12)],col,4)
			line([p+Vector2(-15,0),p+Vector2(2,0)],col,4)
			line([p+Vector2(-4,-6),p+Vector2(2,0),p+Vector2(-4,6)],col,4)
		"guide":
			line([p+Vector2(0,-9),p+Vector2(0,11)],col,3)
			for d in [-1,1]:
				line([p+Vector2(0,-9),p+Vector2(13*d,-12),p+Vector2(13*d,8),p+Vector2(0,11)],col,3)
		"quit":
			draw_arc(p,11,-PI*0.29,PI*1.29,24,col,4,true)
			line([p+Vector2(0,-13),p+Vector2(0,0)],col,4)
		"skull":
			draw_circle(p+Vector2(0,-2),11,col,true,-1,true)
			draw_rect(Rect2(p+Vector2(-7,2),Vector2(14,10)),col)
			for x in [-4,4]:
				draw_circle(p+Vector2(x,0),3,INK,true,-1,true)
				draw_line(p+Vector2(x*0.6,9),p+Vector2(x*0.6,12),INK,2)
		"back":
			line([p+Vector2(0,-10),p+Vector2(-10,0),p+Vector2(0,10)],col,4)
			line([p+Vector2(-10,0),p+Vector2(11,0)],col,4)

func glyph(i: int,p: Vector2,k := 1.0):
	draw_set_transform(p,0,Vector2.ONE*k)
	match i:
		0:
			poly([Vector2(-14,1),Vector2(-12,-10),Vector2(-6,-4),Vector2(0,-19),Vector2(9,-8),Vector2(14,2),Vector2(12,10),Vector2(3,16),Vector2(-8,14)],INK)
			poly([Vector2(-6,11),Vector2(0,-3),Vector2(6,11),Vector2(2,14),Vector2(-3,14)],GOLD)
		1:
			line([Vector2(4,0),Vector2(16,-12)],INK,6)
			draw_circle(Vector2(-4,4),13,INK,true,-1,true)
			draw_arc(Vector2(-4,4),8,1.5,3.7,10,GOLD,3,true)
			draw_circle(Vector2(-12,-12),3,INK)
			draw_circle(Vector2(-4,-16),2,INK)
		2:
			poly([Vector2(0,-19),Vector2(-12,0),Vector2(12,0)],INK)
			draw_circle(Vector2(0,3),12.5,INK,true,-1,true)
			draw_arc(Vector2(0,3),7,1.7,3.4,10,PAPER,3,true)
		3:
			poly([Vector2(2,-16),Vector2(14,-16),Vector2(4,-3),Vector2(13,-3),Vector2(-8,18),Vector2(-3,3),Vector2(-13,3)],INK)
		4:
			for n in 6:
				var dir := Vector2.from_angle(n*PI/3+PI/6)
				line([Vector2.ZERO,dir*16],INK,3.5)
				line([dir*14+dir.orthogonal()*5,dir*9,dir*14-dir.orthogonal()*5],INK,3)
		5:
			icon("skull",Vector2(0,3),INK)
			for x in [-4,4]:
				draw_circle(Vector2(x,3),3,PALETTE[5])
			draw_circle(Vector2(8,-11),3,INK)
			draw_circle(Vector2(1,-15),2,INK)
	draw_set_transform(Vector2.ZERO)
