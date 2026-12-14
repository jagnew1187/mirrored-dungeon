extends Node2D
# World-scale markers use the actual arrival axis. Text belongs to the HUD.
const Links=preload("res://scripts/map_transitions.gd")
var gate: Dictionary
var outward: Vector2
var sealed: bool
var style:String
func setup(region: String,entry: Dictionary) -> void:
	gate=entry
	style="timber"
	if region=="bannerfall": style="notice" if entry.id=="road" else "town"
	elif region=="we03_wood" or entry.id=="we03-return": style="trail"
	elif entry.id=="we03-main": style="pilgrim"
	elif region=="vigil": style="notice"
	outward=-Links.LINKS[region][gate.id].inward
	position=gate.pos-outward*66
	if outward.x!=0: position.y-=56
	else:
		position.x+=79
		if outward.y<0: position.y+=108
	sealed=gate.kind!="exit"
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(gate.id=="we03-return")
func _process(_delta: float) -> void:
	if sealed!=(gate.kind!="exit"):
		sealed=not sealed
		queue_redraw()
func block(x:int,y:int,w:int,h:int,c:String) -> void:
	draw_rect(Rect2(x,y,w,h),Color(c))
func _draw() -> void:
	# Paired boundary stones indicate the exact crossing on interior tracks.
	if not sealed and (gate.id=="bannerfall" and outward.x>0 or gate.id.begins_with("we03-") and outward.y>0):
		for side_index in [-1,1]:
			var foot:Vector2=gate.pos-position+outward.orthogonal()*side_index*57
			var x:=roundi(foot.x)
			var y:=roundi(foot.y)
			block(x-11,y-4,23,6,"352e20")
			block(x-8,y-27,17,24,"32291e")
			block(x-6,y-25,12,21,"756958")
			block(x-6,y-25,4,21,"ab9674")
			block(x-9,y-30,19,6,"594d3b")
			block(x-8,y-30,16,3,"cfb58b")
			block(x-6,y-20,12,5,"923c24")
			block(x-6,y-20,4,5,"da7443")
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.28))
	draw_circle(Vector2.ZERO,14,Color(0,0,0,.38))
	draw_set_transform(Vector2.ZERO)
	if style=="pilgrim":
		block(-11,-30,22,30,"272622")
		block(-8,-34,16,5,"39362f")
		block(-8,-31,15,29,"837763")
		block(-8,-33,11,3,"cbb891")
		block(-9,-30,3,23,"b7ab87")
		block(-13,-5,26,5,"474435")
		block(-12,-6,18,3,"8d8664")
		block(-11,-3,6,3,"64702d")
		carve(Vector2(0,-19))
		return
	block(-4,-42,9,43,"23190e")
	block(-3,-41,6,40,"75502f")
	block(-3,-41,2,39,"bc8c51")
	block(-5,-43,11,4,"4e351e")
	block(-4,-43,8,2,"d8a66a")
	block(0,-16,2,10,"482e19")
	if style=="trail":
		block(-6,-40,13,24,"312215")
		block(-5,-39,10,21,"84532a")
		block(-5,-39,2,19,"ca9e65")
		block(-4,-12,9,4,"a34831")
		carve(Vector2(0,-28))
		return
	if style=="notice":
		block(-10,-35,21,26,"371e13")
		block(-8,-33,17,22,"812f21")
		block(-8,-12,17,2,"c9974e")
		block(-7,-32,15,13,"dfc08b")
		block(-6,-31,13,10,"f4ddac")
		block(-2,-18,5,5,"4a1811")
		block(-2,-18,3,3,"cc693c")
		carve(Vector2(0,-26),Color("553721"))
		return
	var side:=int(outward.x)
	var wood:="935d2c" if style=="timber" else "22504a"
	for j in range(-7,8):
		var tip:=7-absi(j)
		var x:=-14 if side>0 else -14-tip
		block(x,-30+j,29+tip,1,"24190e")
		if absi(j)<6: block(x+2,-30+j,25+tip,1,wood)
	block(-12,-36,25,2,"ddab64")
	block(-12,-28,24,1,"663e21" if style=="timber" else "153d39")
	block(-side*10,-32,3,3,"dbbb80")
	carve(Vector2(side*4,-30))

func carve(center:Vector2,ink:=Color("ffe6a9")) -> void:
	if sealed:
		for n in [-1,1]: draw_line(center+Vector2(-4,n*4),center+Vector2(4,-n*4),ink,2)
		return
	var tip:=center+outward*5
	draw_line(center-outward*5,tip,ink,2)
	for n in [-1,1]: draw_line(tip,center+outward.orthogonal()*4*n,ink,2)
