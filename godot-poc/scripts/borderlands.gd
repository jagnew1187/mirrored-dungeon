extends RefCounted
# Versioned projection over immutable v1 data. No campaign writes.
const Gen=preload("res://scripts/world_generator_v1.gd")
const Seed=preload("res://scripts/world_seed.gd")
const Road=preload("res://scripts/road_network.gd")
const BRIDGE=Vector2(8740,1760)
static var mode:=-1
static func enabled()->bool:
 if mode<0:
  var old:bool="--legacy-world" in OS.get_cmdline_user_args()
  if OS.has_feature("web"):old=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('world')"))=="03c"
  mode=int(not old)
 return mode==1

var legacy:Array=[]
var original:Array=[]
var revised:=false
func stand_distance(pos:Vector2)->float:
 var best:=INF
 for line in original:
  for i in range(1,line.size()):best=minf(best,pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos,line[i-1],line[i])))
 return sqrt(best)

var grades:Array=[]
var wood:=false
var drains:=PackedFloat32Array()
var banks:=PackedVector2Array()
var highway:Array=[]
var removed:=0
var original_banks:=PackedVector2Array()

func plan(a)->Array:
 legacy=a.routes.duplicate(true)
 wood=a.area_id=="we03_wood"
 var lines:Array=[]
 # V1 reserves a 120 px corridor on both sides of each original road.
 # Only verge probes around optional spurs need explicit tree samples.

 # Preserve V1 tie-ins and the two through spines. Delete optional diagonals,
 # the parallel north cut and the redundant Cross-to-mill chord.
 for n in a.routes.size():
  var src:Array=a.routes[n]
  if n<a.layout.edges.size():
   var edge:Array=a.layout.edges[n]
   if edge[1]-edge[0]==4 or (not wood and edge==[0,1]):
    removed+=1
    continue
  if not wood and src.front()==Vector2(780,1500) and src.back()==Vector2(2300,850):
   src=src.slice(0,3)
   removed+=1
  # Avoid drawing the short return spur twice where it lies on the highway.
  if not wood and src.front()==Vector2(780,1500) and src.back()==Vector2(700,1530):continue
  var line:Array=[src.front()]
  var widths:Array=[]
  for i in range(1,src.size()):
   var start:Vector2=src[i-1]
   var end:Vector2=src[i]
   var grade:=Road.width(a,n,i)
   if not wood and src.front()==Vector2(780,1500):grade=Road.BRANCH
   var delta:=end-start
   var length:=delta.length()
   if length<1:continue
   var normal:=delta.orthogonal().normalized()
   var steps:=clampi(ceili(length/270.),1,8) if length>320 else 1
   var amount:=minf(length*.056,30. if grade<1 else 39.)
   if start.x>=8626 or end.x==9216:amount=0.
   var mid:=start.lerp(end,.5)
   # Compare two shoulders in the existing cleared corridor. Prefer low
   # obstruction, gentle ground and a shorter crossing near the stream.
   var left:=cost(mid+normal*amount,a)
   var right:=cost(mid-normal*amount,a)
   amount*=1. if left<right else -1.
   for step in range(1,steps+1):
    var t:=float(step)/steps
    var point:=end if step==steps else start.lerp(end,t)+normal*(amount*sin(t*PI))
    if step!=steps:point=point.round()
    line.append(point)
    widths.append(grade)
  if line.size()>1:
   # Round bends inside the original cleared shoulder. Junctions remain pinned.
   var rounded:=line.duplicate()
   for h in range(1,line.size()-1):
    var v:Vector2=line[h]
    if v in [Vector2(780,1500),Vector2(1500,1250),Vector2(3300,1760),Vector2(650,650),Vector2(1500,650),Vector2(860,1142),Vector2(2170,772),Vector2(1500,1142)] or v.x>=8626:continue
    if widths[h]!=widths[h-1] or minf(v.distance_to(line[h-1]),v.distance_to(line[h+1]))<96:continue
    var adjust:Vector2=((line[h-1]+line[h+1])*.5-v).limit_length(65.)
    rounded[h]=(v+adjust*.42).round()
   lines.append(rounded)
   grades.append(widths)
   for j in widths.size():
    if widths[j]==Road.HIGHWAY:highway.append([rounded[j],rounded[j+1]])
 return lines

func cost(p:Vector2,a)->float:
 var score:=float(Gen.noise(a.layout.seed,a.area_id,Vector2i(p)))*.04
 for box in a.sites.buffers:
  if box.grow(38).has_point(p):score+=50
 # Avoid a high-density edge and favor the existing bridge or gravel ford.
 var gap:=absf(p.x-creek(p.y))
 if gap<96:score+=4.*(1.-gap/96.)
 return score

func old_distance(p:Vector2)->float:
 var best:=INF
 for line in legacy:
  for i in range(1,line.size()):best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])))
 return sqrt(best)

# A headwater follows the shallow southward fall of the wood and spills
# onto the rural plain, then drains southeast into the main channel.
func creek(y:float)->float:
 var v:=y-4224. if wood else y
 var turn:=maxf(v-1980.,0.)
 return 3560.+96.*sin(v*.0042)+34.*sin(v*.012)+13.*sin(v*.021)+turn*1.68

func drainage(a):
 for i in int(a.bounds.y/24)+1:
  var y:=float(i*24)
  var x:=creek(y)
  # Avoid the masonry and quest pads. Both maps meet on the same outlet.
  var bend:=0.
  for box in a.sites.claimed:
   var b:Rect2=box
   var center:=b.get_center()
   if absf(center.y-y)>b.size.y*.5+180. or absf(center.x-x)>b.size.x*.5+160.:continue
   var side:=signf(creek(center.y)-center.x)
   if side==0:side=1.
   var shift:=smoothstep(0.,160.,b.size.y*.5+180.-absf(center.y-y))
   bend+=side*maxf(0.,b.size.x*.5+64.-side*(x-center.x))*shift
  for site in a.layout.pois+a.layout.territories:
   var at:=Gen.v(site.pos)
   if absf(y-at.y)>152. or absf(at.x-x)>165.:continue
   var sign_x:=1. if creek(at.y)>=at.x else -1.
   bend+=sign_x*maxf(0.,90.-sign_x*(x+bend-at.x))*smoothstep(0.,116.,152.-absf(at.y-y))
  drains.append(roundf(x+bend*smoothstep(0.,220.,absf(y-4224. if wood else y))))
  if not wood:
   var meander:=smoothstep(92.,490.,absf(y-1760.))
   var offset:=(sin(y*.0052)*89.+sin(y*.013)*19.+sin(y*.0019)*52.)*meander
   var half_width:=101.+(13.*sin(y*.011)+10.*sin(y*.004))*meander
   banks.append(Vector2(roundf(8740.+offset),roundf(half_width)))

 # Bend the headwater around existing growth instead of painting over trunks.
 var nearby:Dictionary={}
 for i in drains.size():
  var xx:=drains[i]
  if xx>8800:continue
  var trial:=Vector2(xx,i*24)
  for dx in [-98.,98.]:
   var key:=Vector2i(trial+Vector2(dx,0))/Gen.CHUNK
   if not a.valid_cell(key) or nearby.has(key):continue
   nearby[key]=[]
   for j in Gen.chunk(a.layout,key):
    if j.kind in ["tree","shrub","rock"]:nearby[key].append(Gen.v(j.pos))
 var offsets:=PackedFloat32Array()
 for i in drains.size():
  var point:=Vector2(drains[i],i*24)
  var chosen:=0.
  var low:=INF
  var choices:Array=[]
  for dx in [-98.,98.]:
   var key:=Vector2i(point+Vector2(dx,0))/Gen.CHUNK
   if not nearby.has(key) or key in choices:continue
   choices.append(key)
  var samples:Array=[]
  for key in choices:
   for at in nearby[key]:
    if point.distance_squared_to(at)<125*125:samples.append(at)
  for shift in [0.,-20.,20.,-40.,40.,-60.,60.]:
   var z:Vector2=point+Vector2(shift,0)
   var price:=absf(shift)*.22
   for at in samples:price+=maxf(0.,64.-z.distance_to(at))
   if price<low:low=price;chosen=shift
  offsets.append(chosen)
 for i in range(2,drains.size()-2):
  var smooth:float=(offsets[i-2]+2*offsets[i-1]+4*offsets[i]+2*offsets[i+1]+offsets[i+2])/10.
  drains[i]+=roundf(smooth)
 original_banks=banks.duplicate()

func water(p:Vector2)->Vector2:
 var k:=clampi(floori(p.y/24.),0,drains.size()-2)
 var t:=clampf(p.y/24.-k,0.,1.)
 return Vector2(lerpf(drains[k],drains[k+1],t),0.) if wood else banks[k].lerp(banks[k+1],t)

func stream_gap(p:Vector2)->float:
 var k:=clampi(floori(p.y/24.),0,drains.size()-2)
 var slope:=(drains[k+1]-drains[k])/24.
 return absf(p.x-lerpf(drains[k],drains[k+1],p.y/24.-k))/sqrt(1.+slope*slope)

func blocked(p:Vector2,radius:float)->bool:
 if wood or p.x<8300. or absf(p.y-1760.)<78.-radius:return false
 var river:=water(p)
 return absf(p.x-river.x)<river.y-9.+radius

func recover(a,p:Vector2)->Vector2:
 if not blocked(p,12.):return p
 for r in range(2,320,2):
  for j in 24:
   var test:Vector2=(p+Vector2.from_angle(j*TAU/24.)*r).round()
   if a.clear(test,15):return test
 return p

# Shift the deep run away from V1 resource sites, keeping the same section
# at each chunk boundary. Never reroll a plant or change its identifier.
func cross_section(a,cell:Vector2i,c:Dictionary):
 var base:=cell.y*44
 for i in range(base,base+45):banks[i]=original_banks[i]
 var protected_spots:Array=c.plants.duplicate()
 for j in c.records:
  if j.pos.x>8330 and not j.kind in ["tree","rock","shrub","log"]:protected_spots.append(j)
 for k in range(base+1,base+44):
  var y:=float(k*24)
  if absf(y-1760.)<103.:continue
  var target:=banks[k]
  for h in protected_spots:
   var dy:=absf(h.pos.y-y)
   if dy>145.:continue
   var side:=1. if h.pos.x<=original_banks[roundi(h.pos.y/24.)].x else -1.
   var amount:=maxf(0.,target.y+42.-side*(target.x-h.pos.x))
   target.x+=side*amount*(1.-smoothstep(36.,145.,dy))
  banks[k]=target.round()
 var body:=StaticBody2D.new()
 body.collision_layer=1 if a.visible else 0
 body.collision_mask=0
 for k in range(base,base+44):
  var y0:=float(k*24)
  var y1:=y0+24.
  if y0>=1682. and y1<=1838.:continue
  if y0<1682.:y1=minf(y1,1682.)
  if y1>1838.:y0=maxf(y0,1838.)
  var a0:=water(Vector2(0,y0))
  var a1:=water(Vector2(0,y1))
  var poly:=ConvexPolygonShape2D.new()
  poly.points=PackedVector2Array([Vector2(a0.x-a0.y+9,y0),Vector2(a0.x+a0.y-9,y0),Vector2(a1.x+a1.y-9,y1),Vector2(a1.x-a1.y+9,y1)])
  var collider:=CollisionShape2D.new()
  collider.shape=poly
  body.add_child(collider)
 c.root.add_child(body)
 c.bodies.append(body)

func bind_ground(mat:ShaderMaterial,cell:Vector2i):
 mat.shader=preload("res://scripts/junctions.gdshader") if revised else preload("res://scripts/borderlands.gdshader")
 mat.set_shader_parameter("field",preload("res://assets/terrain03c/field.png"))
 mat.set_shader_parameter("woodland",wood)
 # Pack integer channel positions losslessly for WebGL2, with shared endpoints.
 var img:=Image.create(45,2,false,Image.FORMAT_RGBA8)
 for i in 45:
  var k:=cell.y*44+i
  var cx:=int(drains[k])
  img.set_pixel(i,0,Color8(cx%256,cx/256,0))
  if not wood:
   var bx:=int(banks[k].x)
   img.set_pixel(i,1,Color8(bx%256,bx/256,int(banks[k].y)))
 mat.set_shader_parameter("sections",ImageTexture.create_from_image(img))

func place(item,j):
 if not j.kind in ["tree","rock","shrub","log"]:return
 var at:Vector2=j.pos
 if j.kind=="tree":item.set_meta("species",["oak","pine","birch"][posmod(int(at.x+at.y),3)])
 if not wood and at.x<=8300 and j.kind=="tree":
  for segment in highway:
   var other:=Geometry2D.get_closest_point_to_segment(at,segment[0],segment[1])
   if other.distance_to(at)<312. and absf(other.x-at.x)<184. and at.y>other.y and at.y-other.y<304.:
    item.scale=Vector2.ONE*clampf((at.y-other.y-62.)/228.,.67,1.)
    break
 if not wood and at.x>8300:
  var b:=water(at)
  if absf(at.x-b.x)<b.y-8. and absf(at.y-1760.)>80.:
   var direction:=signf(at.x-b.x)
   var setback:=96. if absf(at.y-1760.)<368 else 10.
   item.position.x=b.x+(1. if direction==0 else direction)*(b.y+setback+posmod(int(at.y),38))
  # Younger growth on the maintained approach, retaining every visual anchor.
  if j.kind=="tree" and absf(item.position.x-8740)<296 and at.y>1810 and at.y<2180:
   item.scale=Vector2.ONE*clampf((at.y-1834.)/318.,.39,.85)
  elif j.kind=="tree" and absf(item.position.x-8740)<280 and absf(at.y-1760.)<385:
   item.scale=Vector2.ONE*.74
 # Shallow channels support exposed roots, never create new collision.

func stand(a,cell:Vector2i,records:Array,plants:Array,parent):
 var random=Seed.stream(a.layout.seed,a.area_id,"woodland-v4",str(cell))
 var base:=Vector2(cell*Gen.CHUNK)
 var taken:Array=[]
 for j in records:
  if j.kind=="tree":taken.append(j.pos)
 var phase:=float(Seed.word(a.layout.seed,a.area_id,"hollows","v4")%127)
 for n in (33 if wood else 6):
  var hub:=base+Vector2(random.between(24,1512),random.between(28,1028))
  var riparian:=stream_gap(hub)<208.
  if not wood and not riparian and n>1:continue
  if wood and sin(hub.x*.004+phase)+cos(hub.y*.005)>1.36:continue
  var species:=random.between(0,2)
  for m in (6 if wood else 3):
   var pos:Vector2=(hub+Vector2(random.between(-142,142),random.between(-108,108))).round()
   if not Rect2(base+Vector2(16,18),Vector2(Gen.CHUNK)-Vector2(32,36)).has_point(pos):continue
   if pos.distance_to(Vector2(2170,772) if wood else Vector2(700,1530))<395.:continue
   if not a.land_clear(pos,28) or not a.sites.clear_for_detail(pos):continue
   if stream_gap(pos)<44. or (not wood and (pos.x>8250 or stand_distance(pos)<182)):continue
   if stand_distance(pos)<88. or (not wood and pos.x<1100):continue
   if taken.any(func(t):return t.distance_squared_to(pos)<68*68):continue
   if plants.any(func(t):return t.distance_squared_to(pos)<96*96):continue
   if a.points.any(func(pt):return not pt.get("life01",false) and pt.pos.distance_to(pos)<(242 if pt.kind=="exit" else 148)):continue
   var tree=preload("res://scripts/art01_registry.gd").make({"id":"woodland-v4:%s:%d:%d"%[cell,n,m],"kind":"tree","pos":pos,"size":Vector2(24,22),"label":"","color":Color.WHITE})
   tree.set_meta("species",["oak","pine","birch"][species if m%4!=3 else (species+1)%3])
   tree.scale=Vector2.ONE*[.76,.85,.95,1.][random.between(0,3)]
   parent.add_child(tree)
   taken.append(pos)
