extends "res://scripts/seeded_game.gd"
var civilians=preload("res://scripts/life01_population.gd").new()
func _ready() -> void:
	civilians.game=self;super._ready()
func enter_area(id: String,restored_health: float=-1.0,entrance: String="",lateral: float=0.0) -> void:
	civilians.detach();super.enter_area(id,restored_health,entrance,lateral);civilians.attach(area)
func select_class(kind: String) -> void:
	civilians.detach();super.select_class(kind)
func continue_campaign(id: String) -> void:
	civilians.detach();super.continue_campaign(id)
	if not is_instance_valid(civilians.area): civilians.attach(area)
func persist() -> void:
	civilians.capture();super.persist()
func valid_combat_target(actor) -> bool:
	# Reject unrelated actors before the inherited combat contract reads health.
	if not is_instance_valid(actor) or not enemies.any(func(e):return e.actor==actor): return false
	return super.valid_combat_target(actor)
func _physics_process(delta: float) -> void:
	super._physics_process(delta);civilians.tick(delta)
func interact(p: Dictionary) -> void:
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
