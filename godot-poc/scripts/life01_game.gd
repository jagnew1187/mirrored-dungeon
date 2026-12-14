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
