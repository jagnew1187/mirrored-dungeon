extends RefCounted
const Seed=preload("res://scripts/world_seed.gd")
const Gen=preload("res://scripts/world_generator_v1.gd")
# Bands in the authored portion of both map generations, followed by streamed sites.
const SITES={
 "vigil":[[604,473,"garden","songbird finch"],[715,600,"garden","rabbit"]],
 "bannerfall":[[340,404,"yard","hen hen rooster"],[1550,325,"garden","finch squirrel"],[865,731,"garden","songbird"],[165,1145,"drain","rat rat"],[1760,1170,"verge","dog crow"],[1320,1172,"yard","hen"],[440,612,"court","tabby"],[1170,572,"court","black"],[1520,865,"court","gray"],[812,952,"court","ginger"]],
 "road":[[397,396,"forest","deer rabbit songbird"],[1060,316,"forest","squirrel grouse"],[1560,330,"forest","wolf"],[2390,310,"grain","rat rat"],[1260,880,"camp","dog"],[468,1320,"verge","pheasant rabbit"],[1780,1510,"ruin","crow raven"],[862,1900,"verge","rabbit pheasant"]],
 "we03_wood":[[382,1668,"wood","deer rabbit songbird"],[1135,1490,"wood","squirrel grouse deer"],[512,1152,"wood","wolf wolf"],[1200,893,"wood","grouse squirrel"],[614,421,"wood","deer songbird"],[1350,312,"deep","bear"],[2460,409,"ruin","raven"],[2800,1460,"forest","pheasant finch"],[808,726,"wood","buck"]]
}
static func plan(region: String,data: Dictionary) -> Array:
 var result: Array=[]
 if not SITES.has(region):return result
 var groups: Array=SITES[region].duplicate(true)
 var seed: String=data.get("seed","legacy")
 if not data.is_empty():
  for poi in data.pois:
   var spot:=Gen.v(poi.pos)
   var biome: String="wood" if region=="we03_wood" else ("forest" if spot.y<1750 else "verge")
   var animals: String={"wood":"grouse songbird","forest":"deer squirrel","verge":"rabbit pheasant"}[biome]
   if poi.template=="ruin":biome="ruin";animals="raven crow"
   elif poi.template=="camp" and region=="road":biome="camp";animals="dog"
   elif poi.template=="outlaw" and biome!="verge":animals="wolf wolf"
   groups.append([spot.x+174,spot.y+115,biome,animals])
  for i in data.nodes.size():
   var spot:=Gen.v(data.nodes[i])
   if spot.x<3072 and spot.y<2112:continue
   var forest:=region=="we03_wood" or spot.y<1700
   var animals: String=["deer rabbit","wolf","songbird squirrel","grouse deer"][i%4] if forest else ["crow","rabbit pheasant"][i%2]
   groups.append([spot.x-205,spot.y-155,"forest" if forest else "verge",animals])
 for i in groups.size():
  var g: Array=groups[i]
  var stream=Seed.stream(seed,region,"fauna",str(i))
  var members: PackedStringArray=g[3].split(" ")
  for j in members.size():
   var center:=Vector2(g[0],g[1])+Vector2(j*57+stream.between(-18,18),j*25+stream.between(-19,19))
   if not data.is_empty():center=center.clamp(Vector2(85,160),Gen.v(data.size)-Vector2(85,85))
   # Preserve legacy IDs and separate unrelated species into neighboring pockets.
   if j>0 and members[j]!=members[0] and g[2]!="yard":
    center+=Vector2(-124,-122) if j==1 else Vector2(56,76)
    center=center.clamp(Vector2(64,76),Gen.v(data.size)-Vector2(64,76) if not data.is_empty() else Vector2(3000,2040))
   var id: String="fauna:v1:%s:%d:%d:%s"%[region,i,j,members[j]]
   result.append({"id":id,"key":members[j],"center":center,"pack":i,"habitat":g[2],"roll":Seed.word(seed,region,"drop",id)})
 return result

static func setback(key: String) -> float:
 return {"bear":193,"wolf":146,"buck":102,"dog":83,"rat":82,"crow":5,"deer":94,"squirrel":70,"grouse":77,"pheasant":77,"tabby":26,"ginger":26,"gray":26,"black":26}.get(key,58)

static func cover(area,site: Dictionary) -> Array:
 var anchors: Array=[]
 if area.has_method("stream_step"):
  var cell:=Vector2i(site.center)/Gen.CHUNK
  if area.chunks.has(cell):
   for item in area.chunks[cell].records:
    if item.kind in ["tree","log","shrub","rock"] and item.pos.distance_to(site.center)<320:anchors.append(item.pos)
 else:
  for rect in area.solids:
   var edge: Vector2=rect.get_center()+Vector2(0,rect.size.y*.5)
   if edge.distance_to(site.center)<340:anchors.append(edge)
 return anchors

static func quality(p: Vector2,anchors: Array,key: String) -> float:
 var nearest:=310.0
 var cluster:=0
 for at in anchors:
  var gap:=p.distance_to(at)
  nearest=minf(nearest,gap)
  if gap<132:cluster+=1
 var desired:=90 if key in ["deer","buck","bear"] else 36
 return -absf(nearest-desired)*(.95 if key=="squirrel" else .63)+mini(cluster,4)*6.0

static func nest(area,site: Dictionary,spec: Dictionary) -> Vector2:
 var margin:=28 if spec.id=="bear" else 14
 var anchors:=cover(area,site)
 site.cover=anchors
 var best:=Vector2.INF
 var score:=-INF
 var hunter: bool=spec.id in ["wolf","bear"]
 var town: bool=area.area_id in ["vigil","bannerfall"]
 for i in 69:
  var p: Vector2=(site.center+Vector2.from_angle(i*2.39996)*sqrt(i)*23).round()
  if spec.id=="wolf" and site.id.split(":")[4]=="1" and p.x<site.center.x+18:continue
  if area.has_method("stream_step") and Vector2i(p)/Gen.CHUNK!=Vector2i(site.center)/Gen.CHUNK:continue
  if not Rect2(Vector2(45,45),area.bounds-Vector2(90,90)).has_point(p) or not area.clear(p,margin):continue
  if area.points.any(func(x):return p.distance_to(x.pos)<(165 if hunter or x.kind=="exit" else 85 if spec.damage else 56)):continue
  if p.distance_to(area.spawn)<(260 if spec.damage else 65):continue
  if spec.damage:
   if area.area_id=="road" and (p.distance_to(Vector2(700,1530))<430 or p.distance_to(Vector2(2230,850))<345):continue
   if area.area_id=="we03_wood" and p.distance_to(Vector2(2170,772))<465:continue
  if hunter and (town or area.locations.any(func(x):return p.distance_to(x.pos)<190)):continue
  var distance: float=area.road_distance(p)
  if distance<setback(spec.id):continue
  var rank:=quality(p,anchors,spec.id)-p.distance_to(site.center)*.39
  if hunter:rank+=minf(280,distance)*.37
  if rank>score:score=rank;best=p
 return best

static func thicket(data: Dictionary,cell: Vector2i,sites,records: Array) -> Array:
 var result: Array=[]
 if data.region!="we03_wood":return result
 var rng=Seed.stream(data.seed,data.region,"understorey",str(cell))
 var base:=Vector2(cell*Gen.CHUNK)
 var trees: Array=records.filter(func(j):return j.kind=="tree")
 for n in trees.size():
  var tree: Dictionary=trees[n]
  if n%3==0 or tree.pos.y>2820:continue
  var offset:=Vector2(rng.between(-71,71),rng.between(-54,60))
  var pos: Vector2=tree.pos+offset
  if not Rect2(base+Vector2(36,36),Vector2(Gen.CHUNK)-Vector2(72,72)).has_point(pos):continue
  if Gen.reserved(pos,data) or not sites.clear_for_detail(pos):continue
  if pos.distance_to(Gen.v(data.quest_cache))<150:continue
  if offset.length()<34:continue
  # Decorative siblings share the original root's navigation footprint.
  var kind: String=["tree","tree","tree","log","shrub","rock"][rng.between(0,5 if n%3==1 else 2)]
  result.append({"kind":kind,"pos":pos,"solid":false,"size":Vector2(24,22),"color":Color("667748"),"label":"","id":"grove:"+tree.id})
 return result
