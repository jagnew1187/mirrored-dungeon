extends "res://scripts/area.gd"
## Cooperative preparation: hidden geometry, disabled collisions, no actors.
var jobs: Array[Dictionary]=[]
var bodies: Array[StaticBody2D]=[]
var cursor:=0
var grid_cell:=0
var prepared:=false
var prep_samples: Array[float]=[]
const ArtPlacements=preload("res://scripts/art01_placements.gd")
const ArtRegistry=preload("res://scripts/art01_registry.gd")

func _ready() -> void:
	game=get_parent();actors=Node2D.new();actors.y_sort_enabled=true;add_child(actors)
	for i in range(4): tiles.append(load("res://assets/tile_%d.png"%i))
	if area_id=="road":
		build_road();build_woodland_detail() # Original seeded geometry before new routes.
		routes.append([Vector2(650,640),Vector2(560,440),Vector2(650,80)])
		routes.append([Vector2(1510,80),Vector2(1510,650)])
		point("we03-main","Pilgrim's Wood ↑",Vector2(650,32),"exit","","we03_wood")
		point("we03-return","Sealed return trail",Vector2(1510,32),"landmark","The woodland relay opens this old trail.")
	else: build_wood()
	if area_id=="road":
		for x in [650,1510]: routes.append([Vector2(x,80),Vector2(x,0)])
	else:
		for x in [650,1510]: routes.append([Vector2(x,1880),Vector2(x,bounds.y)])
	# The return branch used to come in diagonally across uncleared trees.
	for job in jobs.duplicate():
		if job.kind not in ["tree","rock","shrub","log"]: continue
		if not wayposts.any(func(post):return post.gate.pos.distance_to(job.pos)<235): continue
		jobs.erase(job)
		if job.solid: solids.erase(Rect2(job.pos-Vector2(job.size.x/2,job.size.y),job.size))
	if area_id=="we03_wood" and not has_method("stream_step"):
		for i in jobs.size():
			if jobs[i].kind!="tree" or i%3:continue
			var side: Vector2=jobs[i].pos+Vector2(-51 if i%2 else 51,30)
			if not Rect2(Vector2(45,45),bounds-Vector2(90,90)).has_point(side):continue
			if road_distance(side)>140 and clear(side,16) and not points.any(func(pt):return pt.pos.distance_to(side)<185):decoration("tree",side)
	jobs.append_array(ArtPlacements.records(area_id,bounds))
	build_ground()
	grid.region=Rect2i(0,0,int(bounds.x/24),int(bounds.y/24));grid.cell_size=Vector2(24,24);grid.offset=Vector2(12,12)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update()
	visible=false;process_mode=Node.PROCESS_MODE_DISABLED

func prop(kind: String,p: Vector2,footprint: Vector2,label:="",color:=Color("52655d")) -> void:
	if kind in ["house","watch"] and not label.is_empty():
		locations.append({"id":kind+str(p),"name":label,"pos":p,"kind":"place"})
	jobs.append({"kind":kind,"pos":p,"size":footprint,"label":label,"color":color,"solid":true})
	solids.append(Rect2(p-Vector2(footprint.x/2,footprint.y),footprint))

func decoration(kind: String,p: Vector2) -> void:
	jobs.append({"kind":kind,"pos":p,"size":Vector2(32,12),"label":"","color":Color("52655d"),"solid":false})

func prepare_step(budget_usec:=2000) -> void:
	if prepared: return
	var start:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-start<budget_usec:
		if cursor<jobs.size():
			var j: Dictionary=jobs[cursor];cursor+=1
			var item:=ArtRegistry.make(j);actors.add_child(item)
			if j.solid:
				var body:=StaticBody2D.new();body.position=j.pos-Vector2(0,j.size.y/2);body.collision_layer=0;body.collision_mask=0
				var collision:=CollisionShape2D.new();var box:=RectangleShape2D.new();box.size=j.size;collision.shape=box;body.add_child(collision);add_child(body);bodies.append(body)
		elif grid_cell<grid.region.size.x*grid.region.size.y:
			var cell:=Vector2i(grid_cell%grid.region.size.x,grid_cell/grid.region.size.x);grid_cell+=1
			if not clear(Vector2(cell)*24+Vector2(12,12)): grid.set_point_solid(cell)
		else:
			prepared=true;break
	prep_samples.append((Time.get_ticks_usec()-start)/1000.0)

func activate() -> void:
	assert(prepared)
	visible=true;process_mode=Node.PROCESS_MODE_INHERIT
	for body in bodies: body.collision_layer=1

func park() -> void:
	visible=false;process_mode=Node.PROCESS_MODE_DISABLED
	for body in bodies: body.collision_layer=0
	for child in actors.get_children():
		if child is CharacterBody2D: actors.remove_child(child);child.queue_free()
	for child in get_children():
		if child is Camera2D: remove_child(child);child.queue_free()

func build_wood() -> void:
	bounds=Vector2(3072,2112);spawn=Vector2(650,1936)
	routes=[[Vector2(650,2032),Vector2(650,1750),Vector2(1050,1600),Vector2(860,1142),Vector2(1500,1142),Vector2(1850,900),Vector2(2170,772)], [Vector2(860,1142),Vector2(420,862),Vector2(850,600),Vector2(1600,600),Vector2(2170,772)], [Vector2(2170,772),Vector2(2480,1300),Vector2(2100,1720),Vector2(1510,2032)]]
	prop("cross",Vector2(860,1080),Vector2(24,24),"Pilgrim's Shrine")
	prop("watch",Vector2(2260,470),Vector2(180,90),"Ruined Watchfire Outpost")
	jobs.back().road_exception="authored Watchfire garrison"
	prop("crate",Vector2(1970,840),Vector2(48,28));prop("crate",Vector2(2310,950),Vector2(48,28))
	prop("chest",Vector2(420,815),Vector2(45,24),"Hidden pilgrim cache")
	var random:=RandomNumberGenerator.new();random.seed=303031
	for i in range(180):
		var p:=Vector2(random.randf_range(60,3012),random.randf_range(180,1950))
		if road_distance(p)>145 and p.distance_to(Vector2(2170,772))>440 and p.distance_to(Vector2(900,1500))>180 and p.distance_to(Vector2(2600,1450))>180: prop("tree",p,Vector2(24,22))
	for i in range(120):
		var p:=Vector2(random.randf_range(60,3012),random.randf_range(180,1950))
		if road_distance(p)>110 and clear(p,45): decoration(["shrub","rock","log"][i%3],p)
	point("we03-main","Old Mill Road ↓",Vector2(650,bounds.y-32),"exit","","road")
	point("we03-return","Sealed return trail",Vector2(1510,bounds.y-32),"landmark","Recover the relay rubbing to open this trail.")
	point("we03-shrine","Pilgrim's Shrine",Vector2(860,1142),"we03","A scratched inscription names a missing pilgrim. Follow the old signal trail northeast to the relay. The western cache trail offers a quieter flank.")
	point("we03-cache","Hidden pilgrim cache",Vector2(420,862),"we03","A pilgrim left supplies under the roots. The western path circles north of the relay.")
	point("we03-outpost","Watchfire relay inscription",Vector2(2170,772),"we03","The relay's guardian watches the inscription. Defeat it, then take a rubbing back to Pilgrim's Cross.")
