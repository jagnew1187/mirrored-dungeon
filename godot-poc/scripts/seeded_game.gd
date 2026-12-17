extends "res://scripts/we03_game.gd"
const Seed=preload("res://scripts/world_seed.gd")
const Gen=preload("res://scripts/world_generator_v1.gd")
var seed_input: LineEdit
var requested_seed:=""
var generation_ms:=0.0

func seeded() -> bool:
	return campaign.data.get("world") is Dictionary and campaign.data.world.get("version")==1

func select_class(kind: String) -> void:
	var seed:=Seed.canonical(seed_input.text if is_instance_valid(seed_input) else requested_seed)
	if seed.is_empty(): overlay.notify("Numeric seed must fit unsigned 64-bit (0 through 18446744073709551615).");return
	super.select_class(kind)
	var start:=Time.get_ticks_usec()
	campaign.data.world={"seed":seed,"version":1,"profile":"hybrid-large-v1","flora_layout":2,"regions":{},"discoveries":{},"populations":{}}
	for region in Gen.SIZES: campaign.data.world.regions[region]=Gen.layout(seed,region)
	generation_ms=(Time.get_ticks_usec()-start)/1000.0
	overlay.minimap.cache.clear();persist()

func make_sector(id: String) -> Node2D:
	if not seeded(): return super.make_sector(id)
	var start:=Time.get_ticks_usec();var node:=Node2D.new();node.set_script(preload("res://scripts/seeded_area.gd"));node.area_id=id;add_child(node);preparations+=1
	setup_samples.append((Time.get_ticks_usec()-start)/1000.0);return node

func spawn_random() -> void:
	if not seeded(): super.spawn_random()

func spawn_wood_population() -> void:
	if not seeded(): super.spawn_wood_population()

func enter_area(id: String,restored_health: float=-1.0,entrance: String="",lateral: float=0.0) -> void:
	if seeded() and not restoring: capture_seeded_population()
	super.enter_area(id,restored_health,entrance,lateral)
	if seeded() and id in Gen.SIZES: update_seeded_population(0)

func entity_state(id: String) -> Dictionary:
	var all: Dictionary=campaign.data.world.populations
	if not all.has(id): all[id]={"dead":false,"cycle":0,"remaining":60.0}
	return all[id]

func capture_seeded_population() -> void:
	if not seeded(): return
	for e in enemies:
		if e.get("seeded",false) and is_instance_valid(e.actor):
			var state:=entity_state(e.id);state.hp=e.actor.health;state.pos=[e.actor.position.x,e.actor.position.y]

func capture_population() -> void:
	if seeded(): capture_seeded_population()
	else: super.capture_population()

func _physics_process(delta: float) -> void:
	if seeded() and is_instance_valid(area) and area.has_method("stream_step"):
		area.stream_step(hero.position,tactical.active)
		if started and not menu_open and not tactical.active and not fallen: update_seeded_population(delta)
	super._physics_process(delta)

func update_seeded_population(delta: float) -> void:
	if not area.has_method("stream_step"): return
	for e in enemies.duplicate():
		if not e.get("seeded",false): continue
		var cell:=Vector2i(e.actor.position)/Gen.CHUNK
		if not area.chunks.has(cell) or not cell in area.desired:
			var state:=entity_state(e.id);state.hp=e.actor.health;state.pos=[e.actor.position.x,e.actor.position.y]
			if target==e.actor or engaged_target==e.actor: stop_auto_attack()
			e.actor.queue_free();enemies.erase(e)
	for spec in area.layout.territories:
		var state:=entity_state(spec.id);var home:=Gen.v(spec.pos);var cell:=Vector2i(home)/Gen.CHUNK
		if not area.chunks.has(cell) or not area.chunks[cell].ready: continue
		if state.dead:
			state.remaining=maxf(0,float(state.remaining)-delta)
			if state.remaining>0 or hero.position.distance_to(home)<950: continue
			state.dead=false;state.cycle+=1;state.erase("hp");state.erase("pos");state.remaining=60.0
		if enemies.any(func(e):return e.id==spec.id): continue
		if spec.role=="raider":
			if not area.outlaw_posts.has(spec.id):area.outlaw_posts[spec.id]=preload("res://scripts/road_network.gd").outlaw_post(area,home)
			var post:Vector2=area.outlaw_posts[spec.id]
			if not post.is_finite():continue
			home=post
		var p:=Gen.v(state.pos) if state.has("pos") else home
		if spec.role=="raider" and preload("res://scripts/road_network.gd").highway_distance(area,p)<155:p=home
		if not area.clear(p,16): p=home
		if not area.clear(p,16): continue
		spawn_enemy(p,spec.id,false,spec.role);var enemy: Dictionary=enemies.back();enemy.seeded=true;enemy.home=home
		enemy.actor.health=clampf(float(state.get("hp",enemy.actor.max_health)),1,enemy.actor.max_health)

func enemy_defeated(e: Dictionary) -> void:
	if not e.get("seeded",false): super.enemy_defeated(e);return
	var state:=entity_state(e.id);state.dead=true;state.remaining=60.0
	var id: String="%s:cycle:%d"%[e.id,state.cycle]
	if campaign.award(id,6,3):
		campaign.add_loot(id,campaign.Gear.LOOT[(int(state.cycle)+int(e.id.get_slice(":",3)))%3],area.area_id,safe_loot_position(e.actor.position));overlay.notify("+6 XP · +3 Kingdom Marks")
	if engaged_target==e.actor or target==e.actor: stop_auto_attack()
	e.actor.collision_layer=0;e.actor.collision_mask=0;e.actor.begin_death();enemies.erase(e);refresh_stats();persist()

func interact(p: Dictionary) -> void:
	if p.kind=="procedural" and seeded():
		cancel_approach();campaign.data.world.discoveries[p.id]=true
		campaign.add_loot(p.id,"tonic",area.area_id,safe_loot_position(p.pos+Vector2(35,0)))
		var note: String="You find a small supply bundle and mark this place on your map. These supplies can only be recovered once."
		if area.area_id=="road" and area.layout.pois.any(func(poi):return poi.id==p.id and poi.template=="outlaw"):
			note+=campaign.discover_mark("road")
		persist();overlay.dialogue(p,note);overlay.minimap.queue_redraw();return
	super.interact(p)

func persist() -> void:
	if seeded() and not changing and not restoring and not tactical.active: capture_seeded_population()
	super.persist()

func continue_campaign(id: String) -> void:
	# Probe into a separate model so rejected future worlds never replace current data.
	var probe=preload("res://scripts/campaign.gd").new();probe.directory=campaign.directory
	if not probe.load_slot(id): overlay.text(probe.error,16,Color("efa38c"));return
	if probe.data.has("world"):
		var w: Variant=probe.data.world
		if not w is Dictionary or w.get("version")!=1 or not w.get("regions") is Dictionary:
			overlay.notify("This world's generator version is unsupported. The original save is preserved.");return
		if not w.has("seed") or not w.seed is String or Seed.canonical(w.seed)!=w.seed:
			overlay.notify("This world's seed metadata is invalid. The original save is preserved.");return
		if not w.get("populations") is Dictionary or not w.get("discoveries") is Dictionary:
			overlay.notify("This world's persistent state is invalid. Save preserved.");return
		for state in w.populations.values():
			if not state is Dictionary or not state.get("dead") is bool or not (state.get("cycle") is float or state.get("cycle") is int) or not (state.get("remaining") is float or state.get("remaining") is int):
				overlay.notify("This world's population state is invalid. Save preserved.");return
			if float(state.cycle)<0 or float(state.cycle)>1000000 or not is_finite(float(state.cycle)) or float(state.remaining)<0 or float(state.remaining)>60:
				overlay.notify("This world's population state is out of range. Save preserved.");return
			if state.has("pos") and not valid_position(state.pos):
				overlay.notify("This world's saved entity position is invalid. Save preserved.");return
			if state.has("hp") and (not (state.hp is float or state.hp is int) or not is_finite(float(state.hp))):
				overlay.notify("This world's saved entity health is invalid. Save preserved.");return
		for region in Gen.SIZES:
			if not w.regions.has(region) or Gen.signature(w.regions[region])!=Gen.signature(Gen.layout(w.seed,region)):
				overlay.notify("This world's pinned layout does not match generator v1. Save preserved.");return
	super.continue_campaign(id)

func add_seed_input(parent: Control,scroll: ScrollContainer) -> void:
	seed_input=LineEdit.new();seed_input.placeholder_text="World seed (blank = random)";seed_input.max_length=96;seed_input.custom_minimum_size=Vector2(0,44);seed_input.visible=false
	var toggle:=Button.new();toggle.text="World seed (optional)";toggle.custom_minimum_size.y=44;toggle.pressed.connect(func():seed_input.visible=not seed_input.visible;overlay.call_deferred("relayout"))
	parent.add_child(toggle);parent.add_child(seed_input)
	seed_input.focus_entered.connect(func():scroll.ensure_control_visible(seed_input))

func validate_seed_input() -> bool:
	if is_instance_valid(seed_input) and Seed.canonical(seed_input.text).is_empty():
		overlay.notify("Seed is outside the unsigned 64-bit range.");return false
	return true

func show_seed_details() -> void:
	overlay.clear("world_details");overlay.text("CAMPAIGN WORLD",22)
	if not seeded(): overlay.text("Legacy fixed geography · no seed assigned",16)
	else:
		overlay.text("Generator v1 · Hybrid large regions",16)
		var code:=LineEdit.new();code.text=campaign.data.world.seed;code.editable=false;code.custom_minimum_size.y=44;overlay.content.add_child(code)
		overlay.option("Copy seed",func():DisplayServer.clipboard_set(campaign.data.world.seed);overlay.notify("World seed copied"))
		overlay.text("Same seed + generator version gives the same geography. Hero progress stays separate.",14)
	overlay.footer_button("Back",func():overlay.page("pause"))

func cycle_floor() -> void:
	super.cycle_floor()
	if area.has_method("update_floor"): area.update_floor()
