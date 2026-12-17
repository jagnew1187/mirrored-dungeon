extends RefCounted
## Original iron/bronze palette. Shared theme; no external game artwork.
# Shared type ramp for Controls and direct CanvasItem drawing.
const BODY_FONT=preload("res://assets/fonts/lato.ttf")
const DISPLAY_FONT=preload("res://assets/fonts/alegreya.ttf")
const TITLE=30
const HEADING=22
const BODY=17
const DIALOGUE=17
const ENVIRONMENT=18
const TOOLTIP=15
const LABEL=14
const META=13
const BADGE=11
const COMBAT=21
const OUTLINE=3
const INK=Color("171a20")
const PAPER=Color("e6ddc6")
const MUTED=Color("bbb9ac")
const GOLD=Color("d1b377")
static var cached: Theme
static var icons: Dictionary={}
static func panel(color: Color=INK, margin:=14, edge: Color=GOLD) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=color;s.border_color=edge;s.set_border_width_all(2)
	s.content_margin_left=margin;s.content_margin_right=margin;s.content_margin_top=margin;s.content_margin_bottom=margin
	s.shadow_color=Color(0,0,0,.45);s.shadow_size=4
	return s
static func rarity(value: String) -> Color:
	return {"Common":PAPER,"Uncommon":Color("8ec5a6"),"Improved":Color("8ec5a6"),"Rare":Color("85bfff"),"Epic":Color("cc9afa"),"Legendary":Color("ffc075")}.get(value,PAPER)
static func item_icon(id: String) -> Texture2D:
	if id in ["redleaf","silvermint","marshroot","sunblossom","bittercap","wildflower","poultice"]:
		if not icons.has(id):icons[id]=load("res://assets/flora/"+id+".png")
		return icons[id]
	if preload("res://scripts/items.gd").ITEMS.get(id,{}).get("category")=="crafting_material":
		if not icons.has(id):icons[id]=load("res://assets/fauna/"+id+".png")
		return icons[id]
	if id in ["counterfeit_people_mark","small_red","red","small_blue","blue","loaf"]: return preload("res://scripts/mark_art.gd").icon(id)
	var key: String="item:"+id
	if not icons.has(key):
		var index: int=preload("res://scripts/items.gd").ITEMS[id].icon
		var texture:=AtlasTexture.new();texture.atlas=load("res://assets/pass10/gear-atlas.png");texture.region=Rect2(index%10*64,index/10*64,64,64);icons[key]=texture
	return icons[key]
static func icon(category: String) -> Texture2D:
	var key: String={"sword":"weapon","focus":"focus","dagger":"dagger","cloth":"armor","light armor":"armor","charm":"accessory","clasp":"accessory","consumable":"tonic"}.get(category,category)
	if not icons.has(key): icons[key]=load("res://assets/pass09/"+key+".svg")
	return icons[key]
static func build() -> Theme:
	if cached: return cached
	cached=Theme.new()
	var reading:=FontVariation.new()
	reading.base_font=BODY_FONT
	reading.fallbacks=[ThemeDB.fallback_font]
	cached.default_font=reading
	cached.default_font_size=BODY
	cached.set_constant("line_spacing","Label",2)
	cached.set_font_size("normal_font_size","RichTextLabel",TOOLTIP)
	cached.set_font_size("font_size","TooltipLabel",TOOLTIP)
	for role in ["GameTitle","SectionHeading","Dialogue","Metadata"]:
		cached.set_type_variation(role,"Label")
		cached.set_font_size("font_size",role,{"GameTitle":TITLE,"SectionHeading":HEADING,"Dialogue":DIALOGUE,"Metadata":META}[role])
		if role in ["GameTitle","SectionHeading"]:
			cached.set_font("font",role,DISPLAY_FONT)
			cached.set_color("font_color",role,GOLD)
	for type in ["Label","Button","CheckButton","LineEdit","OptionButton"]: cached.set_color("font_color",type,PAPER)
	for type in ["Button","OptionButton"]:
		cached.set_stylebox("normal",type,panel(Color("282b30"),10,Color("625b49")))
		cached.set_stylebox("hover",type,panel(Color("3b3d40"),10,GOLD))
		cached.set_stylebox("pressed",type,panel(Color("4d4535"),10,GOLD))
		cached.set_stylebox("disabled",type,panel(Color("1c1e22"),10,Color("454641")))
		var focus:=panel(Color(0,0,0,0),0,Color("f1cf85"));focus.set_border_width_all(3);cached.set_stylebox("focus",type,focus)
		cached.set_color("font_disabled_color",type,Color("8e9089"))
	cached.set_stylebox("panel","PanelContainer",panel())
	cached.set_stylebox("normal","LineEdit",panel(Color("101318"),10))
	cached.set_stylebox("background","ProgressBar",panel(Color("101318"),0,Color("544e40")))
	cached.set_stylebox("fill","ProgressBar",panel(Color("9e4442"),0,Color("b75b51")))
	cached.set_constant("separation","VBoxContainer",10);cached.set_constant("separation","HBoxContainer",12)
	return cached

static func style_text(label:Label,requested:int) -> void:
	if requested>=28: label.theme_type_variation="GameTitle"
	elif requested>=20: label.theme_type_variation="SectionHeading"
	elif requested<=13: label.theme_type_variation="Metadata"
	else: label.add_theme_font_size_override("font_size",LABEL if requested==14 else (TOOLTIP if requested==15 else BODY))
