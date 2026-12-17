extends Control
## One passive screen-space surface. Never owns input, movement or discovery.
const Type=preload("res://scripts/ui_theme.gd")
const Names={"we03_wood":"Pilgrim's Wood","vigil":"Vigil Camp","road":"Old Mill Road","bannerfall":"Bannerfall"}
const Directions={Vector2.RIGHT:"East",Vector2.LEFT:"West",Vector2.UP:"North",Vector2.DOWN:"South"}
const ENTER=142.0
const LEAVE=180.0
var ui:Node
var game:Node
var chosen:Dictionary={}
var zone:Node
var clock:=0.0
var heading:=""
var detail:=""
var arrow:=Vector2.ZERO
var background:=Type.panel(Color("11191bf7"),0,Color("b79558"))
var head_lines:Array[String]=[]
var detail_lines:Array[String]=[]
var layout_key:=""
var prior_slot:=-1
var changed:=0
var samples:=0
var usec:=0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	texture_filter=TEXTURE_FILTER_LINEAR
	background.set_border_width_all(1)
	background.set_corner_radius_all(7)
	background.shadow_size=3
	hide()

func reset_hint() -> void:
	hide()
	chosen={}
	clock=0
	prior_slot=-1
	modulate.a=0

func _process(delta:float) -> void:
	var start:=Time.get_ticks_usec()
	update_hint(delta)
	usec+=Time.get_ticks_usec()-start
	samples+=1

func update_hint(delta:float) -> void:
	if not game.started or game.menu_open or game.fallen or not is_instance_valid(game.hero) or not is_instance_valid(game.area) or (game.get("tactical")!=null and game.tactical.active) or game.auto_attack or game.attack_clock>=0 or ui.bubble.visible or ui.status_strip.detail.visible:
		if visible or not chosen.is_empty(): reset_hint()
		return
	if zone!=game.area:
		reset_hint()
		zone=game.area
	clock-=delta
	if clock<=0:
		clock=.05
		var next:=pick()
		if chosen.get("key","")!=next.get("key",""):
			prior_slot=-1
			changed+=1
			if chosen.is_empty(): modulate.a=0
		chosen=next
	if chosen.is_empty():
		modulate.a=move_toward(modulate.a,0,delta*10)
		if modulate.a<=0: hide()
		return
	var bounds:=Rect2(ui.root.position,ui.root.size*ui.root.scale).intersection(get_viewport_rect()).grow(-7)
	var key:String=chosen.title+"|"+chosen.detail+"|"+str(bounds.size)+str(chosen.arrow)
	if layout_key!=key:
		layout_key=key
		heading=chosen.title
		detail=chosen.detail
		arrow=chosen.arrow
		measure(bounds)
		queue_redraw()
	visible=place(bounds)
	modulate.a=move_toward(modulate.a,1,delta*9)

func consider(best:Dictionary,key:String,at:Vector2,priority:int,radius:float,title:String,info:String="",direction:=Vector2.ZERO) -> Dictionary:
	var distance:float=game.hero.position.distance_to(at)
	var held:bool=chosen.get("key","")==key
	if distance>radius+(LEAVE-ENTER if held else 0): return best
	var score:float=priority*512-distance+(24 if held else 0)
	if score<=best.get("score",-INF): return best
	return {"key":key,"pos":at,"title":title,"detail":info,"arrow":direction,"score":score}

func pick() -> Dictionary:
	var nearby:Dictionary=game.nearby_interaction()
	if nearby.get("kind")=="herb":
		return {"key":nearby.id,"title":nearby.name,"pos":nearby.pos,"detail":game.presentation.action_prompt("Gather","E"),"arrow":Vector2.ZERO,"score":100.0}
	if nearby.get("kind","")=="loot": return {} # Preserve existing item-label hit testing.
	var best:Dictionary={}
	var touch:bool=game.presentation.touch_mode or game.presentation.mobile_web
	var pointer:Vector2=zone.get_local_mouse_position()
	for post in zone.wayposts:
		var gate:Dictionary=post.gate
		var closed:bool=gate.kind!="exit"
		var name_text:String="Closed trail" if closed else Names[gate.target]
		var info:String="Recover the relay rubbing" if closed else Directions[post.outward]+" · "+("Woodland trail" if gate.id.begins_with("we03") else "Road")
		var hover:bool=not touch and Rect2(post.position-Vector2(19,46),Vector2(38,49)).has_point(pointer)
		best=consider(best,"post:"+gate.id,post.position,3,10000 if hover else ENTER,name_text,info,Vector2.ZERO if closed else post.outward)
	for point in zone.points:
		if point.kind=="exit" or point.id=="we03-return" or game.hero.position.distance_squared_to(point.pos)>23000: continue
		if point.kind=="we03" and not game.campaign.data.get("we03",{}).get("discoveries",{}).has(point.id): continue
		var title:String=point.name
		var ready:bool=nearby.get("id","")==point.id
		if point.kind=="procedural" and not game.campaign.data.world.discoveries.has(point.id):
			if not ready: continue
			title="Discovery"
		var verb:String=game.presentation.interaction_action(point)
		var line:String=game.presentation.action_prompt(verb,"E") if ready else "Move closer"
		if point.kind=="quest" and not game.encounter_complete(): line="Defeat the mill guards"
		if point.id=="we03-outpost": title="Watchfire relay"
		best=consider(best,"point:"+point.id,point.pos,6 if ready else 2,110,title,line)
	for item in zone.locations:
		best=consider(best,"place:"+item.id,item.pos,1,128,item.name,item.get("detail",""))
	if game.get("civilians")!=null:
		var people:RefCounted=game.civilians
		var event:Dictionary=people.ambient
		if not event.is_empty() and people.active.has(event.id) and event.until>people.data.clock:
			var lines:PackedStringArray=event.text.split("\n")
			best=consider(best,"ambient:"+event.id,people.active[event.id].position,4,225,lines[0],lines[1])
	return best

func wrap_text(value:String,font:Font,px:int,limit:float) -> Array[String]:
	var lines:Array[String]=[]
	var row:=""
	for word in value.split(" ",false):
		var joined:String=word if row=="" else row+" "+word
		if row!="" and font.get_string_size(joined,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>limit:
			lines.append(row)
			row=word
		else: row=joined
	if row!="": lines.append(row)
	return lines

func measure(bounds:Rect2) -> void:
	var pad:=54 if arrow!=Vector2.ZERO else 26
	var limit:=minf(253,bounds.size.x-pad)
	head_lines=wrap_text(heading,Type.DISPLAY_FONT,Type.ENVIRONMENT,limit)
	detail_lines=wrap_text(detail,Type.BODY_FONT,Type.LABEL,limit)
	var width:=84.0
	for line in head_lines: width=maxf(width,Type.DISPLAY_FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,Type.ENVIRONMENT).x)
	for line in detail_lines: width=maxf(width,Type.BODY_FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,Type.LABEL).x)
	size=Vector2(ceilf(width)+pad,16+head_lines.size()*23+detail_lines.size()*18)

func place(bounds:Rect2) -> bool:
	if bounds.size.x<size.x or bounds.size.y<size.y: return false
	var tx:=get_viewport().get_canvas_transform()
	var hero:Vector2=tx*game.hero.position
	var anchor:Vector2=tx*chosen.pos
	var zoom:=tx.get_scale().x
	var avoid:Array[Rect2]=ui.occlusion_rects(false)
	avoid.append(Rect2(hero-Vector2(47,95)*zoom,Vector2(94,110)*zoom))
	# Landmark interaction points are in front of the art, not at its base.
	if chosen.key in ["point:cross","point:we03-shrine"]:
		avoid.append(Rect2(anchor-Vector2(40,196)*zoom,Vector2(80,146)*zoom))
	elif str(chosen.key).begins_with("post:"):
		avoid.append(Rect2(anchor-Vector2(21,46)*zoom,Vector2(42,47)*zoom))
	for p in zone.points:
		if p.kind in ["civilian","mara","boy","oren","anja","ves"]:
			var actor:Vector2=tx*p.pos
			if bounds.grow(95).has_point(actor): avoid.append(Rect2(actor-Vector2(28,78)*zoom,Vector2(56,80)*zoom))
	if game.show_touch or game.presentation.touch_mode or game.touch_id>=0:
		var stick:Vector2=game.touch_origin if game.touch_id>=0 else game.resting_stick_origin()
		avoid.append(Rect2(stick-Vector2(76,76),Vector2(152,152)))
	for e in game.enemies:
		if not is_instance_valid(e.actor) or not e.actor.visible: continue
		var at:Vector2=tx*e.actor.position
		if bounds.grow(135).has_point(at): avoid.append(Rect2(at-Vector2(60,132)*zoom,Vector2(120,148)*zoom))
	var half:=size.x*.5
	var center:=bounds.get_center()
	var spots:=[anchor-Vector2(half,93*zoom+size.y),anchor+Vector2(-half,20),hero-Vector2(half,104*zoom+size.y),hero+Vector2(-half,24),center-Vector2(half,bounds.size.y*.5),center+Vector2(-half,bounds.size.y*.5-size.y)]
	for x in [bounds.position.x,bounds.end.x-size.x]:
		for y in [center.y-size.y,center.y,bounds.position.y,bounds.end.y-size.y]: spots.append(Vector2(x,y))
	spots.append(Vector2(center.x-half,hero.y+44))
	# Short landscape leaves a pocket between the stick and Inspect.
	if ui.interact_button.visible:
		var action:Rect2=ui.interact_button.get_global_rect()
		spots.append(Vector2(action.position.x-size.x-12,bounds.end.y-size.y))
	for n in range(-1,spots.size()):
		var i:=prior_slot if n<0 else n
		if i<0 or i>=spots.size() or (n>=0 and i==prior_slot): continue
		var pt:Vector2=spots[i].round().clamp(bounds.position,bounds.end-size)
		var rect:=Rect2(pt,size).grow(4)
		if avoid.any(func(x):return rect.intersects(x)): continue
		position=pt
		prior_slot=i
		return true
	# A free axis-aligned rectangle can slide to the viewport or an obstacle edge.
	# Only enumerate these candidates if every preferred location was blocked.
	var xs:=[bounds.position.x]
	var ys:=[bounds.position.y]
	for obstacle in avoid:
		xs.append(ceilf(obstacle.end.x+5))
		ys.append(ceilf(obstacle.end.y+5))
	for y in ys:
		if y<bounds.position.y or y+size.y>bounds.end.y: continue
		for x in xs:
			if x<bounds.position.x or x+size.x>bounds.end.x: continue
			var candidate:=Rect2(Vector2(x,y),size).grow(4)
			if avoid.any(func(blocked):return candidate.intersects(blocked)): continue
			position=Vector2(x,y)
			prior_slot=-1
			return true
	prior_slot=-1
	return false

func _draw() -> void:
	draw_style_box(background,Rect2(Vector2.ZERO,size))
	var x:=13
	if arrow!=Vector2.ZERO:
		var c:=Vector2(22,roundf(size.y/2))
		draw_circle(c,13,Color("392f21"))
		draw_arc(c,13,0,TAU,28,Type.GOLD,1,true)
		draw_line(c-arrow*7,c+arrow*7,Type.GOLD,2,true)
		for n in [-1,1]: draw_line(c+arrow*7,c+arrow+arrow.orthogonal()*6*n,Type.GOLD,2,true)
		x+=28
	var y:=25
	for line in head_lines:
		draw_string(Type.DISPLAY_FONT,Vector2(x,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,Type.ENVIRONMENT,Color("ffedc4"))
		y+=23
	y-=4
	for line in detail_lines:
		draw_string(Type.BODY_FONT,Vector2(x,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,Type.LABEL,Color("ddd4bb"))
		y+=18

