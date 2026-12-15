extends RefCounted
## Project the immutable v1 graph into travel lanes and off-road building pads.
## Only the props move. Interaction, patrol and reward coordinates remain pinned.
const Gen=preload("res://scripts/world_generator_v1.gd")
const PREFABS={
	"camp":["ridge",136,56],"shelter":["lean",108,46],"outlaw":["lean",108,46],
	"ruin":["wall",158,36],"shrine":["cross",42,24],"cache":["chest",60,26]
}
# Protected encounters are authored independently from random sites.
const ARENAS={"road":Vector2(700,1530),"we03_wood":Vector2(2170,772)}
var lanes:Array=[]
var trails:Array=[]
var buildings:Array=[]
var approaches:Array=[]
var buffers:Array[Rect2]=[]
var claimed:Array[Rect2]=[]
var border_routes:Array=[]
# Overlay the immutable v1 graph. Share the new legs with distant civilian routing.
static func extensions(data:Dictionary) -> Array:
	var edge:=Gen.v(data.size)
	if data.region=="road":
		# Tie the old southeast fork into the existing northern trunk, follow its
		# shared middle-to-east edge, then leave the last hub for the city.
		var junction:=Gen.v(data.nodes[1])
		var last:=Gen.v(data.nodes[2])
		return [
			[Vector2(2900,1760),Vector2(3300,1760),junction],
			[last,Vector2(edge.x-590,1760),Vector2(edge.x,1760)],
			[Vector2(0,1760),Vector2(100,1760)],
			[Vector2(650,80),Vector2(650,0)],
			[Vector2(1510,80),Vector2(1510,0)]]
	return [
		[Vector2(650,2032),Vector2(540,2590),Vector2(805,3240),Vector2(650,edge.y-400),Vector2(650,edge.y)],
		[Vector2(1510,2032),Vector2(1680,2520),Vector2(1430,3260),Vector2(1510,edge.y-400),Vector2(1510,edge.y)]]

func plan(data:Dictionary,authored:Array) -> void:
	var road:bool=data.region=="road"
	for i in data.roads.size():
		var line:Array=[]
		for xy in data.roads[i]: line.append(Gen.v(xy))
		var index:int=i-data.edges.size()-1
		if not road and index<0:
			# Keep the graph connected at shared nodes. The optional relay branch
			# remains at the original garrison, away from through traffic.
			var detour:=false
			for k in line.size():
				if line[k].x>=1450 and line[k].x<=2950 and line[k].y<1130:
					line[k].y=1130
					detour=true
			if crosses(Rect2(1830,0,630,1040),[line]):
				for k in range(line.size()-1,0,-1):
					if crosses(Rect2(1830,0,630,1040),[[line[k-1],line[k]]]):
						line.insert(k,Vector2(2170,1200))
						detour=true
			if detour: approaches.append(line)
		if index<0 or (road and index in [0,1,2,6,7]):
			lanes.append(line)
		else: trails.append(line)
	var legs:=extensions(data)
	border_routes=legs
	if road:
		lanes.append_array(legs.slice(0,3))
		trails.append_array(legs.slice(3))
		trails.append([Vector2(760,1370),Vector2(940,1370)])
	else:
		trails.append_array(legs)
		trails.append([Vector2(2170,772),Vector2(2260,510)])
	approaches.append_array(legs)
	approaches.append(trails.back())
	for j in authored:
		claimed.append(Rect2(j.pos-Vector2(j.size.x/2,j.size.y),j.size).grow(32))
	for poi in data.pois:
		place(data,poi)
func place(data:Dictionary,poi:Dictionary) -> void:
	var target:=Gen.v(poi.pos)
	var spec:Array=PREFABS[poi.template]
	var size:=Vector2(spec[1],spec[2])
	# Search in fixed integer order. Never straddle a chunk navigation grid.
	for radius in [96,144,208,288,384,480,608]:
		for angle in [0,2,-2,4,-4,6,-6,8,1,-1,3,-3,5,-5,7,-7]:
			var pos:Vector2=target+(Vector2.UP.rotated(angle*PI/8)*radius).round()
			var rect:=Rect2(pos-Vector2(size.x/2,size.y),size)
			var start:=Vector2(Vector2i(pos)/Gen.CHUNK*Gen.CHUNK)
			if not Rect2(start,Vector2(Gen.CHUNK)).encloses(rect.grow(23)): continue
			if not Rect2(Vector2.ZERO,Gen.v(data.size)).encloses(rect.grow(96)): continue
			if claimed.any(func(other):return rect.grow(32).intersects(other)): continue
			if rect.grow(42).has_point(target): continue
			if data.anchors.any(func(a):return rect.grow(100).has_point(Gen.v(a))): continue
			if pos.distance_to(ARENAS[data.region])<470: continue
			if crosses(rect.grow(90),border_routes): continue
			if crosses(rect.grow(78),lanes) or crosses(rect.grow(32),trails): continue
			var door:=pos+Vector2(0,42)
			var spur:Array=[target,door]
			if target.y<pos.y+30:
				var side:=pos.x+signf(target.x-pos.x if target.x!=pos.x else 1)*(size.x/2+46)
				spur=[target,Vector2(side,target.y),Vector2(side,door.y),door]
			if crosses(rect.grow(24),[spur]) or claimed.any(func(other):return crosses(other,[spur])): continue
			trails.append(spur);approaches.append(spur)
			buffers.append(rect.grow(65));claimed.append(rect.grow(24))
			buildings.append({"id":poi.id,"kind":spec[0],"pos":pos,"size":size,"solid":true,"color":Color.WHITE,"label":poi.name,"template":poi.template})
			return
	push_warning("No safe pad for "+poi.id)
static func crosses(rect:Rect2,lines:Array) -> bool:
	for line in lines:
		for i in range(1,line.size()):
			var a:Vector2=line[i-1]
			var b:Vector2=line[i]
			if a.x<rect.position.x and b.x<rect.position.x or a.x>rect.end.x and b.x>rect.end.x: continue
			if a.y<rect.position.y and b.y<rect.position.y or a.y>rect.end.y and b.y>rect.end.y: continue
			if a==b: continue
			var normal:=(b-a).orthogonal()
			if absf((rect.get_center()-a).dot(normal))<=rect.size.dot(normal.abs())*.5: return true
	return false
func clear_for_detail(pos:Vector2) -> bool:
	for rect in buffers:
		if rect.has_point(pos): return false
	if crosses(Rect2(pos-Vector2(94,94),Vector2(188,188)),border_routes): return false
	return not crosses(Rect2(pos-Vector2(48,48),Vector2(96,96)),approaches)

