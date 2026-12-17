extends RefCounted
# Local projection only. The old centerlines remain the vegetation exclusion map.
const R=preload("res://scripts/road_network.gd")
const Gen=preload("res://scripts/world_generator_v1.gd")
static func enabled()->bool:
 if OS.has_feature("web"):return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('roads')"))!="original"
 return "--original-junctions" not in OS.get_cmdline_user_args()

var links:Dictionary={}
var obstacles:Dictionary={}
var edges:Array=[]
var output:Array=[]
var grades:Array=[]

func edge(u:Vector2,v:Vector2,g:float):
 if u!=v:edges.append([u,v,g])

# Split a real crossing on both roads, including near-coincident endpoints.
func split():
 var i:=0
 while i<edges.size():
  var a:Array=edges[i]
  for j in i:
   var b:Array=edges[j]
   if a[0] in b or a[1] in b:continue
   var q=Geometry2D.segment_intersects_segment(a[0],a[1],b[0],b[1])
   if q==null:continue
   var m:Vector2=q.round()
   for v in [a[0],a[1],b[0],b[1]]:
    if m.distance_to(v)<10:m=v;break
   for s in [a,b]:
    if m in s:continue
    edge(m,s[1],s[2])
    s[1]=m
  i+=1

func add_spur(a,dest:Vector2,origin:Vector2):
 var best:=INF
 var root:=origin
 var on:Array=[]
 for s in edges:
  var pt:=Geometry2D.get_closest_point_to_segment(dest,s[0],s[1])
  var dist:=pt.distance_to(dest)
  if dist<1:return
  if dist>=best:continue
  # Do not leave the original shoulder to shortcut an uncleared woodland.
  if pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,origin,dest))>62:continue
  best=dist;root=pt.round();on=s
 if on.is_empty():
  for s in edges:
   var pt:=Geometry2D.get_closest_point_to_segment(dest,s[0],s[1])
   if pt.distance_to(dest)<best:best=pt.distance_to(dest);on=s;root=pt.round()
 # A generated door can face away from its nearest lane. In that case
 # use the pad planner's verified side entrance, including its safe corners.
 for trail in a.sites.approaches:
  if trail.back()!=dest or trail.front()!=origin:continue
  var blocked:=false
  for box in a.sites.buffers:
   if a.sites.crosses(box.grow(-37),[[root,dest]]):blocked=true;break
  if not blocked:break
  for i in range(1,trail.size()):edge(trail[i-1],trail[i],R.PATH)
  return
 if on.size():
  for v in [on[0],on[1]]:
   if root.distance_to(v)<28:root=v;break
  if root not in on:
   edge(root,on[1],on[2]);on[1]=root
 if root.distance_to(dest)>145:
  var mid:=bend(a,root.lerp(dest,.5),root,dest)
  for box in a.sites.buffers:
   if a.sites.crosses(box.grow(-40),[[root,mid,dest]]):
    mid=root.lerp(dest,.5).round();break
  edge(root,mid,R.PATH);edge(mid,dest,R.PATH)
 else:edge(root,dest,R.PATH)

func nearby(a,pt:Vector2)->Array:
 var found:Array=[]
 for dx in [-120,120]:
  for dy in [-120,120]:
   var cell:=Vector2i(pt+Vector2(dx,dy))/Gen.CHUNK
   if not a.valid_cell(cell) or cell in found:continue
   found.append(cell)
   if obstacles.has(cell):continue
   var pts:Array=[]
   for j in Gen.chunk(a.layout,cell):
    if j.kind in ["tree","rock","log"]:pts.append(Gen.v(j.pos))
   obstacles[cell]=pts
 var out:Array=[]
 for key in found:
  for pos in obstacles[key]:
   if pos.distance_squared_to(pt)<150*150:out.append(pos)
 return out

func bend(a,p:Vector2,u:Vector2,v:Vector2)->Vector2:
 var normal:=(v-u).normalized().orthogonal()
 var result:=p
 var least:=INF
 var block:=nearby(a,p)
 var bank:float=a.geo.stream_gap(p)
 for shift in [0.,14.,-14.,28.,-28.,42.,-42.]:
  var at:Vector2=(p+normal*shift).round()
  var price:float=absf(shift)*.19+at.distance_to(u.lerp(v,.5))*.065
  for pt in block:
   for end in [u,v]:
    price+=maxf(0.,64.-pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,end,at)))*6.
  for box in a.sites.claimed:
   if box.grow(22).has_point(at):price+=500.
  # Keep bank paths on dry ground. At actual crossings penalize travel
  # along the bank slope instead of sending the trail around the creek.
  var gap:float=a.geo.stream_gap(at)
  if bank>32:price+=maxf(0.,85.-gap)*.55
  else:
   var flow:=Vector2(a.geo.creek(at.y+24)-a.geo.creek(at.y-24),48).normalized()
   price+=absf((at-u).normalized().dot(flow)+(v-at).normalized().dot(flow))*14.
  price+=Gen.noise(a.layout.seed,a.area_id,Vector2i(at))*.035
  if price<least:least=price;result=at
 return result

func rebuild(a)->Array:
 var spurs:Array=[]
 var wood:bool=a.geo.wood
 var first:=Gen.v(a.layout.nodes[0])
 for n in a.routes.size():
  var line:Array=a.routes[n].duplicate()
  var widths:Array=a.geo.grades[n]
  var start:Vector2=line.front()
  var end:Vector2=line.back()
  if not wood:
   if start==Vector2(650,640):line[0]=Vector2(650,650)
   if end==Vector2(1510,650):line[-1]=Vector2(1500,650)
   # The mill already serves the northern end of the first farm lane.
   if start==Vector2(1500,1250) and end==first:
    spurs.append([first,start]);continue
   # Straighten onto the bridge deck over the last cleared approach.
   if end==Vector2(9216,1760):
    var k:=line.find(Vector2(8626,1760))
    if k>0:
     var prev:Vector2=line[k-1]
     var abut:Vector2=line[k]
     widths=widths.duplicate()
     for t in [.75,.5,.25]:
      var at:=prev.lerp(abut,t)
      at.y=lerpf(prev.y,abut.y,t+t*t*(1.-t))
      line.insert(k,at.round());widths.insert(k,R.HIGHWAY)
  var spur:=false
  if widths[0]==R.PATH:
   for trail in a.sites.trails:
    if trail.front()==start and trail.back()==end and start!=Vector2(2170,772):
     spur=true;break
  if spur:
   spurs.append([end,start]);continue
  for i in range(1,line.size()-1):
   if widths[i]==R.PATH and widths[i-1]==R.PATH and line[i].distance_to(line[i+1])>120:
    line[i]=bend(a,line[i],line[i-1],line[i+1])
  # The two fixed supply stacks at Watchfire predate the seeded roads.
  # Follow the south side of their footprints, clear of the relay arena.
  if wood and end==Vector2(2170,772):
   line[-2]=Vector2(2034,884)
  if wood and start==Vector2(2170,772) and end==Vector2(1510,2032):
   line[1]=Vector2(2234,969)
  for i in widths.size():edge(line[i],line[i+1],widths[i])
 # Terminate the farm road on the highway if the last few metres
 # merely stub into the mill shoulder. Keep the old site as a foot approach.
 if not wood:
  for s in edges:
   if s[0]!=first or s[2]!=R.BRANCH:continue
   for other in edges:
    if other[2]!=R.HIGHWAY:continue
    var hit=Geometry2D.segment_intersects_segment(s[0],s[1],other[0],other[1])
    if hit==null or first.distance_to(hit)>140:continue
    var tie:Vector2=hit.round()
    if tie.distance_to(other[0])<12:tie=other[0]
    elif tie.distance_to(other[1])<12:tie=other[1]
    else:edge(tie,other[1],other[2]);other[1]=tie
    s[0]=tie;break
   break
 for pair in spurs:add_spur(a,pair[0],pair[1])
 split()
 for s in edges:
  for k in 2:
   if not links.has(s[k]):links[s[k]]={}
   links[s[k]][s[1-k]]=minf(s[2],links[s[k]].get(s[1-k],INF))
 # Remove only short redundant path links with a proven alternate route.
 # Prefer retiring crossings that run almost parallel to the wagon road.
 for u in links:
  if links[u].size()<3:continue
  for v in links[u].keys():
   if links[u][v]!=R.PATH or links[u].size()<3:continue
   var queue:Array=[u]
   var dist:Dictionary={u:0.}
   for at in queue:
    for next in links[at]:
     if at==u and next==v:continue
     var length:float=dist[at]+at.distance_to(next)
     if length<minf(680.,dist.get(next,INF)):
      dist[next]=length;queue.append(next)
   if dist.has(v):
    links[u].erase(v);links[v].erase(u)
 var joins:Dictionary={}
 for u in links:joins[u]=joint(u)
 for u in links:
  for v in links[u]:
   if u>v:continue
   var line:Array=joins[u][v].duplicate()
   var tail:Array=joins[v][u].duplicate()
   tail.reverse()
   line.append_array(tail)
   var widths:Array=[]
   widths.resize(line.size()-1);widths.fill(links[u][v])
   output.append(line);grades.append(widths)
 a.geo.grades=grades
 return output

# Fit a quadratic through the dominant pair, then join every lesser arm
# at its exact midpoint. Protect gates, bridge abutments and ford works.
func joint(p:Vector2)->Dictionary:
 var arms:Dictionary=links[p]
 var result:Dictionary={}
 var best:=-INF
 var left:=p
 var right:=p
 for u in arms:
  result[u]=[p]
  for v in arms:
   if u>=v:continue
   var rank:float=-arms[u]-arms[v]-p.direction_to(u).dot(p.direction_to(v))
   if rank>best:best=rank;left=u;right=v
 if left==p or p.x>=8626 or p==Vector2(3300,1760):return result
 var l:=p.direction_to(left)
 var r:=p.direction_to(right)
 var turn:=l.dot(r)
 if turn<-.95:
  # Give side roads a tangential lead-in without displacing the spine.
  for u in arms:
   if u==left or u==right or p.distance_to(u)<112:continue
   var dir:=p.direction_to(u)
   var tangent:=l if l.dot(dir)>r.dot(dir) else r
   var reach:=minf(110.,p.distance_to(u)*.48)
   var offset:=tangent*reach*.27
   var lead:=p+dir*reach
   result[u]=[p,(p.lerp(lead,.5)+offset*.5).round(),lead.round()]
  return result
 if turn>.65:return result
 var cut:=minf(115.,minf(p.distance_to(left),p.distance_to(right))*.43)
 if cut<21:return result
 var x:=p+l*cut
 var y:=p+r*cut
 var center:=((x+2.*p+y)*.25).round()
 for u in arms:
  var points:Array=[center]
  if u==left or u==right:
   var end:=x if u==left else y
   if cut>68:points.append((end*.5625+p*.375+(y if u==left else x)*.0625).round())
   points.append(end.round())
  elif p.distance_to(u)>120:
   points.append((center.lerp(u,.38)+(p-center)*.45).round())
  result[u]=points
 return result
