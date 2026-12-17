extends RefCounted
static var selection:=-1
static var enabled:bool:
 get:
  if selection<0:
   var original:bool="--original-terrain" in OS.get_cmdline_user_args()
   if OS.has_feature("web"):
    original=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('terrain')"))=="original"
   selection=int(not original)
  return selection==1

static var shrub:ShaderMaterial
static func brush()->ShaderMaterial:
 if shrub==null:
  shrub=ShaderMaterial.new()
  shrub.shader=preload("res://scripts/brush03c.gdshader")
 return shrub

static var contacts:Dictionary={}
static func apply(material:ShaderMaterial,region:String):
 if not enabled:return
 var family:="city_ground" if region=="bannerfall" else ("seeded_ground" if region in ["road","we03_wood"] else "ground")
 material.shader=load("res://scripts/"+family+"_03c.gdshader")
 material.set_shader_parameter("field",preload("res://assets/terrain03c/field.png"))
 material.set_shader_parameter("woodland",region=="we03_wood")

static func ground_contact(item,shadow:Node2D)->bool:
 if not enabled:return false
 var key:String=item.kind.trim_prefix("city_")
 var family:=0
 var half_size:=Vector2.ZERO
 if key=="tree":
  family=1 if item.art.resource_path.ends_with("pine.png") else (2 if item.art.resource_path.ends_with("oak.png") else 3)
  half_size=Vector2(75,26) if family==1 else (Vector2(102,34) if family==2 else Vector2(68,23))
 elif key=="shrub":
  family=4
  half_size=Vector2(52,17)
 elif key in ["house","townhouse","shop","workshop","cottage","inn","shed","checkpoint","tent","pavilion","command","lean","ridge","watch","stall","produce","fish","table","fire","supply_crate","crate","barrel","trough","cart","timber"] or "wagon" in item.art_id:
  family=5
  half_size=Vector2(clampf(item.visual_size.x*.53,24,208),clampf(item.visual_size.x*.12,12,38))
 else:return false
 if not contacts.has(family):
  var mat:=ShaderMaterial.new()
  mat.shader=preload("res://scripts/contact03c.gdshader")
  mat.set_shader_parameter("field",preload("res://assets/terrain03c/field.png"))
  mat.set_shader_parameter("family",family)
  contacts[family]=mat
 shadow.material=contacts[family]
 shadow.draw_rect(Rect2(-half_size,2*half_size),Color.WHITE)
 return true
