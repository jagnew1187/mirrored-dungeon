extends RefCounted
const Catalog=preload("res://scripts/life01_catalog.gd")
const Memory=preload("res://scripts/life01_memory.gd")
const Roads=preload("res://scripts/life01_routes.gd")
var game: Node
var area: Node
var slot:=""
var data: Dictionary={}
var people: Dictionary={}
var active: Dictionary={}
var dialogue_id:=""
var approach_id:=""
var coarse_clock:=0.0
var ambient: Dictionary={}
var metrics: Dictionary={"path_requests":0,"path_usec":0,"movement_usec":0,"schedule_usec":0,"activation_usec":0,"danger_checks":0,"activations":0,"peak_active":0,"social_events":0,"ticks":0}
var lines: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/life01_dialogue.json"))
func attach(next: Node) -> void:
	area=next;slot=game.campaign.slot;active.clear();people.clear();dialogue_id="";approach_id="";ambient={}
	data=Memory.normalize(game.campaign.data.get("life01",{}));game.campaign.data.life01=data
	var indoor:bool=area.area_id.begins_with("room_")
	var specs:Array=area.room.residents if indoor else Catalog.definitions(game.campaign.data,area.area_id=="bannerfall")
	for spec in specs:
		var id: String=spec.stable_id;var state:=Memory.npc(data.npcs.get(id),spec);data.npcs[id]=state
		# An earlier route ended inside the Mill Enforcer's territory.
		if id=="life01:nell" and (state.pos[0]>1630 or state.pos[1]>820):
			state.pos=spec.stops[0].pos.duplicate();state.stop=0;state.wait=3
		if indoor:
			var saved:=Memory.position(state.pos,area.spawn)
			if not area.clear(saved,12) or area.route(saved,area.spawn).is_empty():
				state.pos=spec.stops[state.stop].pos.duplicate()
		if area.area_id=="bannerfall" and spec.region=="bannerfall":
			var valid:=preload("res://scripts/city.gd").recover(area,Memory.position(state.pos,area.spawn))
			state.pos=[valid.x,valid.y]
		people[id]={"spec":spec,"state":state,"coarse":PackedVector2Array(),"activity":spec.stops[state.stop].activity if state.wait>0 else "traveling","danger_until":0.0,"danger_goal":Vector2.ZERO,"social_until":0.0}
	refresh_population()
func detach() -> void:
	capture()
	if is_instance_valid(area): area.points.assign(area.points.filter(func(p):return not p.get("life01",false)))
	for actor in active.values():
		if is_instance_valid(actor): actor.queue_free()
	active.clear();people.clear();area=null;dialogue_id="";approach_id=""
func capture() -> void:
	if game.campaign.slot!=slot or data.is_empty(): return
	for id in active:
		if is_instance_valid(active[id]) and people.has(id):
			var p: Vector2=active[id].position;people[id].state.pos=[p.x,p.y]
	game.campaign.data.life01=data
func pos(person: Dictionary) -> Vector2: return Memory.position(person.state.pos,Vector2.ZERO)
func paused() -> bool: return not game.started or game.menu_open or game.fallen or game.tactical.active
func held(id: String) -> bool:
	return (id==dialogue_id and game.menu_open) or (id==approach_id and not game.pending.is_empty() and game.pending.get("id","")==id)
func region_roads(region: String) -> Array:
	if is_instance_valid(area) and area.area_id==region: return area.routes
	var world: Dictionary=game.campaign.data.get("world",{})
	if world.get("version")==1 and world.regions.has(region):
		var graph:Dictionary=world.regions[region]
		return graph.roads+preload("res://scripts/world_sites.gd").extensions(graph)
	# Offscreen legacy routes are reconstructed when their authored area becomes active.
	return []
func stop_position(person: Dictionary) -> Vector2: return Roads.v(person.spec.stops[person.state.stop].pos)
func safe_position(wanted: Vector2) -> Vector2:
	for ring in range(0,7):
		for i in range(1 if ring==0 else 12):
			var p:=wanted+Vector2.from_angle(i*TAU/12)*float(ring*16)
			var cell:=Vector2i(p/24)
			if area.clear(p,14) and area.grid.is_in_boundsv(cell) and not area.grid.is_point_solid(cell): return p
	return Vector2.INF
func in_view(p: Vector2,padding:=160.0) -> bool:
	var screen: Vector2=game.get_viewport().get_canvas_transform()*p
	return Rect2(Vector2.ZERO,game.get_viewport_rect().size).grow(padding).has_point(screen)
func refresh_population() -> void:
	if not is_instance_valid(area): return
	var start:=Time.get_ticks_usec()
	for id in people:
		var person: Dictionary=people[id]
		if person.spec.region!=area.area_id: continue
		if active.has(id):
			var actor: Node=active[id]
			if not is_instance_valid(actor): active.erase(id);continue
			if actor.position.distance_to(game.hero.position)>1400 and not in_view(actor.position,280) and not held(id):
				person.state.pos=[actor.position.x,actor.position.y];person.coarse.clear();actor.queue_free();active.erase(id)
			continue
		if pos(person).distance_to(game.hero.position)>1100 and not in_view(pos(person),240): continue
		var p:=safe_position(pos(person))
		if not p.is_finite(): continue # Never load a chunk on behalf of a civilian.
		var actor:=CharacterBody2D.new();actor.set_script(load("res://scripts/life01_actor.gd"));actor.profile=person.spec.sprite;actor.position=p
		area.actors.add_child(actor);actor.reset_physics_interpolation();active[id]=actor;person.state.pos=[p.x,p.y]
		metrics.activations+=1
	metrics.peak_active=maxi(metrics.peak_active,active.size());metrics.activation_usec+=Time.get_ticks_usec()-start
	sync_points()
func sync_points() -> void:
	area.points.assign(area.points.filter(func(p):return not p.get("life01",false)))
	for id in active:
		if not is_instance_valid(active[id]): continue
		var person: Dictionary=people[id]
		area.points.append({"id":id,"kind":"civilian","life01":true,"pos":active[id].position,"name":person.spec.name,"text":"","target":""})
func tick(delta: float) -> void:
	if not is_instance_valid(area) or people.is_empty(): return
	for actor in active.values():
		if is_instance_valid(actor): actor.paused=paused()
	if paused(): return
	if not dialogue_id.is_empty(): dialogue_id=""
	if game.pending.is_empty(): approach_id=""
	data.clock+=delta;coarse_clock+=delta;metrics.ticks+=1
	var start:=Time.get_ticks_usec()
	for id in active:
		var actor: Node=active[id];var person: Dictionary=people[id]
		actor.activity=person.activity;actor.paused=held(id) or person.social_until>data.clock
		actor.advance(delta,area,float(person.spec.speed)*(1.25 if person.activity=="fleeing" else 1.0))
		person.state.pos=[actor.position.x,actor.position.y]
	metrics.animation_usec=preload("res://scripts/life01_actor.gd").animation_usec
	metrics.movement_usec+=Time.get_ticks_usec()-start
	if coarse_clock<.25: return
	var step:=coarse_clock;coarse_clock=0;start=Time.get_ticks_usec()
	refresh_population()
	var navigation_budget:=1 # At most four fine AStar calls / second across the population.
	for id in people:
		var person: Dictionary=people[id]
		if held(id) or (person.spec.region=="bannerfall" and area.area_id!="bannerfall"): continue
		if active.has(id):
			react_to_danger(id)
			if person.social_until>data.clock:
				if person.danger_until<=data.clock: continue
				person.social_until=0;ambient.clear()
			if person.danger_until>data.clock:
				if person.spec.danger=="alert" and not person.get("yielding",false): person.activity="alert";active[id].fine_path.clear();continue
				person.activity="fleeing"
				if navigation_budget>0 and active[id].fine_path.is_empty() and data.clock>=active[id].navigation_due and pos(person).distance_to(person.danger_goal)>20: plan(id,person.danger_goal);navigation_budget-=1
				continue
			elif person.activity in ["fleeing","alert"]:
				person.yielding=false;person.state.stop=0;person.state.wait=0;person.coarse.clear();active[id].fine_path.clear()
		advance_schedule(id,step,not active.has(id))
		if active.has(id) and person.state.wait<=0 and navigation_budget>0 and active[id].fine_path.is_empty() and data.clock>=active[id].navigation_due:
			var goal:=travel_goal(person)
			plan(id,goal);navigation_budget-=1
	ambient_encounter();sync_points();metrics.schedule_usec+=Time.get_ticks_usec()-start
func advance_schedule(id: String,delta: float,distant: bool) -> void:
	var person: Dictionary=people[id];var state: Dictionary=person.state
	if state.wait>0:
		person.activity=person.spec.stops[state.stop].activity;state.wait=maxf(0,state.wait-delta)
		if state.wait==0:
			state.stop=(state.stop+1)%person.spec.stops.size();person.coarse.clear()
		return
	person.activity="returning" if state.stop==0 else "traveling"
	var goal:=stop_position(person)
	if pos(person).distance_to(goal)<35:
		state.wait=float(person.spec.stops[state.stop].duration);state.visits+=1;person.coarse.clear()
		if active.has(id): active[id].fine_path.clear()
		return
	if not distant: return
	if person.spec.region=="bannerfall":
		if person.coarse.is_empty(): person.coarse=area.route(pos(person),goal)
		while person.coarse.size()>1 and pos(person).distance_to(person.coarse[0])<5: person.coarse.remove_at(0)
		if not person.coarse.is_empty():
			var v:=pos(person).move_toward(person.coarse[0],float(person.spec.speed)*delta)
			if area.clear(v,11): state.pos=[v.x,v.y]
		return
	var next:=travel_goal(person)
	if distant:
		# Compact approximation along the same road itinerary; no physics/navigation actors.
		var p:=pos(person).move_toward(next,float(person.spec.speed)*delta);state.pos=[p.x,p.y]
func travel_goal(person: Dictionary) -> Vector2:
	if person.spec.region=="bannerfall" or area.has_meta("map"): return stop_position(person)
	if person.coarse.is_empty():
		person.coarse=Roads.route(region_roads(person.spec.region),pos(person),stop_position(person))
		if person.coarse.is_empty(): person.coarse=PackedVector2Array([stop_position(person)])
	while person.coarse.size()>1 and pos(person).distance_to(person.coarse[0])<24: person.coarse.remove_at(0)
	return person.coarse[0]
func plan(id: String,goal: Vector2) -> void:
	var actor: Node=active[id];actor.navigation_due=data.clock+1.0
	var wanted: Vector2=goal if area.area_id=="bannerfall" or area.has_meta("map") else actor.position.move_toward(goal,180)
	var safe:=safe_position(wanted)
	if not safe.is_finite(): return
	var start:=Time.get_ticks_usec();actor.fine_path=area.route(actor.position,safe)
	metrics.path_requests+=1;metrics.path_usec+=Time.get_ticks_usec()-start
	# Avoidance is nonblocking: actors use static-world collision only and can pass.
func guard_response(person: Dictionary,actor: Node,enemy: Dictionary,gap: float) -> void:
	if person.spec.sprite!="guard":return
	if enemy.role=="enforcer":
		person.yielding=true
		return
	if not enemy.get("wild",false) or enemy.role not in ["wolf","rat"] or not enemy.hostile:return
	if gap>96 or data.clock<person.get("next_defense",0.0):return
	if not person.spec.stops.any(func(stop):return actor.position.distance_to(Roads.v(stop.pos))<245):return
	if game.target==enemy.actor or game.engaged_target==enemy.actor or enemy.actor.health<enemy.actor.max_health:return
	if not area.line_clear(actor.position,enemy.actor.position):return
	# A defensive check only. Never deal a lethal blow or enter the reward pipeline.
	person.next_defense=data.clock+5.0
	actor.face(actor.position.direction_to(enemy.actor.position))
	enemy.actor.show_hit(actor.position)
	enemy.stagger=.35;enemy.aware=false;enemy.state="return";enemy.cool=4.0
	enemy.goal=game.fauna.destination(enemy,actor.position.direction_to(enemy.actor.position))
	enemy.repel_until=data.clock+1.4

func witness(enemy: Dictionary) -> void:
	if enemy.role not in ["wolf","enforcer"]:return
	if enemy.role=="enforcer" and enemy.id!=game.ELITE:return
	for id in active:
		var person: Dictionary=people[id]
		if person.spec.sprite!="guard" or active[id].position.distance_to(enemy.actor.position)>385:continue
		person.report=enemy.role;person.until=data.clock+90.0

func watch_line(id: String) -> String:
	var person: Dictionary=people[id]
	if person.spec.sprite!="guard" or person.danger_until>data.clock:return ""
	var event: String=person.get("report","") if person.get("until",0)>data.clock else ""
	if event.is_empty() and id=="life01:nell" and game.campaign.data.claims.has(game.ELITE):event="enforcer"
	if event.is_empty():return ""
	var claim: String="watch03:"+id+":"+event
	if game.campaign.data.claims.has(claim):return ""
	game.campaign.data.claims[claim]=true
	if event=="wolf":return "That wolf had the carters turning back. Thank you."
	if id=="life01:lyra":return "I was tending the fire when the shouting started. That's all I saw."
	return "Word from the mill travels fast. Officially, I've nothing to report."

func react_to_danger(id: String) -> void:
	var person: Dictionary=people[id];var actor: Node=active[id]
	var nearest: Node2D;var distance:=170.0;var incident: Dictionary={}
	for enemy in game.enemies:
		metrics.danger_checks+=1
		if not is_instance_valid(enemy.actor) or enemy.actor.dying: continue
		var gap: float=actor.position.distance_to(enemy.actor.position)
		var threatening: bool=enemy.actor.moving or enemy.actor.attacking or enemy.get("state","") in ["chase","attack","windup"] or gap<55
		if enemy.role=="enforcer" and person.spec.sprite=="guard":threatening=true
		if threatening and gap<distance: distance=gap;nearest=enemy.actor;incident=enemy
	if nearest==null: return
	guard_response(person,actor,incident,distance)
	if person.danger_until<=data.clock or actor.position.distance_to(person.danger_goal)<20:
		var away: Vector2=nearest.position.direction_to(actor.position)
		if away==Vector2.ZERO: away=Vector2.LEFT
		var home:=Roads.v(person.spec.stops[0].pos)
		var wanted: Vector2=home if home.distance_to(nearest.position)>distance+80 and home.distance_to(actor.position)<350 else actor.position+away*180
		var safe:=safe_position(wanted)
		person.danger_goal=safe if safe.is_finite() else actor.position;actor.fine_path.clear()
	person.danger_until=data.clock+4.0;person.activity="alert" if person.spec.danger=="alert" else "fleeing"
func ambient_encounter() -> void:
	var city:bool=area.area_id=="bannerfall"
	var event:="square" if city else "crossroads"
	var first:="life01:tilda" if city else "life01:tomas"
	var second:="life01:ida" if city else "life01:eren"
	if not active.has(first) or not active.has(second) or held(first) or held(second): return
	if people[first].danger_until>data.clock or people[second].danger_until>data.clock: return
	var previous: Dictionary=data.encounters.get(event,{}) if data.encounters.get(event,{}) is Dictionary else {}
	if data.clock-Memory.number(previous.get("last"),-200,-200,1000000000)<120: return
	if active[first].position.distance_to(active[second].position)>85: return
	for id in [first,second]: people[id].social_until=data.clock+7;people[id].activity="talking";active[id].fine_path.clear()
	active[first].face(active[second].position-active[first].position);active[second].face(active[first].position-active[second].position)
	data.encounters[event]={"last":data.clock,"count":int(Memory.number(previous.get("count"),0,0,100000))+1}
	var exchange: String=event+"_marks" if int(data.encounters[event].count)%2==0 else event
	if int(data.encounters[event].count)%3==0: exchange=event+"_false"
	ambient={"until":data.clock+7,"id":first,"text":str(lines[exchange][0])+"\n"+str(lines[exchange][1])};metrics.social_events+=1
	game.persist()
func talk(id: String) -> void:
	if not people.has(id) or not active.has(id): return
	var person: Dictionary=people[id];dialogue_id=id;approach_id="";active[id].fine_path.clear();person.state.met=true
	var text: String=lines[person.spec.dialogue].base
	if person.danger_until>data.clock: text=lines.danger
	elif game.campaign.data.get("quest","")=="done" and lines[person.spec.dialogue].has("cleared"): text=lines[person.spec.dialogue].cleared
	elif game.campaign.data.get("we03",{}).get("flags",{}).get("rubbing",false) and lines[person.spec.dialogue].has("rubbing"): text=lines[person.spec.dialogue].rubbing
	var rumor: String=lines[person.spec.dialogue].rumor.replace("{destination}",str(person.spec.stops[1].name))
	if game.campaign.false_count()>0 and lines[person.spec.dialogue].has("counterfeit"):
		rumor=lines[person.spec.dialogue].counterfeit
	var note:=watch_line(id)
	if not note.is_empty():text+="\n"+note
	data.rumors[id]=true
	game.cancel_approach();game.stop_auto_attack();game.target=null;capture();game.persist()
	game.overlay.dialogue({"id":id,"name":person.spec.name+" · "+person.spec.role.capitalize(),"kind":"civilian","pos":active[id].position},text+"\n\n"+rumor)
func snapshot() -> Array:
	var result: Array=[]
	for id in people:
		var p: Dictionary=people[id]
		result.append({"id":id,"name":p.spec.name,"role":p.spec.role,"region":p.spec.region,"pos":p.state.pos,"stop":p.state.stop,"activity":p.activity,"visits":p.state.visits,"active":active.has(id),"goal":p.spec.stops[p.state.stop].pos,"met":p.state.met})
	return result
