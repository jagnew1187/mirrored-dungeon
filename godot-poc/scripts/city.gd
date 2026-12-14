extends Node2D
# Streets are also the minimap centerlines. Widths are paving half-widths.
const STREETS=[
 [0,1250,2112,1250,103],[42,750,2060,750,78],[1000,180,1000,1250,76],
 [42,360,2060,360,52],[410,360,410,750,41],[1730,360,1730,1250,42],
 [42,360,42,750,32],[2060,360,2060,1250,34],[855,750,855,1250,39],
 [1290,750,1290,1250,42],[855,1096,1290,1096,35],[1730,1150,2060,1150,30],
 [520,1250,520,1430,36],[520,1430,1600,1430,32],[1600,1430,1600,1250,36],[64,987,64,1250,36]]
const SQUARE=Rect2(812,518,496,640)
static func build(zone):
 zone.bounds=Vector2(2112,1536)
 zone.spawn=Vector2(190,1200)
 for s in STREETS: zone.routes.append([Vector2(s[0],s[1]),Vector2(s[2],s[3])])
 var pavement=load("res://scripts/city.gd").new()
 pavement.z_index=-5
 zone.add_child(pavement)
 pavement.populate(zone)

# Nearest connected cell, with stable tie breaking. Keep valid subcell precision.
static func recover(zone,p:Vector2) -> Vector2:
 if zone.clear(p,16) and not zone.route(p,zone.spawn).is_empty(): return p
 p=p.clamp(Vector2.ZERO,zone.bounds)
 var best:Vector2=zone.spawn
 var distance:=best.distance_squared_to(p)
 # Search from the blocked cell outward so distant saves don't trigger repeated long routes.
 var center:=Vector2i(p/24)
 for ring in range(maxi(zone.grid.region.size.x,zone.grid.region.size.y)+1):
  if ring>1 and (ring-1)*24>sqrt(distance): break
  for row in range(center.y-ring,center.y+ring+1):
   for col in range(center.x-ring,center.x+ring+1):
    if maxi(absi(row-center.y),absi(col-center.x))!=ring: continue
    var v:=Vector2(col*24+12,row*24+12)
    if v.distance_squared_to(p)<distance and zone.clear(v,16) and not zone.route(zone.spawn,v).is_empty():
     best=v
     distance=v.distance_squared_to(p)
 return best
# Facade, pivot, foundation dimensions, signed doorway offset and name.
const LOTS=[
 ["cottage",177,271,190,95,0,"Thatcher's Row"],
 ["townhouse",435,283,202,121,-42,""],
 ["cottage",683,277,192,98,0,""],
 ["house",1200,300,300,150,-78,"North residences"],
 ["cottage",1530,270,186,94,0,""],
 ["townhouse",1832,279,206,120,-42,"Linen Court"],
 ["inn",217,609,237,135,2,"The Brass Bell"],
 ["house",630,620,300,180,-70,"Anja's bakery"],
 ["house",1430,620,350,200,-47,"Oren's smithy"],
 ["workshop",1880,616,218,126,44,"Wheelwright"],
 ["checkpoint",350,1120,230,100,-39,"Occupation checkpoint"],
 ["house",660,1050,260,130,-40,"Ration house"],
 ["house",1520,1110,330,160,-78,"Town residences"],
 ["shed",1882,1041,182,110,17,"Cart store"],
 ["shop",116,957,199,121,-62,"Salt merchant"]]
# Small set dressing uses no bodies. The last two fields specify solid footprints.
const GOODS=[
 ["flowers",244,288],["timber",334,281],["flowers",510,299],
 ["laundry",867,269,96,12],["fence",861,188,84,15],["flowers",1307,302],
 ["timber",1610,287],["laundry",1975,284,99,15],["bench",1686,310,78,18],
 ["lamp",315,327],["lamp",932,307],["lamp",1410,311],
 ["trough",132,644,80,23],["barrel",316,632,43,22],["lamp",351,668],
 ["flowers",488,638],["crate",736,641,52,25],["lamp",797,671],
 ["produce",892,621,110,37],["stall",1132,608,103,35],["fish",1180,663,88,24],
 ["well",1101,918,83,39],["bench",919,977,78,16],["notice",928,892,61,15],
 ["wagon",1194,1032,108,34],["lamp",1245,852],["lamp",929,1020],
 ["tools",1541,658,76,23],["timber",1626,629,62,18],["brazier",1280,649,48,21],
 ["wagon",1837,680,110,34],["timber",1980,631],["lamp",1674,666],
 ["ledger",245,1160,80,24],["standard",187,1132],["standard",458,1134],
 ["supply_crate",482,1083,53,28],["notice",502,1152,62,17],["lamp",144,1170],
 ["crate",749,1080,62,28],["barrel",696,1080,42,20],["lamp",793,1151],
 ["flowers",1616,1125],["fence",1650,1053,80,18],["lamp",1330,1151],
 ["timber",1809,1069,59,24],["trough",1972,1081,79,22],
 ["standard",1945,1175],["barricade",1932,1398,112,36],["lamp",1917,1382],
 ["standard",180,1426],["barricade",298,1420,119,31],
 ["supply_crate",388,1424,54,26],["lamp",437,1417],
 ["fence",683,1388,85,14],["flowers",684,1400],["fence",771,1388,85,14],
 ["bench",931,1384,78,17],["lamp",998,1398],["laundry",1244,1385,97,15],
 ["fence",1429,1385,84,13],["flowers",1430,1397],["lamp",1513,1382]]
var fronts:Array[Node2D]=[]
func populate(zone):
 for x in [36,265,552,792,949,1388,1650,1765,2032]:
  zone.prop("tree",Vector2(x,127+posmod(x,31)),Vector2(44,25))
 for x in [57,394,608,851,1156,1549,1802,2065]:
  zone.prop("shrub",Vector2(x,1520),Vector2(44,20))

 for lot in LOTS:
  var kind:String=lot[0]
  if kind not in ["house","checkpoint"]: kind="city_"+kind
  zone.prop(kind,Vector2(lot[1],lot[2]),Vector2(lot[3],lot[4]),lot[6])
  var facade=zone.actors.get_child(-1)
  fronts.append(facade)
  facade.set_meta("facade",true)
  if lot[1] in [683,1832]: facade.modulate=Color(.79,.89,.97)
  facade.origin.x=facade.visual_size.x*.5
  facade.queue_redraw()
 for y in [1110,1450]: zone.prop("palisade",Vector2(190,y),Vector2(65,110))
 for g in GOODS:
  var kind:String=g[0] if g[0] in ["barrel","crate","supply_crate","brazier","barricade"] else "city_"+g[0]
  var pos:=Vector2(g[1],g[2])
  if g.size()==5: zone.prop(kind,pos,Vector2(g[3],g[4]))
  else: zone.decoration(kind,pos)
 for hint in [["market","Market Square",1048,852,"The well serves both sides of town."],["west","Bannerfall West Gate",238,1238,"Papers ready for inspection."],["allotment","Wash Lane",1212,1430,"Linen dries behind the garden wall."]]:
  zone.locations.append({"id":hint[0],"name":hint[1],"pos":Vector2(hint[2],hint[3]),"detail":hint[4],"kind":"place"})
 queue_redraw()

func _draw():
 # A common oblique projection for plinths, cast shadows and threshold stones.
 for index in LOTS.size():
  var lot=LOTS[index]
  var front=fronts[index]
  var foot:=Vector2(lot[1],lot[2])
  var door:=foot+Vector2(lot[5],-12 if lot[0] in ["house","checkpoint"] else -3)
  var depth:int=clampi((310 if foot.y<=300 else 675 if foot.y<720 else 1150)-lot[2]+12,27,114)
  var paving:Texture2D=load("res://assets/tile_2.png")
  draw_texture_rect(paving,Rect2(door-Vector2(43,0),Vector2(86,depth)),true,Color(.78,.75,.68,.76))
  # Project the roof and chimney silhouette onto the street, keeping its base pinned.
  draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-.24,-.115),foot))
  draw_texture(front.art,-front.origin,Color(.035,.025,.06,.42))
  draw_set_transform_matrix(Transform2D.IDENTITY)
  for n in [2,1,0]:
   var step:=Rect2(door+Vector2(-33-n*3,n*7-4),Vector2(66+n*6,10))
   draw_rect(step,Color("342c27"))
   draw_texture_rect_region(paving,step.grow(-1),Rect2(n*6,n*9,51,6),Color(1.14,1.05,.97))
   draw_line(step.position,step.position+Vector2(step.size.x,0),Color("978265"),1)
 for x in [362,662,1112,1450,1760]:
  for y in [814,1338]:
   draw_rect(Rect2(x,y,47,12),Color("887961"))
   draw_rect(Rect2(x+2,y+2,43,8),Color("251f1e"))
   for i in 7: draw_rect(Rect2(x+4+i*6,y+2,2,8),Color("645c4a"))
 for g in GOODS:
  var pos:=Vector2(g[1],g[2])
  if ResourceLoader.exists("res://assets/city/"+g[0]+".png"):
   var tex:Texture2D=load("res://assets/city/"+g[0]+".png")
   draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-.24,-.115),pos))
   draw_texture(tex,Vector2(-tex.get_width()*.5,-tex.get_height()),Color(.035,.025,.06,.41))
   draw_set_transform_matrix(Transform2D.IDENTITY)
  if g[0]=="lamp":
   for i in range(6,0,-1): draw_circle(pos+Vector2(-12,-15),i*10,Color(1,.64,.16,.026))
  if g[0]=="flowers":
   draw_rect(Rect2(pos-Vector2(37,17),Vector2(74,20)),Color("37271a"))
