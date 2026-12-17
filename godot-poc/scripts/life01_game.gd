extends "res://scripts/seeded_game.gd"
var herbs=preload("res://scripts/herbalism.gd").new()
var fauna=preload("res://scripts/fauna.gd").new()
var civilians=preload("res://scripts/life01_population.gd").new()
func _ready() -> void:
	herbs.game=self;fauna.game=self; civilians.game=self;super._ready()
func enter_area(id: String,restored_health: float=-1.0,entrance: String="",lateral: float=0.0) -> void:
	herbs.detach();fauna.detach()
	civilians.detach();super.enter_area(id,restored_health,entrance,lateral);civilians.attach(area)
	fauna.attach();herbs.attach()
func select_class(kind: String) -> void:
	civilians.detach();super.select_class(kind)
func continue_campaign(id: String) -> void:
	civilians.detach();super.continue_campaign(id)
	if not is_instance_valid(civilians.area): civilians.attach(area)
func persist() -> void:
	civilians.capture();super.persist()
func pick_enemy(screen: Vector2,padding: float=0) -> Node2D:
	var normal:=super.pick_enemy(screen,padding)
	if normal!=null:return normal
	for e in fauna.alive.values():
		if not e.defensive or e.hostile:continue
		var at: Vector2=get_viewport().get_canvas_transform()*(e.actor.position-Vector2(0,e.actor.profile.size))
		if screen.distance_to(at)<e.actor.radius*camera.zoom.x+padding+9:return e.actor
	return null
func request_attack() -> void:
	if not menu_open and not fallen and not tactical.active and is_instance_valid(target):
		for e in fauna.alive.values():
			if e.actor==target and e.defensive and not enemies.has(e):
				enemies.append(e)
				break
	super.request_attack()
func valid_combat_target(actor) -> bool:
	# Reject unrelated actors before the inherited combat contract reads health.
	if is_instance_valid(actor) and actor==target and fauna.alive.values().any(func(e):return e.defensive and e.actor==actor):return super.valid_combat_target(actor)
	if not is_instance_valid(actor) or not enemies.any(func(e):return e.actor==actor): return false
	return super.valid_combat_target(actor)
func _physics_process(delta: float) -> void:
	super._physics_process(delta);fauna.tick(delta);civilians.tick(delta);herbs.tick(delta)

func damage_enemy(e: Dictionary, amount: float, source:=Vector2.INF) -> void:
	if e.get("wild",false):
		if e.defensive and not e.hostile:
			if target!=e.actor or engaged_target!=e.actor or amount<=0:return
			e.hostile=true;e.defend=2.7;e.state="alert";e.left=.29;e.retreat=0
		e.aware=true
	super.damage_enemy(e,amount,source)

func enemy_defeated(e: Dictionary) -> void:
	civilians.witness(e)
	if e.get("wild",false):fauna.defeat(e)
	else:super.enemy_defeated(e)

func nearby_interaction() -> Dictionary:
	var primary:=super.nearby_interaction()
	if primary.get("kind")=="loot":return primary
	var plant:Dictionary=herbs.nearby()
	if not plant.is_empty() and (primary.is_empty() or hero.position.distance_to(plant.pos)<hero.position.distance_to(primary.pos)):return plant
	return primary

func interact(p: Dictionary) -> void:
	if p.get("kind")=="herb":herbs.gather(p);return
	if p.get("kind")=="remedies":
		if area.area_id=="vigil" and hero.position.distance_to(herbs.TABLE)<=90:herbs.menu()
		return
	if p.id=="fauna-nest":
		var note: String=fauna.gather(["bird_egg","down","common_feather"])
		persist();overlay.dialogue(p,"An old nest has fallen into the grass."+note);return
	if p.id=="we03-shrine" or p.id=="cross" or p.id=="we03-cache":
		p=p.duplicate()
		var sources: Dictionary={"we03-shrine":["antler","grouse_feather"],"cross":["pheasant_feather","small_animal_fur"],"we03-cache":["deer_hide","raven_feather"]}
		p.text+=fauna.gather(sources[p.id])
	if p.kind in ["enter","leave","up","down"]:
		use_door(p)
		return
	if p.kind=="inspect" and area.has_meta("map"):
		world_state().discoveries[p.id]=true
		if p.id=="inspect_room_salt" and area.area_id=="room_salt":
			p=p.duplicate()
			p.text+=campaign.discover_mark("salt")
	if p.get("kind","")=="civilian": civilians.talk(p.id);return
	super.interact(p)
func approach(p: Dictionary) -> void:
	if p.get("kind","")=="civilian": civilians.approach_id=p.id
	super.approach(p)
func prototype_visit() -> void:
	select_class("knight");started=true;overlay.close();enter_area("vigil");persist()

func city_visit() -> void:
	if started: return
	select_class("knight")
	started=true
	overlay.close()
	enter_area("bannerfall",-1,"road")
	persist()

func use_door(p:Dictionary) -> void:
	if not started or menu_open or fallen or tactical.active or hero.position.distance_to(p.pos)>90: return
	if not area.points.any(func(q):return q.id==p.id): return
	var previous:String=area.area_id
	var landing:=Vector2.INF
	if p.kind=="leave": landing=preload("res://scripts/rooms.gd").outdoor(area.room.plan)
	release_inputs()
	if area.has_meta("map"): area.room.remember(world_state())
	enter_area(p.target,hero.health)
	if landing.is_finite(): hero.position=landing
	elif p.kind=="down": hero.position=area.room.landing()
	hero.face(Vector2.DOWN if p.kind in ["leave","down","up"] else Vector2.UP)
	camera.position=hero.position
	area.reset_physics_interpolation()
	camera.force_update_scroll()
	movement_rearm=true
	if previous!=area.area_id:
		area.modulate=Color(.55,.53,.5)
		area.create_tween().tween_property(area,"modulate",Color.WHITE,.16)
	persist()
