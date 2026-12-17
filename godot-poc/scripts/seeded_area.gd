extends "res://scripts/we03_area.gd"
const Gen=preload("res://scripts/world_generator_v1.gd")
var outlaw_posts: Dictionary={}
var layout: Dictionary
var geo:Variant
var sites:=preload("res://scripts/world_sites.gd").new()
var chunks: Dictionary={}
var queue: Array[Vector2i]=[]
var buckets: Dictionary={}
var authored: Array=[]
var desired: Array[Vector2i]=[]
var active_chunk:=Vector2i(-99,-99)
var pinned:=false
var chunk_metrics: Array[Dictionary]=[]
var peak_chunks:=0

func _ready() -> void:
	game=get_parent();actors=Node2D.new();actors.y_sort_enabled=true;add_child(actors)
	for i in range(4): tiles.append(load("res://assets/tile_%d.png"%i))
	layout=game.campaign.data.world.regions[area_id]
	# Build only essential authored props; seeded vegetation replaces fixed random trees.
	if area_id=="road": build_road()
	else: build_wood()
	authored=jobs.filter(func(j):return j.kind not in ["tree","shrub","rock","log"])
	jobs.clear();solids.clear();routes.clear()
	bounds=Gen.v(layout.size)
	# The inherited scenery pass starts with fixed bounds. Only now is the true perimeter known.
	for marker in wayposts:
		var gate:Dictionary=marker.gate
		if area_id=="road" and gate.id=="bannerfall": gate.pos.x=bounds.x-32
		if area_id=="we03_wood": gate.pos.y=bounds.y-32
		marker.setup(area_id,gate)
	authored.append_array(ArtPlacements.records(area_id,bounds,layout))
	sites.plan(layout,authored)
	authored.append_array(sites.buildings)
	authored.append_array(ArtPlacements.dress(sites,bounds))
	routes=sites.lanes+sites.trails
	if area_id=="road":
		point("we03-main","Pilgrim's Wood ↑",Vector2(650,32),"exit","","we03_wood")
		point("we03-return","Sealed return trail",Vector2(1510,32),"landmark","Recover the relay rubbing to open this trail.")
	else:
		# The previous cache's prop moves with its quest objective.
		authored=authored.filter(func(j):return j.kind!="chest")
		for p in points:
			if p.id=="we03-cache":
				p.pos=Gen.v(layout.quest_cache);p.text="Pilgrim supplies rest beside this secondary trail. The cache is marked on your map once discovered."
			if p.id=="we03-shrine":
				var cache_landmark: Dictionary=layout.pois.filter(func(poi):return poi.pos==layout.quest_cache)[0]
				var direction: Vector2=Gen.v(layout.quest_cache)-p.pos
				var bearing: String=("south" if direction.y>0 else "north")+("east" if direction.x>0 else "west")
				p.text="The inscription points to the Watchfire relay northeast of this shrine. An optional pilgrim cache lies %s, beside the %s on a secondary trail."%[bearing,cache_landmark.name.to_lower()]
	if area_id=="road":
		var future:=preload("res://scripts/road_network.gd").SOUTH.duplicate()
		future.from=Vector2(3300,1760);future.edge=Vector2(3300,bounds.y)
		set_meta("future_connection",future)
		point("south_works","Southbank works",Vector2(3300,1832),"landmark","Southbank ferry road · grading halted. The bridge is unfinished.")
	for poi in layout.pois:
		if area_id=="we03_wood" and poi.pos==layout.quest_cache: continue
		point(poi.id,poi.name,Gen.v(poi.pos),"procedural","An old refuge beside a lesser-used trail. Search for supplies.")
	if preload("res://scripts/borderlands.gd").enabled():
		geo=preload("res://scripts/borderlands.gd").new()
		routes=geo.plan(self)
		geo.drainage(self)
		geo.original=routes
		geo.revised=preload("res://scripts/junctions.gd").enabled()
		if geo.revised:routes=preload("res://scripts/junctions.gd").new().rebuild(self)
	grid.region=Rect2i(0,0,int(bounds.x/24),int(bounds.y/24));grid.cell_size=Vector2(24,24);grid.offset=Vector2(12,12)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update();grid.fill_solid_region(grid.region,true)
	visible=false;process_mode=Node.PROCESS_MODE_DISABLED
	request_near(spawn)

func valid_cell(cell: Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<int(bounds.x)/Gen.CHUNK.x and cell.y<int(bounds.y)/Gen.CHUNK.y

func request_near(p: Vector2) -> void:
	var center:=Vector2i(p)/Gen.CHUNK
	if center==active_chunk: return
	active_chunk=center;desired.clear()
	for y in range(-1,2):
		for x in range(-1,2):
			var cell:=center+Vector2i(x,y)
			if not valid_cell(cell): continue
			desired.append(cell)
			if not chunks.has(cell) and not cell in queue: queue.append(cell)
	queue.sort_custom(func(a,b):return Vector2(a-center).length_squared()<Vector2(b-center).length_squared())
	queue.assign(queue.filter(func(cell):return cell in desired))

func register_rect(rect: Rect2) -> void:
	solids.append(rect)
	var first:=Vector2i((rect.position-Vector2(32,32))/128);var last:=Vector2i((rect.end+Vector2(32,32))/128)
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key:=Vector2i(x,y)
			if not buckets.has(key): buckets[key]=[]
			buckets[key].append(rect)

func geometry_clear(p: Vector2,radius: float) -> bool:
	return (geo==null or not geo.blocked(p,radius)) and land_clear(p,radius)

func land_clear(p:Vector2,radius:float)->bool:
	if p.x<radius or p.y<radius or p.x>bounds.x-radius or p.y>bounds.y-radius: return false
	for rect in buckets.get(Vector2i(p/128),[]):
		if rect.grow(radius).has_point(p): return false
	return true

func clear(p: Vector2,radius:=13.0) -> bool:
	var cell:=Vector2i(p)/Gen.CHUNK
	if not chunks.has(cell) or not chunks[cell].ready: return false
	return geometry_clear(p,radius)

func begin_chunk(cell: Vector2i) -> void:
	var start:=Time.get_ticks_usec();var records: Array=[]
	for record in Gen.chunk(layout,cell):
		if record.has("name"): continue # replaced once, under the same stable id
		var position_on_map:=Gen.v(record.pos)
		if not sites.clear_for_detail(position_on_map): continue
		if points.any(func(pt):return (pt.kind=="exit" or pt.id=="we03-return") and pt.pos.distance_to(position_on_map)<185): continue
		records.append({"id":record.id,"kind":record.kind,"pos":Gen.v(record.pos),"size":Gen.v(record.size),"solid":record.solid,"label":record.get("name",""),"color":Color("52655d")})
	records.append_array(preload("res://scripts/habitats.gd").thicket(layout,cell,sites,records))
	for record in authored:
		if Vector2i(record.pos)/Gen.CHUNK==cell: records.append(record)
	var root:=Node2D.new();root.y_sort_enabled=true;actors.add_child(root)
	var rectangles: Array=[]
	for j in records:
		if j.solid:
			var rect:=Rect2(j.pos-Vector2(j.size.x/2,j.size.y),j.size);rectangles.append(rect);register_rect(rect)
	chunks[cell]={"root":root,"records":records,"rects":rectangles,"bodies":[],"cursor":0,"nav":0,"ready":false,"born":start,"generation_ms":(Time.get_ticks_usec()-start)/1000.0,"props_us":0,"nav_us":0}
	if has_meta("future_connection") and cell==Vector2i(2,1):
		var barrier:=preload("res://scripts/road_works.gd").new()
		barrier.position=Vector2(3300,1854);root.add_child(barrier)
	if geo!=null and area_id=="road" and cell.x==5:
		var spots:=preload("res://scripts/herbalism.gd").new()
		spots.game=game
		chunks[cell].plants=spots.layout_plants(self,cell,layout.seed,records)
		geo.cross_section(self,cell,chunks[cell])
	make_ground(cell,root)
	peak_chunks=maxi(peak_chunks,chunks.size())

func make_ground(cell: Vector2i,root: Node2D) -> void:
	var origin:=Vector2(cell*Gen.CHUNK);var ground:=ColorRect.new();ground.position=origin;ground.size=Vector2(Gen.CHUNK);ground.z_index=-10;ground.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new();mat.shader=load("res://scripts/seeded_ground.gdshader")
	preload("res://scripts/terrain03c.gd").apply(mat,area_id)
	if geo!=null:geo.bind_ground(mat,cell)
	mat.set_shader_parameter("map_size",Vector2(Gen.CHUNK));mat.set_shader_parameter("world_offset",origin);mat.set_shader_parameter("world_tint",float(layout.tint)/100)
	mat.set_shader_parameter("floor_variant",game.floor_variant)
	for i in range(4): mat.set_shader_parameter("tile%d"%i,tiles[i])
	var segments:=PackedVector4Array();var region:=Rect2(origin-Vector2(130,130),Vector2(Gen.CHUNK)+Vector2(260,260))
	var widths:=PackedFloat32Array()
	for index in routes.size():
		var road:Array=routes[index]
		for i in range(1,road.size()):
			var p: Vector2=road[i-1];var q: Vector2=road[i]
			if region.intersects(Rect2(p.min(q)-Vector2.ONE,p.max(q)-p.min(q)+Vector2(2,2))) and p!=q:
				segments.append(Vector4(p.x,p.y,q.x,q.y))
				widths.append(preload("res://scripts/road_network.gd").width(self,index,i))
	if has_meta("future_connection") and cell==Vector2i(2,1):
		segments.append(Vector4(3300,1760,3300,1854));widths.append(1.55)
	var capacity:=112 if geo!=null and geo.revised else 64
	assert(segments.size()<=capacity,"Chunk road shader capacity exceeded")
	widths.resize(capacity)
	if capacity==112:
		# Pack four grades per uniform vector for WebGL on mobile devices.
		var packed:=PackedVector4Array()
		for j in range(0,capacity,4):
			packed.append(Vector4(widths[j],widths[j+1],widths[j+2],widths[j+3]))
		mat.set_shader_parameter("grades",packed)
	else:
		mat.set_shader_parameter("widths",widths)
	mat.set_shader_parameter("count",segments.size())
	while segments.size()<capacity: segments.append(Vector4.ZERO)
	mat.set_shader_parameter("segments",segments);ground.material=mat;root.add_child(ground)
	ground_material=mat # Existing diagnostic controls retain their contract.

func prepare_step(budget_usec:=2000) -> void:
	var start:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-start<budget_usec and not queue.is_empty():
		var cell: Vector2i=queue[0]
		if not chunks.has(cell): begin_chunk(cell)
		var c: Dictionary=chunks[cell]
		if c.cursor<c.records.size():
			var before:=Time.get_ticks_usec();var j: Dictionary=c.records[c.cursor];c.cursor+=1
			var item:=ArtRegistry.make(j)
			if geo!=null:geo.place(item,j)
			c.root.add_child(item)
			if j.solid:
				var body:=StaticBody2D.new();body.position=j.pos-Vector2(0,j.size.y/2);body.collision_layer=1 if visible else 0;body.collision_mask=0
				var collider:=CollisionShape2D.new();var shape:=RectangleShape2D.new();shape.size=j.size;collider.shape=shape;body.add_child(collider);c.root.add_child(body);c.bodies.append(body)
			c.props_us+=Time.get_ticks_usec()-before
		elif c.nav<64*44:
			var before:=Time.get_ticks_usec();var local:=Vector2i(c.nav%64,c.nav/64);c.nav+=1;var id:=cell*Vector2i(64,44)+local
			grid.set_point_solid(id,not geometry_clear(Vector2(id)*24+Vector2(12,12),13));c.nav_us+=Time.get_ticks_usec()-before
		else:
			c.ready=true;queue.pop_front()
			chunk_metrics.append({"cell":[cell.x,cell.y],"generation_ms":c.generation_ms,"props_ms":c.props_us/1000.0,"navigation_ms":c.nav_us/1000.0,"elapsed_ms":(Time.get_ticks_usec()-c.born)/1000.0})
			if chunk_metrics.size()>256: chunk_metrics.pop_front()
	prepared=desired.all(func(cell):return chunks.has(cell) and chunks[cell].ready)
	prep_samples.append((Time.get_ticks_usec()-start)/1000.0)
	if prep_samples.size()>2048: prep_samples.pop_front()

func stream_step(p: Vector2,combat: bool) -> void:
	pinned=combat
	if not combat: request_near(p)
	if not queue.is_empty(): prepare_step()
	if prepared and not combat:
		var changed:=false
		for cell in chunks.keys():
			if cell in desired: continue
			chunks[cell].root.queue_free();chunks.erase(cell);grid.fill_solid_region(Rect2i(cell*Vector2i(64,44),Vector2i(64,44)),true);changed=true
		if changed:
			solids.clear();buckets.clear()
			for c in chunks.values():
				for rect in c.rects: register_rect(rect)

func ensure_position(p: Vector2) -> void:
	request_near(p)
	while not desired.all(func(cell):return chunks.has(cell) and chunks[cell].ready): prepare_step()

func activate() -> void:
	visible=true;process_mode=Node.PROCESS_MODE_INHERIT
	update_floor()
	for c in chunks.values():
		for body in c.bodies: body.collision_layer=1

func park() -> void:
	visible=false;process_mode=Node.PROCESS_MODE_DISABLED
	for c in chunks.values():
		for body in c.bodies: body.collision_layer=0
	for child in actors.get_children():
		if child is CharacterBody2D: actors.remove_child(child);child.queue_free()
	for child in get_children():
		if child is Camera2D: remove_child(child);child.queue_free()

func update_floor() -> void:
	for c in chunks.values():
		for child in c.root.get_children():
			if child is ColorRect: child.material.set_shader_parameter("floor_variant",game.floor_variant)
