extends RefCounted
## Keep this version immutable once released. Saves pin this implementation.
const Seed=preload("res://scripts/world_seed.gd")
const CHUNK=Vector2i(1536,1056)
const SIZES={"road":[9216,6336],"we03_wood":[6144,4224]}
const TEMPLATES=[
	{"id":"camp","name":"Abandoned campsite","prop":"tent","reward":"tonic","clearance":150,"spacing":400,"regions":["road","we03_wood"],"enemy":false},
	{"id":"shrine","name":"Hidden shrine","prop":"cross","reward":"tonic","clearance":150,"spacing":400,"regions":["road","we03_wood"],"enemy":false},
	{"id":"ruin","name":"Roadside ruin","prop":"rubble","reward":"tonic","clearance":180,"spacing":400,"regions":["road","we03_wood"],"enemy":false},
	{"id":"cache","name":"Woodland cache","prop":"chest","reward":"tonic","clearance":150,"spacing":400,"regions":["road","we03_wood"],"enemy":false},
	{"id":"shelter","name":"Traveler's shelter","prop":"pavilion","reward":"tonic","clearance":150,"spacing":400,"regions":["road","we03_wood"],"enemy":false},
	{"id":"outlaw","name":"Outlaw camp","prop":"tent","reward":"tonic","clearance":160,"spacing":400,"regions":["road","we03_wood"],"enemy":true}
]
static func v(p: Array) -> Vector2: return Vector2(p[0],p[1])
static func a(p: Vector2) -> Array: return [roundi(p.x),roundi(p.y)]
static func normalized(value: Variant) -> Variant:
	if value is float and value==floor(value): return int(value)
	if value is Array:
		var out: Array=[]
		for item in value: out.append(normalized(item))
		return out
	if value is Dictionary:
		var out: Dictionary={}
		for key in value: out[key]=normalized(value[key])
		return out
	return value
static func signature(value: Variant) -> String: return JSON.stringify(normalized(value)).sha256_text()

static func layout(seed: String,region: String) -> Dictionary:
	var size: Array=SIZES[region];var rng=Seed.stream(seed,region,"roads")
	var nodes: Array=[];var edges: Array=[];var roads: Array=[]
	var jitter_x: int=(size[0]-1200)/12;var jitter_y: int=(size[1]-1300)/12
	# Jittered connected graph; a spanning comb plus optional horizontal edges.
	for y in range(3):
		for x in range(3):
			nodes.append([int(600+(x+.5)*(size[0]-1200)/3)+rng.between(-jitter_x,jitter_x),int(650+(y+.5)*(size[1]-1300)/3)+rng.between(-jitter_y,jitter_y)])
	for y in range(3):
		for x in range(3):
			var i:=y*3+x
			if y<2: edges.append([i,i+3])
			if x<2 and (y==0 or y==2 or rng.between(0,99)<65): edges.append([i,i+1])
			if x<2 and y<2 and rng.between(0,99)<40: edges.append([i,i+4])
	for edge in edges:
		var p:=v(nodes[edge[0]]);var q:=v(nodes[edge[1]])
		var middle: Vector2=(p+q)/2+Vector2(rng.between(-170,170),rng.between(-130,130))
		roads.append([a(p),a(middle),a(q)])
	var anchors: Array
	var authored: Array
	if region=="road":
		anchors=[[180,1730],[650,640],[2700,470],[100,1760],[2900,1760],[700,1530],[650,80],[1510,80],[2600,590],[2740,590],[2230,850]]
		authored=[[[180,1730],[780,1500],[1500,1250],[2300,850],[2700,530]],[[780,1500],[650,650],[1500,650],[2300,850]],[[1500,1250],[2600,1650],[2880,1750]],[[650,640],[560,440],[650,80]],[[1510,80],[1510,650]],[[2700,530],[2700,470]],[[180,1730],[100,1760]],[[2880,1750],[2900,1760]],[[780,1500],[700,1530]]]
		roads.append([[1500,1250],nodes[0]])
	else:
		anchors=[[650,1936],[650,2032],[1510,2032],[860,1142],[2170,772]]
		authored=[[[650,2032],[650,1750],[1050,1600],[860,1142],[1500,1142],[1850,900],[2170,772]],[[2170,772],[2480,1300],[2100,1720],[1510,2032]]]
		roads.append([[1500,1142],nodes[0]])
	roads.append_array(authored)
	var pois: Array=[];var territories: Array=[];var clearings: Array=[]
	var prng=Seed.stream(seed,region,"landmarks");var count:=prng.between(6,9)
	for index in range(count):
		var base: Vector2=v(nodes[index]);var offset:=Vector2(prng.between(-240,240),prng.between(-180,180));var pos:=base+offset
		if region=="road" and pos.x<3100 and pos.y<2200: pos.y=2450
		if region=="we03_wood" and pos.distance_to(Vector2(2170,772))<650: pos.y=1900
		pos=pos.clamp(Vector2(300,300),v(size)-Vector2(300,300))
		# Keep solid prefab footprints within their deterministic owner chunk.
		var owner:=Vector2i(pos)/CHUNK;var start:=Vector2(owner*CHUNK)
		pos=pos.clamp(start+Vector2(100,130),start+Vector2(CHUNK)-Vector2(100,100))
		var valid:=true
		for other in pois:
			if pos.distance_to(v(other.pos))<400: valid=false
		for anchor in anchors:
			if pos.distance_to(v(anchor))<240: valid=false
		if not valid: continue # deterministic rejection; essential content never depends on this POI.
		var template: Dictionary=TEMPLATES[(index+prng.between(0,5))%TEMPLATES.size()]
		var id: String="we04:%s:poi:%d"%[region,index]
		pois.append({"id":id,"template":template.id,"name":template.name,"pos":a(pos),"prop":template.prop,"reward":template.reward,"radius":template.clearance})
		clearings.append({"pos":a(pos),"radius":template.clearance});roads.append([nodes[index],a(pos)])
		if index%2==0:
			var erng=Seed.stream(seed,region,"enemies",str(index));var ep:=pos+Vector2(erng.between(120,210),erng.between(140,210))
			ep=ep.clamp(Vector2(120,120),v(size)-Vector2(120,120))
			territories.append({"id":"we04:%s:patrol:%d"%[region,index],"pos":a(ep),"role":["militia","archer","raider"][erng.between(0,2)]});clearings.append({"pos":a(ep),"radius":100});roads.append([a(pos),a(ep)])
	var environment=Seed.stream(seed,region,"terrain")
	var out: Dictionary={"seed":seed,"version":1,"region":region,"size":size.duplicate(),"nodes":nodes,"edges":edges,"roads":roads,"anchors":anchors,"pois":pois,"territories":territories,"clearings":clearings,"forest":environment.between(35,85),"rugged":environment.between(5,55),"tint":environment.between(0,100)}
	# Existing optional cache resolves from generated data, never a second fixed coordinate.
	if region=="we03_wood": out.quest_cache=pois[Seed.word(seed,region,"discoveries","pilgrim-cache")%pois.size()].pos.duplicate()
	return out

static func road_distance(p: Vector2,roads: Array) -> float:
	var best:=INF
	for road in roads:
		for i in range(1,road.size()): best=minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,v(road[i-1]),v(road[i]))))
	return best

static func reserved(p: Vector2,data: Dictionary) -> bool:
	for anchor in data.anchors:
		if p.distance_to(v(anchor))<130: return true
	var arena:=Vector2(700,1530) if data.region=="road" else Vector2(2170,772)
	if p.distance_to(arena)<450: return true
	for c in data.clearings:
		if p.distance_to(v(c.pos))<float(c.radius): return true
	return road_distance(p,data.roads)<120

static func noise(seed: String,region: String,p: Vector2i) -> int:
	# Integer bilinear value noise: identical inputs and decisions on native/Wasm.
	var cell:=Vector2i(p.x/900,p.y/900);var dx:=p.x%900;var dy:=p.y%900
	var n00:=Seed.word(seed,region,"density","%d,%d"%[cell.x,cell.y])%101
	var n10:=Seed.word(seed,region,"density","%d,%d"%[cell.x+1,cell.y])%101
	var n01:=Seed.word(seed,region,"density","%d,%d"%[cell.x,cell.y+1])%101
	var n11:=Seed.word(seed,region,"density","%d,%d"%[cell.x+1,cell.y+1])%101
	return ((n00*(900-dx)+n10*dx)*(900-dy)+(n01*(900-dx)+n11*dx)*dy)/810000

static func chunk(data: Dictionary,cell: Vector2i) -> Array:
	var key: String="%d,%d"%[cell.x,cell.y];var rng=Seed.stream(data.seed,data.region,"vegetation",key);var result: Array=[]
	var origin:=cell*CHUNK;var extent:=v(data.size)
	for i in range(125):
		var p:=Vector2i(origin.x+rng.between(0,CHUNK.x-1),origin.y+rng.between(0,CHUNK.y-1))
		var local:=p-origin
		if local.x<24 or local.y<24 or local.x>CHUNK.x-24 or local.y>CHUNK.y-24: continue
		if p.x<35 or p.y<180 or p.x>extent.x-35 or p.y>extent.y-35: continue
		if noise(data.seed,data.region,p)>data.forest or reserved(Vector2(p),data): continue
		result.append({"id":"%s:%s:tree:%d"%[data.region,key,i],"kind":"tree","pos":[p.x,p.y],"size":[24,22],"solid":true})
	var rocks=Seed.stream(data.seed,data.region,"obstacles",key)
	for i in range(18):
		var p:=Vector2(origin.x+rocks.between(40,CHUNK.x-40),origin.y+rocks.between(40,CHUNK.y-40))
		if reserved(p,data): continue
		var rugged: bool=rocks.between(0,100)<data.rugged
		result.append({"id":"%s:%s:rock:%d"%[data.region,key,i],"kind":"rock" if rugged else "shrub","pos":a(p),"size":[32,16],"solid":rugged})
	for poi in data.pois:
		var p:=v(poi.pos)-Vector2(0,65)
		if Vector2i(p)/CHUNK!=cell: continue
		result.append({"id":poi.id,"kind":poi.prop,"pos":a(p),"size":[70,30],"solid":true,"name":poi.name})
	return result

static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String]=[];var extent:=v(data.size)
	for p in data.nodes+data.anchors:
		if not Rect2(Vector2.ZERO,extent).has_point(v(p)): errors.append("out of bounds")
	var seen: Dictionary={0:true};var queue: Array=[0]
	while not queue.is_empty():
		var n: int=queue.pop_front()
		for edge in data.edges:
			var other: int=edge[1] if edge[0]==n else (edge[0] if edge[1]==n else -1)
			if other>=0 and not seen.has(other): seen[other]=true;queue.append(other)
	if seen.size()!=data.nodes.size(): errors.append("disconnected graph")
	for p in data.anchors:
		if road_distance(v(p),data.roads)>100: errors.append("disconnected anchor")
	for i in range(data.pois.size()):
		var poi: Dictionary=data.pois[i]
		if road_distance(v(poi.pos),data.roads)>1: errors.append("POI lacks trail")
		for j in range(i):
			if v(poi.pos).distance_to(v(data.pois[j].pos))<400: errors.append("POI spacing")
	for t in data.territories:
		if not Rect2(Vector2(30,30),extent-Vector2(60,60)).has_point(v(t.pos)): errors.append("invalid spawn")
	return errors
