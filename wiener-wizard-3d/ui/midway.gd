extends "res://ui/ink.gd"

const PLUM := Color("210f26")
const MUSTARD := Color("ffca39")
const CREAM := Color("fff3cb")
const OFF_WHITE := Color("f7f8fa")
const RED := Color("a62937")
# Immediate-mode components. Coordinates are in the board's logical pixels.
# No session, input or gameplay dependencies.
const HEALTH := Color("ff5951")
const MINT := Color("64e2bd")
const TRACK := Color("483352")

var sign_font := SystemFont.new()

func scheme(dark:bool):
	background = Color("30203d") if dark else Color("e4e7ee")
	paper = PLUM if dark else OFF_WHITE
	ink = CREAM if dark else PLUM
	muted = Color("ceb2cc") if dark else Color("524c60")
	edge = Color("704662") if dark else Color("9994a2")
	accent = MUSTARD if dark else RED
	teal = accent

func _ready():
	sign_font.font_names = ["Impact","Anton","DejaVu Sans Condensed"]
	sign_font.font_weight = 900
	sign_font.fallbacks = [DISPLAY]

func plate(r:Rect2,trim:=CREAM,fill:=PLUM,depth:=4):
	if depth>0: draw_rect(Rect2(r.position+Vector2.ONE*depth,r.size),PLUM)
	draw_rect(r.grow(2),PLUM)
	draw_rect(r,trim)
	draw_rect(r.grow(-2),fill)

func sign_text(label:String,at:Vector2,pt:int,limit:float,col:=CREAM,align:=1):
	words(label.to_upper(),at.x,at.y,pt,col,align,limit,true,0,sign_font)

func action_button(r:Rect2,label:String,focused:bool,pressed:=false,primary:=false,locked:=false,pt:=26,left:=false):
	var fill := MUSTARD if focused else (RED if primary else PLUM)
	if pressed: fill = fill.darkened(0.14)
	draw_rect(r,PLUM)
	draw_rect(r.grow(-3),Color("ef742a") if focused else TRACK)
	draw_rect(r.grow(-3).grow_side(SIDE_BOTTOM,-4),fill)
	var col := PLUM if focused else (Color("ad96b1") if locked else CREAM)
	var pos := r.get_center()-Vector2(0,2)
	if left: pos.x = r.position.x+28
	sign_text(label,pos,pt,r.size.x-(56 if left else 20),col,0 if left else 1)

func meter(r:Rect2,ratio:float,col:Color):
	draw_rect(r,CREAM)
	draw_rect(r.grow(-2),PLUM)
	var track := r.grow(-4 if r.size.y>=18 else -3)
	draw_rect(track,TRACK)
	track.size.x = roundf(track.size.x*clampf(ratio,0,1))
	if track.size.x>0: draw_rect(track,col)

func gauge(r:Rect2,label:String,value:String,ratio:float,col:Color):
	plate(r)
	sign_text(label,r.position+Vector2(14,20),23,r.size.x*0.36,MUSTARD,0)
	words(value,r.end.x-14,r.position.y+20,21,CREAM,2,r.size.x*0.55)
	meter(Rect2(r.position+Vector2(12,37),r.size-Vector2(24,48)),ratio,col)

func keycap(r:Rect2,label:String):
	draw_rect(r.grow(2),PLUM)
	draw_rect(r,MUSTARD)
	centered(label,r.get_center().x,r.get_center().y,16,PLUM,r.size.x-4)

func spell_tile(r:Rect2,icons:Array,rank:String,mastered:bool):
	plate(r,MUSTARD if mastered else CREAM,PLUM,3)
	var d := r.size.x
	for i in icons.size():
		var offset := 0.0 if icons.size()==1 else (i-0.5)*d*0.35
		picture(icons[i],r.get_center().x+offset,r.get_center().y,d*(0.82 if icons.size()==1 else 0.59))
	var badge := Rect2(r.end-Vector2.ONE*d*0.32,Vector2.ONE*d*0.41)
	draw_rect(badge,PLUM)
	centered(rank,badge.get_center().x,badge.get_center().y,int(d*0.32),MUSTARD,badge.size.x)

const PORTRAITS = preload("res://ui/dogs.png")
const PORTRAIT_COLUMNS := 5
var portrait_tile := Vector2(15,17) * (PORTRAITS.get_width() / (15.0 * PORTRAIT_COLUMNS))

func portrait(x:float,y:float,height:float,index:int,unlocked:=true):
	var dims := portrait_tile * (height / portrait_tile.y)
	var cell := Vector2(index%PORTRAIT_COLUMNS, floori(float(index)/PORTRAIT_COLUMNS))
	var tint := Color.WHITE if unlocked else Color.BLACK
	draw_texture_rect_region(PORTRAITS,Rect2(Vector2(x,y)-dims/2,dims),Rect2(cell*portrait_tile,portrait_tile),tint)

func progress_plate(at:Vector2,level:int,kills:int,xp_ratio:float):
	plate(Rect2(at,Vector2(198,78)))
	sign_text("LV %02d"%level,at+Vector2(12,24),25,66,MUSTARD,0)
	words("%d KILLS"%kills,at.x+186,at.y+24,18,CREAM,2,100)
	meter(Rect2(at+Vector2(12,45),Vector2(174,18)),xp_ratio,MUSTARD)
