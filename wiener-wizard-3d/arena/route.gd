extends RefCounted

# Smooth ways between two headings on level ground: turn, straight, turn.
# A pose is a Vector3 of x, z and yaw. Yaw 0 faces +z and grows toward +x.
# A leg is a length and a signed radius toward local +x, or 0 for a straight.

static func ahead(yaw:float) -> Vector2:
	return Vector2(sin(yaw),cos(yaw))

static func across(yaw:float) -> Vector2:
	return Vector2(cos(yaw),-sin(yaw))

static func pose(at:Vector3, way:Vector3) -> Vector3:
	return Vector3(at.x,at.z,atan2(way.x,way.z))

# Every way to join the poses with turns of these radii, shortest first.
static func options(from:Vector3, to:Vector3, first:float, last:float) -> Array:
	var out := []
	for s in [-1,1]:
		for e in [-1,1]:
			var a:float = s*first
			var b:float = e*last
			var gap := Vector2(to.x,to.y)+across(to.z)*b-Vector2(from.x,from.y)-across(from.z)*a
			if gap.length()<absf(b-a) or gap.length()<0.01: continue
			var yaw := atan2(gap.x,gap.y)-asin((b-a)/gap.length())
			var straight := sqrt(maxf(0,gap.length_squared()-(b-a)*(b-a)))
			var turn := _sweep(s*(yaw-from.z))
			var back := _sweep(e*(to.z-yaw))
			var legs := []
			for leg in [[turn*first,a],[straight,0.0],[back*last,b]]:
				if leg[0]>0.05: legs.append(leg)
			out.append({"legs":legs,"length":turn*first+straight+back*last,"turn":turn+back})
	out.sort_custom(func(x,y): return x.length<y.length)
	return out

static func _sweep(angle:float) -> float:
	var out := fposmod(angle,TAU)
	return 0.0 if out>TAU-0.001 else out

# Move a pose along a leg.
static func step(from:Vector3, length:float, bend:float) -> Vector3:
	if bend==0:
		var way := ahead(from.z)*length
		return Vector3(from.x+way.x,from.y+way.y,from.z)
	var yaw := from.z+length/bend
	var shift := (across(from.z)-across(yaw))*bend
	return Vector3(from.x+shift.x,from.y+shift.y,yaw)

static func trace(from:Vector3, legs:Array, gap:float) -> Array[Vector3]:
	var out:Array[Vector3] = [from]
	var here := from
	for leg in legs:
		var cuts := maxi(1,ceili(leg[0]/gap))
		for i in cuts: out.append(step(here,leg[0]*(i+1)/cuts,leg[1]))
		here = out[-1]
	return out
