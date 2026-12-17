extends Node2D
## A single retained drawing per terrain chunk. No simulation, hitboxes or save entries.
const ATLAS=preload("res://assets/flora/details.png")
const Gen=preload("res://scripts/world_generator_v1.gd")
const Seed=preload("res://scripts/world_seed.gd")
const VIGIL=[[24,313,319],[28,907,360]]
# Keep the existing town placements. The old camp exclusion list suppressed the bakery basket at (655,643).
const TOWN=[[24,104,288],[31,580,299],[31,1372,265],[31,174,1035],[30,1456,291],[25,1750,299],[27,609,642],[28,252,643],[29,462,627],[25,1477,658],[24,1573,617],[2,1760,646],[27,1810,642],[26,825,645],[25,1148,937],[27,1235,619],[28,1039,1021],[29,1367,1127],[30,1564,1131],[24,565,1075],[31,371,1153],[3,151,978],[26,207,987],[25,1797,1060],[2,1964,1068]]
var entries:Array=[]
var region:Rect2
var reserved:Array
var terrain:Node
var random_stream

const Review=preload("res://scripts/art_review.gd")
const STAGED=preload("res://assets/af03a/details.png")
# Source x, width, height, ground x and y in the appended fifth row.
const PATCH={1:[0,42,36,20,30],3:[48,48,34,24,30],16:[144,41,24,20,20],24:[192,43,29,20,24],26:[240,36,26,17,22],6:[336,46,26,21,21]}
# Keep the seeded records. In review only, omit isolated wreckage and
# radial root decals that cannot meet a trunk. Evaluate once per chunk.
var omitted:Dictionary={}
func review_context(records:Array,woodland:=false)->void:
 for entry in entries:
  var at:Vector2=entry[1]
  if entry[0]==11:
   if not records.any(func(rec):return rec.kind=="tree" and at.distance_squared_to(rec.pos)<=36*36):
    omitted[at]=true
  elif entry[0] in [1,6] or (woodland and entry[0]==3):
   if not entries.any(func(other):return other[0] in [1,2,3,5,6,7] and other[1]!=at and at.distance_squared_to(other[1])<=150*150):
    omitted[at]=true

func _draw()->void:
 var sheet:=STAGED if Review.active else ATLAS
 for entry in entries:
  if omitted.has(entry[1]):continue
  var id:int=entry[0]
  if Review.active and PATCH.has(id):
   var a:Array=PATCH[id]
   var size:=Vector2(a[1],a[2])
   draw_texture_rect_region(sheet,Rect2(entry[1]-Vector2(a[3],a[4]),size),Rect2(Vector2(a[0],160),size))
   continue
  draw_texture_rect_region(sheet,Rect2(entry[1]-Vector2(24,37),Vector2(48,40)),Rect2((id%8)*48,(id >> 3)*40,48,40))

func put(id:int,p:Vector2,clearance:float)->bool:
 if not region.has_point(p) or not terrain.clear(p,16):return false
 if terrain.get("geo")!=null and terrain.geo.stream_gap(p)<32:return false
 if terrain.spawn.distance_to(p)<90 or terrain.road_distance(p)<clearance:return false
 for pt in terrain.points:
  if not pt.get("life01",false) and p.distance_to(pt.pos)<(165 if pt.kind=="exit" else 56):return false
 for at in reserved:
  if p.distance_to(at)<44:return false
 for entry in entries:
  if p.distance_to(entry[1])<48:return false
 entries.append([id,p])
 return true

func cluster(at:Vector2,start:int,count:int,spacing:float,clearance:float)->void:
 var angle:float=random_stream.between(0,628)*.01
 for i in count:
  # A shifted junction may cover the original six shrine surround candidates.
  # Try alternating angles just inside the ring, retaining the same item budget.
  for k in (12 if terrain.get("geo")!=null and start>=16 else 6):
   var delta:=Vector2.from_angle(angle+k*1.1+i*.77+(.24 if k>=6 else 0.))*(spacing+k*9 if k<6 else spacing-12+(k-6)*6)
   if put(start+i%8,(at+delta).round(),clearance):break

func dress(a:Node,parent:Node,cell:Vector2i,records:Array,plants:Array)->void:
 name="GroundDetails"
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 terrain=a;reserved=plants
 var streamed:=a.has_method("stream_step")
 region=Rect2(Vector2(cell*Gen.CHUNK),Vector2(Gen.CHUNK) if streamed else a.bounds).grow(-38)
 random_stream=Seed.stream(a.layout.seed if streamed else "fixed",a.area_id,"details",str(cell))
 if a.area_id in ["bannerfall","vigil"]:
  for part in (TOWN if a.area_id=="bannerfall" else VIGIL):
   put(part[0],Vector2(part[1],part[2]),29)
 else:
  var forest:bool=a.area_id=="we03_wood"
  if not forest:
   for part in [[4,3220,1878],[5,3364,1880],[2,3163,1884],[6,290,1582],[1,339,1550],[3,391,1532]]:
    put(part[0],Vector2(part[1],part[2]),98)
  for pt in a.points:
   if pt.id in ["cross","we03-shrine"] and region.has_point(pt.pos):
    cluster(pt.pos,16,4,108,75)
    cluster(pt.pos,20,4,148,75)
  if streamed:
   for site in a.layout.pois:
    var at:=Gen.v(site.pos)
    if not region.has_point(at):continue
    if site.template in ["ruin","shrine"]:cluster(at,16+random_stream.between(0,4),4,106,83)
    elif site.template in ["camp","outlaw","cache"]:cluster(at,random_stream.between(0,5),3,86,90)
  # Sample existing centerlines and offset toward a verge. Limit repeats per chunk.
  var verge:=0
  for line in a.routes:
   if verge>=(1 if forest else 3):break
   for k in range(1,line.size()):
    var u:Vector2=line[k-1];var v:Vector2=line[k]
    if u.distance_to(v)<190:continue
    var q:=Geometry2D.get_closest_point_to_segment(region.get_center(),u,v)
    if not region.grow(145).has_point(q):continue
    var side:=1 if random_stream.between(0,1) else -1
    var edge:Vector2=q+u.direction_to(v).orthogonal()*side*random_stream.between(119,153)
    if put(random_stream.between(0,7),edge.round(),112):verge+=1;break
  var trees:=records.filter(func(j):return j.kind in ["tree","log","shrub"])
  if not trees.is_empty():
   var offset:int=random_stream.between(0,trees.size()-1)
   var limit:=mini(trees.size(),(19 if cell.y<2 else 13) if forest else 6)
   for i in limit:
    var anchor:Vector2=trees[(offset+floori(float(i)*trees.size()/limit))%trees.size()].pos
    cluster(anchor,random_stream.between(8,15),1,48,92 if forest else 112)
 if Review.active:review_context(records,a.area_id=="we03_wood")
 terrain=null;reserved=[];random_stream=null
 parent.add_child(self)

