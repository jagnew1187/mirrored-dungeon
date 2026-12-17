extends RefCounted
const Gear=preload("res://scripts/items.gd")
const Seed=preload("res://scripts/world_seed.gd")
const Gen=preload("res://scripts/world_generator_v1.gd")
const RECIPES={
 "poultice":["redleaf","marshroot"],
 "small_red":["redleaf","sunblossom"],
 "small_blue":["silvermint","wildflower"]
}
const TABLE=Vector2(430,548)
const Details=preload("res://scripts/ground_details.gd")
var game:Node
var plants:Dictionary={}
var loaded:Dictionary={}
var wait:=0.0
var pending:Dictionary={}
var remaining:=0.0
var next_craft:=0
var samples:=0
var micros:=0
var peak:=0
var search_origin:=Vector2.INF
var close_plants:Array=[]
var textures:Dictionary={}

func detach()->void:
 for node in plants.values():
  if is_instance_valid(node.sprite):node.sprite.queue_free()
 search_origin=Vector2.INF;close_plants.clear()
 plants.clear();loaded.clear();pending={};wait=0

func attach()->void:
 var a=game.area
 if a.area_id=="vigil":
  a.point("vigil-herbs","Herb table",TABLE,"remedies","Prepare remedies at the mortar.")
  var mortar:=Sprite2D.new()
  mortar.texture=load("res://assets/flora/mortar.png");mortar.position=Vector2(391,513)
  mortar.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;a.actors.add_child(mortar)
 if a.area_id in ["vigil","bannerfall"] and not a.actors.has_node("GroundDetails"):
  Details.new().dress(a,a.actors,Vector2i.ZERO,[],[])
 elif a.area_id in ["road","we03_wood"]:
  if a.has_method("stream_step"):refresh()
  else:scatter(Vector2i.ZERO,a.actors,"legacy",a.jobs)

func plant(key:String,item:String,at:Vector2,parent:Node)->void:
 var id:String="herb:v1:"+game.area.area_id+":"+key
 if game.campaign.data.claims.has(id) or plants.has(id) or not game.area.clear(at,13):return
 var spr:=Sprite2D.new()
 var seed:String=game.campaign.data.get("world",{}).get("seed","fixed")
 var variant:=Seed.word(seed,game.area.area_id,"flora-art",id)%3
 var key_art:=item+"_patch"+("" if variant==0 else str(variant))
 if not textures.has(key_art):textures[key_art]=load("res://assets/flora/"+key_art+".png")
 spr.texture=textures[key_art];spr.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 spr.position=at;spr.offset=Vector2(0,-9);parent.add_child(spr)
 search_origin=Vector2.INF
 plants[id]={"id":id,"item":item,"pos":at,"kind":"herb","name":Gear.ITEMS[item].name,"sprite":spr}

func scatter(cell:Vector2i,parent:Node,seed:String,records:Array)->void:
 var a=game.area
 var choices:Array=a.chunks[cell].get("plants",[]) if a.get("geo")!=null else []
 if choices.is_empty():choices=layout_plants(a,cell,seed,records)
 var used:Array=[]
 for choice in choices:
  used.append(choice.pos)
  plant(choice.key,choice.item,choice.pos,parent)
 if not parent.has_node("GroundDetails"):
  Details.new().dress(a,parent,cell,records,used)
  if a.get("geo")!=null:a.geo.stand(a,cell,records,used,parent)

func layout_plants(a,cell:Vector2i,seed:String,records:Array)->Array:
 var choices:Array=[]
 var forest:bool=a.area_id=="we03_wood"
 var stream=Seed.stream(seed,a.area_id,"herbs",str(cell))
 var origin:=Vector2(cell*Gen.CHUNK)
 var size:Vector2=a.bounds if seed=="legacy" else Vector2(Gen.CHUNK)
 var shade:Array=records.filter(func(j):return j.kind in ["tree","log","shrub"])
 var kinds:Array=["redleaf","silvermint","marshroot","bittercap","wildflower","sunblossom"]
 if forest:kinds.append_array(["bittercap","silvermint","marshroot","redleaf"])
 # Keep v1 candidate order and scoring intact for existing worlds.
 var enhanced:bool=game.campaign.data.get("world",{}).get("flora_layout",1)==2
 var used:Array=[]
 var timber:Array=shade.filter(func(j):return j.kind in ["log","tree"])
 var damp:=origin+size*Vector2(.32+.36*float(Seed.word(seed,a.area_id,"hollow",str(cell))%101)/100,.76)
 for i in kinds.size():
  var kind:String=kinds[i]
  var best:=Vector2.INF
  var score:=-INF
  for trial in 16:
   var at:=origin+Vector2(stream.between(65,int(size.x)-65),stream.between(90,int(size.y)-65))
   if not shade.is_empty() and kind in ["silvermint","bittercap","redleaf"]:
    var cover:Dictionary=shade[stream.between(0,shade.size()-1)]
    at=(cover.pos+Vector2.from_angle(trial*2.4)*(34+trial*2)).round()
   if enhanced and kind=="bittercap" and not timber.is_empty():
    var wood:Dictionary=timber[trial%timber.size()]
    at=(wood.pos+Vector2.from_angle(trial*2.4)*(38+trial)).round()
   if enhanced and kind=="marshroot" and trial<9:
    at=(damp+Vector2.from_angle(trial*2.4)*(46+trial*15)).round()
   if not Rect2(origin+Vector2(45,45),size-Vector2(90,90)).has_point(at) or not (a.land_clear(at,16) if a.get("geo")!=null else a.clear(at,16)):continue
   if used.any(func(other):return at.distance_to(other)<115):continue
   if a.points.any(func(pt):return not pt.get("life01",false) and at.distance_to(pt.pos)<130):continue
   var gap:float=a.geo.old_distance(at) if a.get("geo")!=null else a.road_distance(at)
   if gap<126:continue
   var rank:float=-absf(gap-(142 if kind in ["wildflower","redleaf"] else 235))*.16
   if kind=="marshroot":rank+=(at.y-origin.y)/size.y*90
   if kind in ["sunblossom","wildflower"] and shade.any(func(j):return j.pos.distance_to(at)<80):rank-=80
   if kind=="bittercap" and shade.any(func(j):return j.kind=="log" and j.pos.distance_to(at)<90):rank+=90
   if enhanced:
    if kind=="marshroot":rank-=at.distance_to(damp)*.16
    if kind=="silvermint" and shade.any(func(j):return j.kind=="tree" and at.distance_to(j.pos)<95):rank+=56
    if kind=="redleaf" and shade.any(func(j):return j.kind=="shrub" and at.distance_to(j.pos)<77):rank+=32
    if kind=="wildflower" and used.any(func(other):return at.distance_to(other)<230):rank+=26
   if rank>score:score=rank;best=at
  if best.is_finite():
   used.append(best)
   choices.append({"key":"%d:%d:%d"%[cell.x,cell.y,i],"item":kind,"pos":best})
 return choices

func refresh()->void:
 var a=game.area
 for cell in loaded.keys():
  if not a.chunks.has(cell) or loaded[cell]!=a.chunks[cell].root:
   loaded.erase(cell)
   for id in plants.keys():
    if Vector2i(plants[id].pos)/Gen.CHUNK==cell:plants.erase(id)
 for cell in a.desired:
  if loaded.has(cell) or not a.chunks.has(cell) or not a.chunks[cell].ready:continue
  var chunk:Dictionary=a.chunks[cell]
  loaded[cell]=chunk.root
  scatter(cell,chunk.root,a.layout.seed,chunk.records)
  break # one new chunk per budget slice

func nearby()->Dictionary:
 var best:Dictionary={}
 var radius:=78.0
 if game.hero.position.distance_squared_to(search_origin)>=1024:
  search_origin=game.hero.position
  close_plants=plants.values().filter(func(x):return search_origin.distance_squared_to(x.pos)<16384)
 for node in close_plants:
  if not plants.has(node.id):continue
  var gap:float=game.hero.position.distance_to(node.pos)
  if gap<radius and is_instance_valid(node.sprite) and game.area.line_clear(game.hero.position,node.pos):
   radius=gap;best=node
 return best

func gather(node:Dictionary)->void:
 if not pending.is_empty() or game.menu_open or game.fallen or game.tactical.active:return
 if not plants.has(node.id) or nearby().get("id")!=node.id:return
 game.cancel_approach();pending=plants[node.id];remaining=.26

func tick(dt:float)->void:
 if not game.started or game.menu_open or game.fallen or game.tactical.active:
  pending={};return
 var start:=Time.get_ticks_usec()
 wait-=dt
 if wait<=0 and game.area.has_method("stream_step"):
  wait=.24;refresh()
 if not pending.is_empty():
  remaining-=dt
  if remaining<=0:
   var node:=pending;pending={}
   if nearby().get("id")==node.id:harvest(node)
 samples+=1;micros+=Time.get_ticks_usec()-start;peak=maxi(peak,plants.size())

func harvest(node:Dictionary)->void:
 var m=game.campaign
 if not plants.has(node.id) or m.data.claims.has(node.id):return
 var bag:Array=m.data.inventory.duplicate(true)
 if not Gear.add(bag,node.item,Gear.CAPACITY):
  game.overlay.notify("Backpack full. The plant is still here.");return
 if commit(bag,node.id):
  plants.erase(node.id);node.sprite.queue_free()
  game.overlay.notify("Gathered "+node.name)

func commit(bag:Array,claim:="")->bool:
 var m=game.campaign
 if game.changing or game.restoring or not Gear.valid_bag(bag,Gear.CAPACITY):return false
 var old:Array=m.data.inventory
 m.data.inventory=bag
 if claim!="":m.data.claims[claim]=true
 game.persist()
 if not m.error.is_empty():
  m.data.inventory=old
  if claim!="":m.data.claims.erase(claim)
  return false
 m.revision+=1
 return true

func count(id:String)->int:
 var n:=0
 for slot in game.campaign.data.inventory:
  if slot.id==id:n+=int(slot.count)
 return n

func menu(note:="")->void:
 var ui=game.overlay
 ui.clear("herbalism")
 ui.title_header("Herb table","Vigil Camp  ·  Each recipe makes one remedy.")
 if note!="":ui.text(note,16)
 var version:int=game.campaign.revision
 for result in RECIPES:
  var item:Dictionary=Gear.ITEMS[result]
  ui.text(item.name+"  ·  +%d %s"%[item.restore,item.resource.to_upper()],18,ui.Palette.GOLD)
  var parts:PackedStringArray=[]
  var missing:PackedStringArray=[]
  for key in RECIPES[result]:
   var qty:=count(key)
   parts.append("%s  %d/1"%[Gear.ITEMS[key].name,qty])
   if not qty:missing.append(Gear.ITEMS[key].name)
  ui.text("    ".join(parts),16)
  var msg:String="Craft "+item.name if missing.is_empty() else "Need "+", ".join(missing)
  ui.option(msg,craft.bind(result,version),not missing.is_empty())
 ui.footer_button("Back",ui.close)

func craft(result:String,version:int)->void:
 var m=game.campaign
 if not game.menu_open or game.overlay.page_id!="herbalism" or game.area.area_id!="vigil" or game.hero.position.distance_to(TABLE)>90:return
 if not RECIPES.has(result) or version!=m.revision or Time.get_ticks_msec()<next_craft:return
 var bag:Array=m.data.inventory.duplicate(true)
 for key in RECIPES[result]:
  var index:=bag.find_custom(func(slot):return slot.id==key and slot.count>0)
  if index<0 or not Gear.remove(bag,index):menu("Missing "+Gear.ITEMS[key].name);return
 if not Gear.add(bag,result,Gear.CAPACITY):menu("Make room in your backpack. Ingredients kept.");return
 next_craft=Time.get_ticks_msec()+350
 if commit(bag):menu("Prepared "+Gear.ITEMS[result].name)
 else:menu("Save failed. Ingredients kept.")

