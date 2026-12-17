extends RefCounted
## A projection over the saved v1 graph. Smaller distance multipliers are wider.
const Gen=preload("res://scripts/world_generator_v1.gd")
const HIGHWAY=.88
const BRANCH=1.55
const PATH=3.65
const SOUTH={"id":"south_ferry","destination":"Southbank ferry","direction":"south","travel":false}

static func width(area,index:int,i:int)->float:
	if area.get("geo")!=null and area.geo.grades.size()==area.routes.size():return area.geo.grades[index][i-1]
	var line:Array=area.routes[index]
	var a:Vector2=line[i-1]
	var b:Vector2=line[i]
	if area.area_id not in ["road","we03_wood"]:return 1.0
	if not area.has_method("stream_step"):
		if area.area_id=="we03_wood":return BRANCH if index==0 and i<=4 else PATH
		if index in [2,3] or (index==0 and i<=2):return HIGHWAY
		return BRANCH
	if area.area_id=="we03_wood":
		if line in area.sites.border_routes or line.has(Vector2(650,2032)):return BRANCH
		return PATH
	var data:Dictionary=area.layout
	var north:=Gen.v(data.nodes[1]);var east:=Gen.v(data.nodes[2])
	if (line.front()==north and line.back()==east) or line in area.sites.border_routes.slice(0,3):return HIGHWAY
	if line.front()==Vector2(180,1730) and (i<=2 or b==Vector2(100,1760)):return HIGHWAY
	if line.has(Vector2(2880,1750)):return HIGHWAY
	if line in area.sites.border_routes or line.front()==Vector2(650,640) or line.front()==Vector2(1510,80):return BRANCH
	return BRANCH if index<area.sites.lanes.size() else PATH

static func highway_distance(area,p:Vector2)->float:
	var gap:=INF
	for n in area.routes.size():
		var line:Array=area.routes[n]
		for i in range(1,line.size()):
			if width(area,n,i)==HIGHWAY:gap=minf(gap,p.distance_to(Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])))
	return gap

static func outlaw_post(area,home:Vector2)->Vector2:
	# Prefer concealed positions with a short escape back to the existing site.
	var best:=Vector2.INF
	var score:=-INF
	for n in 96:
		var p:Vector2=(home+Vector2.from_angle(n*2.39996)*sqrt(n)*30).round()
		if Vector2i(p)/Gen.CHUNK!=Vector2i(home)/Gen.CHUNK or not area.clear(p,16):continue
		if area.spawn.distance_to(p)<320 or area.points.any(func(pt):return pt.kind=="exit" and p.distance_to(pt.pos)<350):continue
		if area.area_id=="road" and p.distance_to(Vector2(1110,650))<575:continue
		if area.road_distance(p)<56 or highway_distance(area,p)<220:continue
		if not area.line_clear(p,home):continue
		var rank:=minf(area.road_distance(p),115)-p.distance_to(home)*.3
		if rank>score:score=rank;best=p
	return best

static func profile(area,id:String)->Dictionary:
	var kind:="Highwayman"
	if area.has_method("stream_step"):
		var tag:=id.get_slice(":",3)
		for site in area.layout.pois:
			if site.id.get_slice(":",3)!=tag:continue
			if site.template=="outlaw":kind="Cutthroat"
			elif site.template in ["camp","cache","ruin"]:kind="Robber"
			elif area.area_id=="we03_wood":kind="Cutthroat"
	elif area.area_id=="we03_wood":kind="Cutthroat"
	return {"name":kind,"notice":{"Highwayman":185,"Robber":132,"Cutthroat":166}[kind],"recovery":.68 if kind=="Cutthroat" else .9,"damage":9 if kind=="Cutthroat" else 7}

