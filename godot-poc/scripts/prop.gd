extends Node2D

var kind := "house"
var footprint := Vector2(240,150)
var title := ""
var tint := Color("5a635e")
var art: Texture2D
var time := 0.0
var origin := Vector2.ZERO
var visual_size := Vector2.ZERO
var fade := 1.0
static var textures: Dictionary = {}
static var contacts: Dictionary = {}
static var silhouettes: Dictionary = {}
var shadow: Node2D
var shadow_radius:=Vector2.ZERO
var game: Node
var art_id := ""
const ArtRegistry=preload("res://scripts/art01_registry.gd")
const ART := ["tent","pavilion","chest","crate","table","fire","barrel","supply_crate","barricade","rubble","arch","banner","dummy","brazier"]
const NATURE := ["oak","pine","birch","shrub","rock","log"]

func texture(path: String) -> Texture2D:
	if not textures.has(path): textures[path]=load(path)
	return textures[path]

func _ready() -> void:
	if not is_instance_valid(game):
		game=get_parent()
		while is_instance_valid(game) and not game.has_method("spawn_enemy"): game=game.get_parent()
	var key:=kind
	if kind=="tree": key=["oak","pine","birch"][posmod(int(position.x+position.y),3)]
	if kind in ["tent","pavilion","lean","ridge","command","watch","wall"]:
		var family:String={"tent":"ridge","pavilion":"command"}.get(kind,kind)
		art=texture("res://assets/world01/"+family+".png")
		visual_size=art.get_size()
		texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	elif kind.begins_with("city_"):
		art=texture("res://assets/city/"+kind.trim_prefix("city_")+".png")
		visual_size=art.get_size()
		texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		if visual_size.y<80: set_process(false)
	elif key in NATURE:
		art=texture("res://assets/pass07/"+key+".png");visual_size=art.get_size()
		origin=Vector2(visual_size.x/2,visual_size.y-8 if key in ["shrub","rock","log"] else visual_size.y-16)
	elif kind in ["house","checkpoint"]:
		key="checkpoint" if kind=="checkpoint" else ("bakery" if "bakery" in title else ("smithy" if "smithy" in title else ("mill" if "Mill" in title else ("ration" if "Ration" in title else "residence"))))
		art=texture("res://assets/pass07/"+key+".png");visual_size=art.get_size();origin=Vector2(visual_size.x/2,visual_size.y-12)
	elif kind=="palisade":
		art=texture("res://assets/barricade.png")
		visual_size=Vector2(76,80)
	elif kind in ART:
		art=texture("res://assets/"+kind+".png");visual_size=Vector2(footprint.x,footprint.x*art.get_height()/art.get_width());origin=Vector2(visual_size.x/2,visual_size.y)
	if kind=="cross" or not art_id.is_empty():
		var id:=art_id if not art_id.is_empty() else ("roadside_shrine" if "shrine" in title.to_lower() else "pilgrims_cross")
		var spec:=ArtRegistry.get_prop(id)
		art=texture(spec.sprite);visual_size=Vector2(spec.source_size[0],spec.source_size[1])*float(spec.scale)
		origin=Vector2(spec.ground_origin[0],spec.ground_origin[1])*float(spec.scale)
		shadow_radius=Vector2(float(spec.shadow_width)*.5,minf(footprint.y*.22,5))
		texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		# Decorative overlay nodes have no per-frame callback or collision.
		if not art_id.is_empty(): set_process(false)
	elif art:
		var contact:=ground_contact(art)
		var ratio:=visual_size/art.get_size()
		origin=Vector2(contact.get_center().x,contact.end.y)*ratio
		shadow_radius=Vector2(maxf(3,contact.size.x*ratio.x*.48),maxf(2,minf(footprint.y*.22,contact.size.x*ratio.x*.16)))
	if art:
		shadow=Node2D.new();shadow.z_index=-1;add_child(shadow)
		shadow.draw.connect(draw_ground_shadow)
		shadow.queue_redraw()
	# Static artwork is drawn once; only near-camera fire is redrawn each frame.
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.hero): return
	var relative: Vector2=game.hero.global_position-global_position
	visible=absf(relative.x)<950 and absf(relative.y)<780
	if not visible: return
	var cover:=kind.begins_with("city_") or kind in ["tree","house","checkpoint","tent","pavilion","lean","ridge","command","watch","wall","shrub","rock","log"]
	var obscures:=cover and relative.y<0 and relative.y>-origin.y+25 and absf(relative.x)<visual_size.x*.43
	if obscures and get_meta("facade",false):
		var local_pixel:=relative+origin-Vector2(0,42)
		var inset:=visual_size.x*.048*(1.0-local_pixel.y/visual_size.y)
		var px:=int((local_pixel.x-inset)/(visual_size.x-2*inset)*visual_size.x)
		var mask:BitMap=silhouettes[art.resource_path]
		obscures=local_pixel.y>=0 and mask.get_bit(px,int(local_pixel.y))
	if cover and not obscures:
		for enemy in game.enemies:
			var behind: Vector2=enemy.actor.global_position-global_position
			if enemy.actor.visible and behind.y<0 and behind.y>-origin.y+25 and absf(behind.x)<visual_size.x*.43: obscures=true;break
	var previous:=fade
	fade=move_toward(fade,(.09 if kind=="tree" else .32) if obscures else 1.0,delta*4)
	if not is_equal_approx(previous,fade): queue_redraw()
	if kind=="fire" and not game.menu_open: time+=delta;queue_redraw()

func _draw() -> void:
	if art:
		if kind=="fire":
			for i in range(6,0,-1):
				draw_set_transform(Vector2(0,-15),0,Vector2(1,.55));draw_circle(Vector2.ZERO,22+i*12,Color(.9,.38,.06,.012+sin(time*6)*.002));draw_set_transform(Vector2.ZERO)
		if get_meta("facade",false):
			# Vertical convergence on a fixed ground baseline keeps gameplay coordinates exact.
			var top:=-origin
			var w:=Vector2(visual_size.x,0)
			var down:=Vector2(0,visual_size.y)
			var inset:=w*.048
			draw_polygon([top+inset,top+w-inset,top+w+down,top+down],
				[Color(.88,.91,.96,fade),Color(.88,.91,.96,fade),Color(1,1,1,fade),Color(1,1,1,fade)],
				[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN],art)
		elif kind in ["house","checkpoint"] and fade<1.0:
			var base_height:=80.0 if kind!="tree" else 38.0
			var split:=visual_size.y-base_height
			draw_texture_rect_region(art,Rect2(-origin,Vector2(visual_size.x,split)),Rect2(0,0,visual_size.x,split),Color(1,1,1,fade))
			draw_texture_rect_region(art,Rect2(-origin+Vector2(0,split),Vector2(visual_size.x,base_height)),Rect2(0,split,visual_size.x,base_height))
		elif kind=="palisade":
			for row in [2,1,0]:
				draw_texture_rect(art,Rect2(-origin-Vector2(0,row*40),visual_size),false)
		else: draw_texture_rect(art,Rect2(-origin,visual_size),false,Color(1,1,1,fade))
		if kind=="fire":
			for i in range(7):
				var progress:=fmod(time*.5+i*.13,1.0)
				draw_rect(Rect2(sin(i*5.0+time)*12,-25-progress*60,2,3),Color(1,.65,.2,1-progress))
	elif kind=="cross":
		draw_rect(Rect2(-7,-95,14,95),Color("574e3c"));draw_rect(Rect2(-32,-74,64,13),Color("796d52"));draw_line(Vector2(-4,-90),Vector2(-4,-5),Color("a3936e"),2)
func ground_contact(tex: Texture2D) -> Rect2:
	# Cache source-pixel contact geometry once per texture, never per frame.
	var key:=tex.resource_path
	if contacts.has(key): return contacts[key]
	var pixels:=tex.get_image()
	if pixels.is_compressed(): pixels.decompress()
	if kind in ["house","checkpoint"] or (kind.begins_with("city_") and visual_size.y>=150):
		var mask:=BitMap.new()
		mask.create_from_image_alpha(pixels,.42)
		silhouettes[key]=mask
	var bottom:=-1
	for y in range(pixels.get_height()-1,-1,-1):
		for x in range(pixels.get_width()):
			if pixels.get_pixel(x,y).a>=.65: bottom=y;break
		if bottom>=0: break
	var left:=pixels.get_width();var right:=0
	var band:=maxi(2,mini(12,int(pixels.get_height()*.06)))
	for y in range(maxi(0,bottom-band+1),bottom+1):
		for x in range(pixels.get_width()):
			if pixels.get_pixel(x,y).a>=.65: left=mini(left,x);right=maxi(right,x+1)
	var result:=Rect2(left,bottom-band+1,maxi(1,right-left),band) if bottom>=0 else Rect2(Vector2.ZERO,tex.get_size())
	contacts[key]=result
	return result

func draw_ground_shadow() -> void:
	# Both artwork and its shadow share the same ground contact and parent transform.
	# A separate ground layer prevents a later Y-sorted prop shadow covering actors.
	shadow.draw_set_transform(Vector2.ZERO,0,shadow_radius)
	shadow.draw_circle(Vector2.ZERO,1,Color(.02,.035,.025,.22),true,-1,false)
