extends Node2D
# A floor is an area instance, with padding for the normal camera limits.
const ORIGIN=Vector2(600,480)
static var plans:Dictionary={}
static func catalog() -> Dictionary:
 if plans.is_empty(): plans=JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json"))
 return plans
static func outdoor(plan:Dictionary)->Vector2:
 return Vector2(plan.outside[0],plan.outside[1])
static func doors(zone):
 for key in catalog():
  var entry=plans[key]
  if entry.floor==0: zone.point("enter_"+key,entry.name,outdoor(entry),"enter","",key)

var zone:Node
var plan:Dictionary
var size:Vector2
var fire:Array[Vector2]=[]
var host:CharacterBody2D
var station:Dictionary
var stops:Array[Vector2]=[]
var path:PackedVector2Array
var wait_time:=3.0
var destination:=1
var rest_y:=0.0
var residents:Array=[]
var tall:Array[Sprite2D]=[]
const DEPTH={"bed":84,"table":47,"chair":25,"cabinet":30,"books":28,"hearth":40,"oven":52,"forge":49,"anvil":32,"counter":40,"bread":30,"sacks":41,"stairs":78,"bench":41,"wagon":47,"ledger":35,"seat":20}
const LABELS={"oven":"Bread oven","forge":"Coal forge","books":"Bookshelf","bed":"Bedside","hearth":"Hearth","bench":"Work bench","laundry":"Dye rack","wagon":"Mill cart","sacks":"Grain stores","cabinet":"Cupboard"}
func setup(owner_area):
 zone=owner_area
 plan=catalog()[zone.area_id]
 size=Vector2(plan.size[0],plan.size[1])
 position=ORIGIN
 z_index=-5
 zone.set_meta("map",Rect2(position,size))
 zone.set_meta("caption",plan.short)
 # Four continuous wall colliders, with open floor at the exit.
 for wall in [Rect2(-24,-24,size.x+48,24),Rect2(-24,size.y,size.x+48,24),Rect2(-24,0,24,size.y),Rect2(size.x,0,24,size.y)]:
  wall.position+=position
  zone.solids.append(wall)
 for part in plan.walls:
  var depth:=Vector2(20,part[3]) if part[0]=="v" else Vector2(part[3],20)
  zone.solids.append(Rect2(position+Vector2(part[1],part[2]),depth))
 var lower:String="room_"+plan.building
 if plan.floor==0:
  zone.spawn=position+Vector2(plan.door,size.y-84)
  zone.point("leave_"+lower,plan.name,position+Vector2(plan.door,size.y-36),"leave","","bannerfall")
 else:
  zone.spawn=landing()
 if plan.stairs:
  zone.point("steps_"+zone.area_id,plan.name,landing(),"down" if plan.floor else "up","",lower if plan.floor else lower+".upper")
 var first:=true
 for item in plan.items:
  var key:String=item[0]
  var at:=Vector2(item[1],item[2])
  if key in ["oven","hearth","forge"]: fire.append(at)
  if key=="arms":
   zone.solids.append(Rect2(position+at-Vector2(35,24),Vector2(70,24)))
  elif key in ["crate","barrel","supply_crate"]:
   zone.prop(key,position+at,Vector2(52,27))
  else:
   var folder:="rooms/" if key in DEPTH and key not in ["wagon","ledger","seat"] else "city/"
   var name_id:String="bench" if key=="seat" else key
   var tex:Texture2D=load("res://assets/"+folder+name_id+".png")
   place(tex,at,int(DEPTH.get(key,22)))
  if first:
   first=false
   zone.point("inspect_"+zone.area_id,LABELS.get(key,key.capitalize()),position+at+Vector2(0,26),"inspect",plan.note)
 if plan.story!="":
  var id:String=plan.story
  var text:String=zone.get_script().STORY[id]
  zone.point(id,id.capitalize(),position+Vector2(size.x*.5,155),"host",text)
  station=zone.points.back()
  host=CharacterBody2D.new()
  host.set_script(load("res://scripts/actor.gd"))
  host.kind=id
  host.position=station.pos
  zone.actors.add_child(host)

 queue_redraw()

func landing()->Vector2:
 return position+Vector2(size.x-84,149)
func place(tex:Texture2D,at:Vector2,depth:int):
 var sprite:=Sprite2D.new()
 sprite.texture=tex
 sprite.position=position+at
 sprite.offset=Vector2(0,-tex.get_height()*.5+2)
 sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 zone.actors.add_child(sprite)
 if tex.get_height()-depth>34:tall.append(sprite)
 var width:float=tex.get_width()*.86
 zone.solids.append(Rect2(sprite.position-Vector2(width/2,depth),Vector2(width,depth)))
func nearest(local:Vector2)->Vector2:
 var goal:=position+local
 var best:Vector2=zone.spawn
 var distance:=INF
 for row in range(int(size.y/24)):
  for col in range(int(size.x/24)):
   var v:=position+Vector2(col*24+12,row*24+12)
   if v.distance_squared_to(goal)<distance and zone.clear(v,16):
    distance=v.distance_squared_to(goal)
    best=v
 return best

func ready_paths():
 if host:
  var work:Dictionary={"anja":[Vector2(141,133),Vector2(394,191)],"oren":[Vector2(133,156),Vector2(444,141)],"ves":[Vector2(278,248),Vector2(413,149)]}
  for p in work[plan.story]: stops.append(nearest(p))
  var mem:Dictionary=zone.game.world_state().get("house_staff",{}) if zone.game.world_state().get("house_staff") is Dictionary else {}
  var record=mem.get(plan.story,[])
  host.position=stops[0]
  if record is Array and record.size()==3 and zone.game.valid_position(record.slice(0,2)):
   var old:=Vector2(record[0],record[1])
   if absf(old.x)<3000 and absf(old.y)<3000 and zone.clear(old,13) and not zone.route(old,zone.spawn).is_empty():
    host.position=old
    destination=1 if record[2]==1 else 0
  station.pos=host.position
  rest_y=host.sprite_rest.y
  host.reset_physics_interpolation()
 if plan.folk=="" : return
 var guest:=false
 for who in plan.folk.split("|"):
  var points:Array=[]
  var targets=[Vector2(size.x*.38,size.y*.39),Vector2(size.x*.23,size.y*.76)]
  if guest: targets=[Vector2(694,285),Vector2(747,479)]
  elif plan.building=="bell": targets=[Vector2(386,123),Vector2(484,299)]
  elif plan.building=="salt": targets=[Vector2(187,154),Vector2(358,234)]
  elif plan.building=="ration": targets=[Vector2(294,185),Vector2(475,146)]
  elif plan.building=="forge": targets=[Vector2(302,326),Vector2(553,339)]
  for target in targets:
   var v:=nearest(target)
   points.append({"name":plan.name,"pos":[v.x,v.y],"activity":"working" if who=="Wil" else "looking","duration":5})
  var role:String="guard" if who=="Brin" else "worker" if who in ["Linn","Della","Wil","Noll"] else "merchant" if who in ["Tilda","Roan","Bess","Merrit"] else "pilgrim"
  residents.append({"name":who,"stable_id":"inside:"+who,"role":"resident" if role=="pilgrim" else role,"sprite":role,"region":zone.area_id,"speed":54,"stops":points,"dialogue":"farmer" if who=="Della" else who.to_lower(),"danger":"shelter"})
  guest=true

func remember(state:Dictionary):
 if not host: return
 if not state.get("house_staff") is Dictionary: state.house_staff={}
 state.house_staff[plan.story]=[host.position.x,host.position.y,destination]
func _physics_process(delta):
 if zone.game.menu_open or not zone.game.started or not is_instance_valid(zone.game.hero): return
 for item in tall:
  var offset:Vector2=item.position-zone.game.hero.position
  var covers:bool=offset.y>0 and offset.y<item.texture.get_height()-29 and absf(offset.x)<item.texture.get_width()*.45
  item.modulate.a=move_toward(item.modulate.a,.37 if covers else 1.0,delta*6.0)
 if not host:return
 wait_time-=delta
 if wait_time>0: return
 if path.is_empty():
  path=zone.route(host.position,stops[destination])
 while not path.is_empty() and host.position.distance_to(path[0])<3: path.remove_at(0)
 if path.is_empty():
  host.sprite_rest.y=rest_y
  destination=1-destination
  wait_time=4
  return
 var v:=host.position.move_toward(path[0],delta*47)
 if zone.clear(v,12):
  host.position=v
  host.sprite.flip_h=path[0].x<host.position.x
  host.sprite_rest.y=rest_y+roundf(sin(zone.game.elapsed*15)*1.6)
 else: path.clear()
 station.pos=host.position

func _draw():
 var w:=size.x
 var h:=size.y
 var stone:bool=plan.building in ["forge","watch","cart","wheel","ration"]
 var tint:=Color("728596") if stone else Color("a17a59")
 draw_rect(Rect2(-1200,-1100,3400,2900),Color("100f14"))
 var tile:Texture2D=load("res://assets/tile_2.png" if stone else "res://assets/tile_1.png")
 draw_texture_rect(tile,Rect2(Vector2.ZERO,size),true,tint)
 if not stone:
  for row in range(0,int(h),16):
   for col in range(-144+row*3%144,int(w),144):
    var plank:=Rect2(col,row,144,16).intersection(Rect2(Vector2.ZERO,size))
    draw_rect(plank,Color(.58,.33,.16,.16+.05*posmod(col+row*7,5)))
    draw_rect(plank,Color("38201cd1"),false,1)
    draw_line(plank.position+Vector2(1,1),plank.position+Vector2(plank.size.x-1,1),Color("bd855944"))
 if not stone:
  var rug:=Rect2(w*.5-118,h*.5-42,236,115)
  draw_rect(rug,Color("311b19"))
  draw_rect(rug.grow(-3),[Color("6f3329"),Color("285154"),Color("593143")][posmod(plan.name.hash(),3)])
  for margin in [6,10,21]:draw_rect(rug.grow(-margin),Color("bb8e51"),false,1)
  for j in range(7):
   var c:=rug.position+Vector2(28+j*30,57)
   draw_polyline([c+Vector2(0,-14),c+Vector2(12,0),c+Vector2(0,14),c-Vector2(12,0),c-Vector2(0,14)],Color("c99252"),2)
 else:
  for line in range(2):
   var y:=h*.53+line*19
   draw_rect(Rect2(66,y,w-132,4),Color("28221c"))
   for x in range(68,int(w)-68,22): draw_rect(Rect2(x,y,18,2),Color("897356"))
 draw_texture_rect(preload("res://assets/tile_2.png"),Rect2(-18,-112,w+36,112),true,Color("998a80"))
 for x in range(0,int(w),144):
  draw_rect(Rect2(x,-107,12,108),Color("3d2920"))
  draw_rect(Rect2(x+2,-107,2,108),Color("805333"))
 for x in [w*.27,w*.63]:
  draw_texture(preload("res://assets/rooms/window.png"),Vector2(x-30,-99))
  for dx in [-27,4]:
   var start:=Vector2(x+dx,0)
   draw_colored_polygon([start,start+Vector2(21,0),start+Vector2(113,182),start+Vector2(68,182)],Color(.77,.86,1,.065))
 for y in [-116,-14]:
  draw_rect(Rect2(-18,y,w+36,14),Color("35211a"))
  draw_rect(Rect2(-18,y,w+36,3),Color("986342"))
 for x in [-22,w]:
  draw_rect(Rect2(x,-114,22,h+130),Color("362720"))
  draw_rect(Rect2(x+4,-112,12,h+128),Color("694331"))
 for n in 10:draw_rect(Rect2(Vector2.ZERO,size).grow(-n*4),Color(0,0,0,.04),false,4)
 for x in [36,w-36]:
  draw_rect(Rect2(x-6,-77,12,51),Color("211919"))
  draw_rect(Rect2(x-12,-55,24,9),Color("aa7032"))
  for i in range(8,0,-1):draw_circle(Vector2(x,-60),i*12,Color(1,.55,.14,.034))
  draw_colored_polygon([Vector2(x-8,-56),Vector2(x-5,-69),Vector2(x+2,-87),Vector2(x+9,-61),Vector2(x+6,-55)],Color("f98917"))
  draw_rect(Rect2(x-3,-70,6,15),Color("ffe6a1"))
 for part in plan.walls:
  var extent:=Vector2(20,part[3]) if part[0]=="v" else Vector2(part[3],20)
  var rect:=Rect2(Vector2(part[1],part[2]),extent)
  if part[0]=="h":
   draw_texture_rect(preload("res://assets/tile_2.png"),Rect2(rect.position-Vector2(0,29),Vector2(extent.x,38)),true,Color("b18b69"))
   draw_rect(Rect2(rect.position-Vector2(0,30),Vector2(extent.x,5)),Color("a47445"))
  draw_rect(rect,Color("34231b"))
  draw_rect(rect.grow(-3),Color("996540"))
  draw_rect(rect.grow(-6),Color("603823"))
 for i in range(4,zone.solids.size()):
  var r:Rect2=zone.solids[i]
  r.position-=position
  draw_rect(r.grow(3),Color("110b104d"))
  draw_rect(Rect2(r.position+Vector2(10,6),r.size),Color("10080c49"))
 if plan.building=="forge":
  var rack:=Vector2(613,78)
  for y in [-54,-18]:draw_rect(Rect2(rack+Vector2(-40,y),Vector2(80,9)),Color("8f5930"))
  for x in [-26,-9,9,26]:
   var tip:=rack+Vector2(x,-3)
   draw_rect(Rect2(tip-Vector2(5,66),Vector2(10,65)),Color("292224"))
   draw_rect(Rect2(tip-Vector2(3,59),Vector2(6,53)),Color("acb6ba"))
   draw_rect(Rect2(tip-Vector2(3,59),Vector2(2,53)),Color("ede5d0"))
   draw_rect(Rect2(tip-Vector2(10,65),Vector2(20,5)),Color("cca455"))
   draw_rect(Rect2(tip-Vector2(3,83),Vector2(6,18)),Color("583325"))
 for v in fire:
  for i in range(10,0,-1):draw_circle(v,i*14,Color(1,.47,.09,.032))
 draw_rect(Rect2(-16,h,w+32,17),Color("53331f"))
 draw_rect(Rect2(-16,h,w+32,3),Color("a57746"))
 if not plan.floor:
  var x:float=plan.door
  draw_texture_rect(preload("res://assets/tile_1.png"),Rect2(x-52,h-46,104,64),true,Color("e18c74"))
  for side in [-1,1]:
   draw_rect(Rect2(x+side*45-2,h-46,4,64),Color("ca974c"))
   draw_rect(Rect2(x+side*59-7,h-24,14,42),Color("af8054"))
  draw_texture(preload("res://assets/rooms/door.png"),Vector2(x-52,h+18))
  draw_polyline([Vector2(x-13,h-29),Vector2(x,h-18),Vector2(x+13,h-29)],Color("ffe498"),4)

