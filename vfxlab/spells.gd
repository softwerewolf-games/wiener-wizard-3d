extends "sprites.gd"

const FIRE = 0
const OIL = 1
const TIDE = 2
const ARC = 3
const ICE = 4
const ACID = 5
const ASH = 6
const HIT = Vector3(0,0.65,0)
const BASE = Vector3(0,0.04,0)
const TRAVEL = 0.43
const CYCLE = 1.98
const RADIUS = [2.55,3.8,4.25,2.5,3.15,3.9]
const NAME = ["Chili Blast", "Fryer Grease", "Hotdog Water", "Shock Mustard", "Snow Cone", "Expired Kraut"]
var detail := true
var element := 0

func show_spell(style: int, time: float, view: Basis):
    begin(view,time)
    element = style
    var t := time - TRAVEL
    if t < 0:
        _cast(1.0+t/TRAVEL)
    else:
        _impact(t)
        match element:
            FIRE: _chili(t)
            OIL, TIDE: _splash(t)
            ARC: _chain(t)
            ICE: _frost(t)
            ACID: _kraut(t)
        if detail: _fragments(t)
    finish()

func _cast(t: float):
    var start := Vector3(-4.6,1.2,2.2)
    var pos := start.lerp(HIT,t) + Vector3.UP * sin(t*PI) * (1.5 if element==OIL else 0.47)
    if element == ARC:
        put("star",ARC,start,Vector2.ONE*(0.3+t)*1.8,0,1,1,-t*2.1)
        put("glow",ARC,start,Vector2.ONE*(1+t*3),0,0.8)
        if t>0.82: _link(start,HIT,(t-0.82)*1.4)
        return
    var axis := (start-HIT).normalized()
    var across := facing.z.cross(axis).normalized()
    var length := minf(3.1,t*6)
    var basis := Basis(axis, across, axis.cross(across))
    put("ribbon",element,pos+axis*length*0.43,Vector2(length,0.86),0,1,1,0,false,0,0.15,basis)
    put("glow",element,pos,Vector2.ONE*2.3,0,0.74,1.2)
    var head: String = ["flame","drop","drop","star","shard","bubble"][element]
    put(head,element,pos,Vector2(1.02,1.28),t,1,1.1,-1.55,false,2)
    put("flare",element,pos,Vector2(1.6,1.3),0,1,1.4,0,false,3)
    if detail:
        for i in 10:
            var u := fposmod(t*3+i*0.27,1.0)
            var offset := across * sin(i*17.2) * u * 0.57
            put("spark",element,pos+axis*length*u+offset,Vector2(0.09,0.39),0,1-u,1.5,-1.5)

func _impact(t: float):
    var r: float = RADIUS[element]
    if t < 0.52 and element in [FIRE,TIDE,ICE]:
        put("burst",element,BASE,Vector2.ONE*r*2.24,t/0.52,0.94,0.92,0,true,-3)
    if t < 0.18:
        var scale := 1.0 - t/0.18
        put("starburst",element,HIT,Vector2.ONE*(5.6-2.6*scale),0,scale,1,0.22,false,6)
        put("flare",element,HIT,Vector2(8.5,3.5),0,scale,1.8,-0.06,false,7)
    if t < 0.58:
        put("glow",element,HIT,Vector2.ONE*6,0,0.61*(1-t/0.58),0.93,0,false,-1)

func _chili(t: float):
    if t < 1.04:
        put("wispy",FIRE,BASE,Vector2.ONE*5.4,0,0.94,0.84,0.50,true,-4,t**2)
    if t < 0.86:
        put("detonation",FIRE,HIT+Vector3.UP*(0.48+t),Vector2(5.8,4.9),t/0.86,1,0.78,0,false,2)
    if t>0.18 and t<1.32:
        for i in 3:
            var a := (t-0.18)/1.14
            var at := Vector3((i-1)*(0.57+a),1.15+1.75*a+0.43*(i%2),-0.35)
            put("smoke",ASH,at,Vector2.ONE*(2.6+a*1.8),a,0.89,0.84,0.5*i,false,0)
    for i in 9:
        var life := 1.09+0.32*sin(i*12.3)
        var u := t/life
        if u>=1: continue
        var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(0.48+i*0.18)*(1-pow(1-u,5))
        var h := (1.05+1.41*absf(sin(i*1.2))) * sin(PI*pow(u,0.65))
        put("flame",FIRE,p+Vector3.UP*h*0.42,Vector2(h*0.97,h),fposmod(phase*1.3+i*0.21,1),1,0.80,
                -p.x*0.17,false,3 if p.z>0 else 1,u*u*0.68)

func _splash(t: float):
    var oil := element==OIL
    var reach: float = RADIUS[element]
    var spread := 1.0-pow(1-minf(1,t*2.5),3)
    var fade := smoothstep(0.97,1.54,t)
    var w := reach * (0.38+1.59*spread)
    var pool := Vector2(w,w*0.83) if oil else Vector2.ONE*w
    put("splat",element,BASE,pool,0,0.96,0.68,0.27 if oil else -0.71,true,-6,fade)
    if oil:
        for i in 8:
            var u := t / (0.39 + 0.35 * absf(sin(i*2.15)))
            if u>=1: continue
            var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
            var jet := dir*(0.44 + 2.44*u)
            jet.y = (1.02+0.9*absf(sin(i*1.2)))*u*(1-u)*4.0
            put("drop",OIL,jet,Vector2(0.8,1.69)*(1-u**2),0,1,0.84,-dir.x*(1.2-u*0.7),false,1)
        put("wispy",OIL,BASE*1.15,Vector2.ONE*w*0.57,0,0.4*(1-fade),0.96,-t*0.06,true,-4)
    else:
        put("caustics",element,BASE*1.1,Vector2.ONE*w*0.4,0,0.84*(1-fade),2.1,t*0.23,true,-5)
    var life := 0.67
    if t<life and not oil:
        var u := t/life
        var h := (2.85 if oil else 4.2)*sin(PI*pow(u,0.64))
        for i in [-1,1]:
            var point := Vector3(i*w*0.136,h*0.37,i*0.24)
            var angle: float = -i*(0.23+0.55*u)
            put("crown",element,point,Vector2(3.05+u,h*(1.0+0.12*i)),0,1,1.0,angle,false,1,u**2)
        put("burst",TIDE,BASE*2,Vector2.ONE*(w*0.68),u,0.76,1.05,0.35,true,-1)
    for i in 14:
        var a := fposmod(i*0.31+t*0.83,1.0)
        var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*w*(0.15+0.12*cos(i))
        put("bubble" if oil else "star",element,p+BASE*2,Vector2.ONE*0.34*sin(PI*a),0,1,1.3,a,true,-2,fade)

func _link(a: Vector3, b: Vector3, age: float):
    var up := (a-b).normalized()
    var right := up.cross(facing.z).normalized()
    var axis := Basis(right,up,right.cross(up))
    var d := a.distance_to(b)
    put("lightning",ARC,(a+b)*0.5,Vector2(d*0.60,d/0.88),age,1,1.16,0,false,3,0,axis)

func _chain(t: float):
    var links := [HIT,Vector3(-3.35,1.6,-0.43),Vector3(0.8,2.98,-1.25),Vector3(3.54,0.98,0.35)]
    for i in links.size():
        var u := (t-i*0.085)/0.48
        if u<0 or u>1: continue
        var at: Vector3 = links[i]
        if i: _link(links[i-1],at,u)
        else: _link(Vector3(-0.54,5.1,0),at,u)
        put("glow",ARC,at,Vector2.ONE*3.4,0,0.54*(1-u),1.05)
        put("star",ARC,at,Vector2.ONE*(1.45-u),0,1-u,1,0.39+u,false,5)
        put("flare",ARC,at,Vector2(4.2,1.35),0,1-u,1.44,0,false,5)
        put("burst",ARC,at,Vector2.ONE*1.96,u,0.45*(1-u),0.77)
        for j in 7:
            var angle := j*2.4+i
            var offset := Vector3(cos(angle),sin(angle),0)*(0.36+u*0.89)
            put("spark",ARC,at+offset,Vector2(0.08,0.43)*(1-u),0,1,1.2,angle-PI/2)

func _frost(t: float):
    var fade := smoothstep(0.72,1.38,t)
    var w := 4.15*(1-pow(1-minf(t*3,1),4))
    put("cracks",ICE,BASE,Vector2.ONE*w,0,0.84*(1-fade),1.08,0,true,-5,fade)
    for i in 11:
        var time := t-(i%4)*0.031
        if time<0: continue
        var reach := 0.23+0.16*i
        var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*reach
        var rise := 1-pow(1-minf(time*4.6,1),4)
        var h := (3.85-reach*1.25)*rise*(1-fade*0.66)
        var tilt := -p.x*0.44
        var at := p+Vector3(-sin(tilt),cos(tilt),0)*h*0.39
        put("shard",ICE,at,Vector2(0.52+h*0.19,h),0,1,0.76+0.13*sin(i),tilt,false,0,fade)
        var shine := sin(time*11+i*13.0)
        if shine>0:
            put("star",ICE,at+Vector3(-sin(tilt),cos(tilt),0)*h*0.38,
                    Vector2.ONE*shine*0.86*(1-fade),0,1,1,time,false,3)

func _kraut(t: float):
    var fade := smoothstep(0.94,1.54,t)
    var w := 6.3*(1-pow(1-minf(t*3,1),3))
    put("splat",ACID,BASE,Vector2.ONE*w,0,0.96,0.68,-0.26,true,-6,fade)
    for i in 7:
        var age := (t-i*0.057)/1.09
        if age<0 or age>1: continue
        var at := Vector3(sin(i*9.2)*(1.9-age),0.72+age*(1.88+cos(i)),cos(i*8.1))
        put("smoke",ACID,at,Vector2.ONE*(3.0+age),age,0.95,0.77,i*0.5,false,0)
    for i in 16:
        var u := fposmod(t*0.85+i*0.31,1)
        var p := Vector3(sin(i*5.3)*2.1,0.13+u*(1.1+0.98*cos(i)),cos(i*1.4)*1.3)
        var size := (0.23+0.42*absf(sin(i)))*sin(PI*u)*(1-fade)*minf(t*4,1)
        put("bubble",ACID,p,Vector2.ONE*size,0,1,0.92,0,false,4)

func _fragments(t: float):
    var kind: String = ["spark","drop","drop","spark","shard","bubble"][element]
    for i in 34:
        var life := 0.42+0.59*fposmod(i*0.618,1)
        var u := t/life
        if u>=1: continue
        var angle := i*2.4
        var speed := 2.2+2.13*absf(cos(i*1.1))
        var dir := Vector3(cos(angle),0,sin(angle))
        var at := HIT + dir*speed*u*(2-u)
        at.y += 4.0*u*(1-u)*(0.24+2.13*absf(sin(i*2.84)))-0.66*u
        var velocity := dir*speed*(2-2*u)
        velocity.y = (4-8*u)*(0.24+2.13*absf(sin(i*2.84)))-0.66
        var spin := atan2(-velocity.dot(facing.x),velocity.dot(facing.y))
        var size := (0.17+0.39*fposmod(i*0.381,1))*(1-u*u)
        var extent := Vector2(size*0.75,size*1.33)
        if kind=="spark": extent = Vector2(size*0.52,size*2.41)
        if kind=="bubble": extent = Vector2.ONE*size
        put(kind,element,at,extent,0,1,1.35,spin,false,4)
        if i%4==0: put("star",element,at,Vector2.ONE*size*1.37,0,1,1,angle+t*5,false,5)
