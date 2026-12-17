extends "res://scripts/tactical_game.gd"
## Two active-world sectors; seven other sectors remain blueprint data only.
const WOOD="we03_wood"
const WARDEN="we03-outpost-warden-v1"
const ROAM=[Vector2(900,1500),Vector2(1000,1480),Vector2(2600,1450)]
var neighbor: Node2D
var entering: Node2D
var restoring:=false
var changing:=false
var pending_gate: Dictionary={}
var transition_samples: Array[float]=[]
var transition_records: Array[Dictionary]=[]
var setup_samples: Array[float]=[]
var prep_history: Array[float]=[]
var cold_preparations:=0
var preparations:=0
var original_warden: Dictionary

func _ready() -> void:
	original_warden=tc_data.mirror_warden.duplicate(true)
	super._ready()

func select_class(kind: String) -> void:
	restoring=true
	super.select_class(kind)
	restoring=false;persist()

func world_state() -> Dictionary:
	if not campaign.data.get("we03",{}) is Dictionary: campaign.data.we03={}
	if not campaign.data.has("we03"): campaign.data.we03={}
	var s: Dictionary=campaign.data.we03
	s.version=1
	for key in ["discoveries","flags","populations"]:
		if not s.get(key) is Dictionary: s[key]={}
	return s

func population() -> Dictionary:
	var s:=world_state()
	if not s.populations.get(WOOD) is Dictionary: s.populations[WOOD]={}
	var p: Dictionary=s.populations[WOOD]
	if not p.get("dead") is Array: p.dead=[]
	if not p.get("live") is Dictionary: p.live={}
	p.dead=p.dead.filter(func(id):return id in ["we03-patrol-0","we03-patrol-1","we03-patrol-2"])
	p.cycle=clampi(int(p.get("cycle",0)),0,1000000) if p.get("cycle",0) is float or p.get("cycle",0) is int else 0
	p.remaining=clampf(float(p.get("remaining",60)),0,60) if str(p.get("remaining",60)).is_valid_float() else 60.0
	return p

func make_sector(id: String) -> Node2D:
	var start:=Time.get_ticks_usec()
	var node:=Node2D.new();node.set_script(preload("res://scripts/we03_area.gd"));node.area_id=id;add_child(node);preparations+=1
	setup_samples.append((Time.get_ticks_usec()-start)/1000.0)
	if setup_samples.size()>256: setup_samples.pop_front()
	return node

func create_area(id: String) -> Node2D:
	if id not in ["road",WOOD]: return super.create_area(id)
	var node: Node2D=entering if is_instance_valid(entering) else make_sector(id)
	entering=null
	if not node.prepared:
		cold_preparations+=1
		while not node.prepared: node.prepare_step()
	for point in node.points:
		if point.id=="we03-return" and world_state().flags.get("rubbing",false)==true:
			point.kind="exit";point.destination_entrance="we03-return"
	node.activate();return node

func retire_area(previous: Node2D) -> void:
	if previous.area_id in ["road",WOOD]:
		previous.park()
		if is_instance_valid(neighbor) and neighbor!=previous:
			prep_history.append_array(neighbor.prep_samples);neighbor.queue_free()
		neighbor=previous
	else: super.retire_area(previous)

func capture_population() -> void:
	if not is_instance_valid(area) or area.area_id!=WOOD: return
	var p:=population();p.live={}
	for e in enemies:
		if e.get("we03_roaming",false) and is_instance_valid(e.actor): p.live[e.id]={"hp":e.actor.health,"pos":[e.actor.position.x,e.actor.position.y]}

func enter_area(id: String,restored_health: float=-1.0,entrance: String="",lateral: float=0.0) -> void:
	var start:=Time.get_ticks_usec()
	var warm: bool=is_instance_valid(neighbor) and neighbor.area_id==id and neighbor.prepared
	if tactical.active: tactical.withdraw(false)
	if not restoring: capture_population()
	changing=true;pending_gate={}
	if is_instance_valid(neighbor) and neighbor.area_id==id:
		entering=neighbor;neighbor=null
	# Same mechanics and tuning, separate identity and arena coordinates.
	var config: Dictionary=tc_data.mirror_warden.duplicate(true)
	config.id=WARDEN if id==WOOD else original_warden.id
	config.area=WOOD if id==WOOD else "road"
	config.position=[2170,772] if id==WOOD else original_warden.position.duplicate()
	config.center=config.position.duplicate();tc_data.mirror_warden=config
	if id==WOOD and restored_health<0 and is_instance_valid(hero): restored_health=hero.health
	super.enter_area(id,restored_health,entrance,lateral)
	if id==WOOD: spawn_wood_population()
	refresh_shortcut();changing=false
	if not restoring: persist()
	if id in ["road",WOOD] and is_instance_valid(neighbor) and neighbor.area_id==id:
		prep_history.append_array(neighbor.prep_samples);neighbor.queue_free();neighbor=null
	if id in ["road",WOOD] and not is_instance_valid(neighbor): neighbor=make_sector(WOOD if id=="road" else "road")
	elif id not in ["road",WOOD] and is_instance_valid(neighbor):
		prep_history.append_array(neighbor.prep_samples);neighbor.queue_free();neighbor=null
	transition_samples.append((Time.get_ticks_usec()-start)/1000.0)
	transition_records.append({"area":id,"warm":warm,"ms":transition_samples.back()})
	if transition_records.size()>256: transition_records.pop_front()
	if transition_samples.size()>256: transition_samples.pop_front()
	if prep_history.size()>2048: prep_history=prep_history.slice(-2048)

func spawn_wood_population() -> void:
	var p:=population()
	for i in range(3):
		var id: String="we03-patrol-%d"%i
		if id in p.dead: continue
		spawn_enemy(ROAM[i],id,false,["raider","militia","archer"][i])
		var e: Dictionary=enemies.back();e.we03_roaming=true
		var saved: Variant=p.live.get(id,{})
		if saved is Dictionary:
			var pos: Variant=saved.get("pos",[])
			if valid_position(pos) and area.clear(Vector2(pos[0],pos[1])): e.actor.position=Vector2(pos[0],pos[1])
			if str(saved.get("hp",e.actor.health)).is_valid_float(): e.actor.health=clampf(float(saved.get("hp",e.actor.health)),1,e.actor.max_health)

func _physics_process(delta: float) -> void:
	if is_instance_valid(neighbor) and not neighbor.prepared: neighbor.prepare_step()
	if not pending_gate.is_empty():
		if menu_open or tactical.active or fallen: pending_gate={}
		elif is_instance_valid(neighbor) and neighbor.prepared:
			var gate:=pending_gate;pending_gate={};interact(gate)
		return
	var was_active: bool=tactical.active
	super._physics_process(delta)
	if not started or menu_open or fallen or was_active or tactical.active or area.area_id!=WOOD: return
	var p:=population()
	if p.dead.size()==3:
		p.remaining=maxf(0,p.remaining-delta)
		if p.remaining<=0 and hero.position.distance_to(ROAM[0])>950 and hero.position.distance_to(ROAM[2])>950:
			p.cycle+=1;p.dead=[];p.live={};p.remaining=60.0;spawn_wood_population();persist()
	for point in area.points:
		if point.kind=="we03" and hero.position.distance_to(point.pos)<100 and not world_state().discoveries.has(point.id):
			world_state().discoveries[point.id]=true;overlay.minimap.queue_redraw();persist()

func refresh_shortcut() -> void:
	if not is_instance_valid(area): return
	for point in area.points:
		if point.id!="we03-return": continue
		var unlocked: bool=world_state().flags.get("rubbing",false)==true
		point.kind="exit" if unlocked else "landmark"
		point.name=("Old Mill Road ↓" if area.area_id==WOOD else "Pilgrim's Wood ↑") if unlocked else "Sealed return trail"
		point.target="road" if area.area_id==WOOD else WOOD;point.destination_entrance="we03-return"
	if is_instance_valid(overlay.minimap):
		overlay.minimap.cache.erase(area.area_id);overlay.minimap.area_id="";overlay.minimap.refresh()

func interact(point: Dictionary) -> void:
	if point.kind=="exit" and str(point.id).begins_with("we03-"):
		if tactical.active: return
		if is_instance_valid(neighbor) and not neighbor.prepared:
			pending_gate=point.duplicate();release_inputs();path.clear();overlay.notify("Preparing the woodland trail…");return
	if point.id=="cross" or point.kind=="we03":
		cancel_approach();var s:=world_state();s.discoveries[point.id]=true
		var body: String=point.text
		if point.id in ["cross","we03-shrine"]:
			s.flags.accepted=true
			body+="\nWhispers at the Cross: trace the missing pilgrim's signal at the woodland relay. Take the northern path beyond the Cross."
			if point.id=="cross" and s.flags.get("rubbing",false)==true:
				campaign.award("we03-whispers-v1",30,10);s.flags.complete=true;refresh_stats()
				body="The rubbing names the lost pilgrims. Their names are remembered at the Cross. Whispers at the Cross complete: 30 XP and 10 Kingdom Marks, awarded once."
		elif point.id=="we03-cache":
			body+=campaign.discover_mark("wood")
			campaign.add_loot("we03-cache-v1","tonic",WOOD,safe_loot_position(point.pos+Vector2(35,0)))
		elif point.id=="we03-outpost" and campaign.data.claims.has(WARDEN):
			s.flags.rubbing=true;refresh_shortcut();body="You copy the pilgrims' names. The southeast trail leads back to Old Mill Road. Return the rubbing to Pilgrim's Cross."
		persist();overlay.minimap.queue_redraw();overlay.dialogue(point,body);return
	super.interact(point)

func enemy_defeated(e: Dictionary) -> void:
	if not e.get("we03_roaming",false): super.enemy_defeated(e);return
	var p:=population()
	if not e.id in p.dead: p.dead.append(e.id)
	var reward: String="we03:wood:%d:%s"%[p.cycle,e.id]
	if campaign.award(reward,6,3): campaign.add_loot(reward,"tonic",WOOD,safe_loot_position(e.actor.position));overlay.notify("+6 XP · +3 Kingdom Marks")
	if engaged_target==e.actor or target==e.actor: stop_auto_attack()
	e.actor.collision_layer=0;e.actor.collision_mask=0;e.actor.begin_death();enemies.erase(e)
	refresh_stats();persist()

func persist() -> void:
	if changing or restoring: return
	if not tactical.active and is_instance_valid(hero) and is_instance_valid(area):
		if area.has_meta("map"):
			area.room.remember(world_state())
			world_state().discoveries[area.area_id]=true
		capture_population();world_state().location={"area":area.area_id,"pos":[hero.position.x,hero.position.y]}
	super.persist()

func valid_position(value: Variant) -> bool:
	return value is Array and value.size()==2 and (value[0] is float or value[0] is int) and (value[1] is float or value[1] is int) and is_finite(float(value[0])) and is_finite(float(value[1]))

func continue_campaign(id: String) -> void:
	if tactical.active: tactical.withdraw(false)
	# A failed slot load must not overwrite the currently open campaign.
	if not campaign.load_slot(id): overlay.text(campaign.error,16,Color("efa38c"));return
	restoring=true
	super.continue_campaign(id)
	var location: Variant=world_state().get("location",{})
	if not fallen and location is Dictionary and str(location.get("area","")).begins_with("room_"):
		var key:String=str(location.area)
		var plans:=preload("res://scripts/rooms.gd").catalog()
		if plans.has(key):
			enter_area(key,hero.health)
			if valid_position(location.get("pos")):
				var local:=Vector2(location.pos[0],location.pos[1])
				if area.clear(local,12) and not area.route(local,area.spawn).is_empty(): hero.position=local
			hero.face(Vector2.UP)
		else:
			if area.area_id!="bannerfall": enter_area("bannerfall",hero.health)
			var base_key:String=key.get_slice(".",0)
			hero.position=preload("res://scripts/rooms.gd").outdoor(plans[base_key]) if plans.has(base_key) else area.spawn
		camera.position=hero.position
		area.reset_physics_interpolation()
		camera.force_update_scroll()
	elif not fallen and location is Dictionary and location.get("area","") in ["road",WOOD,"bannerfall","vigil"] and valid_position(location.get("pos")):
		if area.area_id!=location.area: enter_area(location.area,hero.health)
		var p:=Vector2(location.pos[0],location.pos[1])
		if not Rect2(Vector2.ZERO,area.bounds).has_point(p): p=area.spawn
		if location.area=="bannerfall": p=preload("res://scripts/city.gd").recover(area,p)
		if area.has_method("ensure_position"): area.ensure_position(p)
		if area.get("geo")!=null:p=area.geo.recover(area,p)
		if not area.clear(p,12):
			# Old saves may occupy the edge of a newly registered shelter.
			var nearby:=Transitions.placements(area,p,Vector2.DOWN,1)
			if not nearby.is_empty(): p=nearby[0]
		if area.clear(p,12): hero.position=p;hero.reset_physics_interpolation();camera.position=p;camera.reset_physics_interpolation()
	restoring=false;persist()

func objective() -> String:
	var s:=world_state()
	if s.flags.get("accepted",false)==true and not s.flags.get("complete",false)==true:
		return "Whispers · Return rubbing to Pilgrim's Cross" if s.flags.get("rubbing",false)==true else "Whispers · Find the woodland relay inscription"
	return super.objective()

func prototype_visit() -> void:
	if started: return
	select_class("knight");started=true;overlay.close();enter_area("road")
	hero.position=Vector2(650,640);hero.reset_physics_interpolation();camera.position=hero.position;camera.reset_physics_interpolation();persist()
