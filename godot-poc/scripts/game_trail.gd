extends Node2D
# A faint trail within a feeding pocket. Never makes a new navigation link.
var marks: Array=[]
var den:=false
func lay(area,home: Vector2,roll: int) -> void:
 position=home;z_index=-3
 var rng:=RandomNumberGenerator.new()
 rng.seed=roll
 den=roll%3==0
 var near:=home
 var best:=INF
 for road in area.routes:
  for i in range(1,road.size()):
   var p:=Geometry2D.get_closest_point_to_segment(home,road[i-1],road[i])
   if p.distance_to(home)<best:near=p;best=p.distance_to(home)
 var dir:=home.direction_to(near)
 for i in mini(16,int((best-60)/14)):
  var p:=(dir*(i*14)+dir.orthogonal()*(sin(i*.45)*9+3*(i%2))).round()
  if not area.clear(home+p,9):break
  marks.append(p)
  for j in 9:marks.append(p+Vector2(rng.randi_range(-12,12),rng.randi_range(-9,9)))
func _draw() -> void:
 for i in marks.size():
  var p: Vector2=marks[i]
  if i%10==0:
   draw_rect(Rect2(p,Vector2(4,3)),Color("251a13aa"))
   for j in 3:draw_rect(Rect2(p+Vector2(-1+j*2,-2),Vector2.ONE),Color("241710ce"))
  else:draw_rect(Rect2(p,Vector2(i%5+2,2)),Color("af905634"))
 if den:
  draw_rect(Rect2(-12,-9,23,11),Color("2c2019"))
  for i in 6:draw_rect(Rect2(-10+i*4,-8,2,8-i%3),Color("5d4026"))
  for i in 4:draw_rect(Rect2(-10+i,-12+i,20-i*2,6-i),[Color("352416"),Color("926033"),Color("bf884c"),Color("704329")][i])
  for i in 9:draw_rect(Rect2(-13+i*3,-i%4,4,2),Color("636629"))
