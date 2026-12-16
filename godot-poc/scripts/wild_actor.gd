extends CharacterBody2D
const POSES=["idle","walk","run","feed","alert","attack","hurt","death","fly"]
static var sheets: Dictionary={}
var profile: Dictionary
var role: String
var kind:="wildlife"
var health:=1.0
var max_health:=1.0
var moving:=false
var attacking:=false
var dying:=false
var paused:=false
var visual_state:="idle"
var notice_time:=0.0
var hurt:=0.0
var face:=Vector2.RIGHT
var sprite:=Sprite2D.new()
var clock:=0.0
var pose:="idle"
var altitude:=0.0
var radius:=12.0
var shadow:=Node2D.new()
func setup(spec: Dictionary) -> void:
 profile=spec;role=spec.id;health=spec.hp;max_health=health
 set_meta("tactical_name",spec.name)
 collision_layer=0;collision_mask=0
 radius={"tabby":8,"gray":8,"black":8,"ginger":8,"buck":21,"rabbit":6,"squirrel":6,"rat":7,"bear":32,"wolf":22,"dog":18,"deer":21,"songbird":5,"finch":5}.get(role,11)
 if not sheets.has(role):sheets[role]=load("res://assets/fauna/"+spec.atlas+".png")
 sprite.texture=sheets[role]
 sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 sprite.hframes=8;sprite.vframes=27;sprite.centered=false
 sprite.position=Vector2(-sprite.texture.get_width()/16.0,21-sprite.texture.get_height()/27.0)
 shadow.draw.connect(draw_shadow)
 add_child(shadow);add_child(sprite)
func draw_shadow() -> void:
 # Flat outer penumbra and a darker contact patch on the ground plane.
 var span: float={"bear":35,"wolf":23,"dog":19,"buck":23,"deer":21,"rat":10,"songbird":5,"finch":5}.get(role,radius)
 shadow.draw_set_transform(Vector2(0,1),0,Vector2(1,.25))
 shadow.draw_circle(Vector2.ZERO,span,Color(.065,.046,.04,.28))
 shadow.draw_set_transform(Vector2.ZERO,0,Vector2(1,.16))
 shadow.draw_circle(Vector2.ZERO,span*.83,Color(.035,.024,.021,.48))
func show_hit(_source: Vector2,_blocked:=false) -> void:
 hurt=.17
func animate(action: String,heading: Vector2,dt: float,height:=0.0,progress:=-1.0) -> void:
 if paused:return
 hurt=maxf(0,hurt-dt)
 if hurt>0 and action!="death":action="hurt"
 if heading.length_squared()>.01:face=heading.normalized()
 if action!=pose:pose=action;clock=0
 var hz: float=profile.fps
 if pose=="idle":hz*=.32
 if pose=="alert":hz*=.42
 if pose=="feed":hz*=.67 if profile.flight else .44
 if pose=="walk" and role in ["wolf","dog","buck","deer","tabby","black","gray","ginger"]:hz*=.83
 if pose=="run":hz*=1.48
 if pose=="fly":hz*=1.7
 clock+=dt*hz
 var bank:=0
 if absf(face.y)>absf(face.x)*1.6:bank=1 if face.y>0 else 2
 var frame:=clampi(int(progress*8),0,7) if progress>=0 else int(clock)%8
 sprite.frame=bank*72+POSES.find(pose)*8+frame
 sprite.flip_h=face.x<0 and bank==0
 altitude=height
 sprite.position.y=21-sprite.texture.get_height()/27.0-roundf(height)
 sprite.z_index=4 if height>8 else 0
 shadow.scale.x=1.0 if bank==0 else .68
 shadow.modulate.a=1.0-minf(.75,height*.013)
 if profile.damage>0:queue_redraw()
func _draw() -> void:
 if dying:return
 if pose=="alert":draw_string(ThemeDB.fallback_font,Vector2(-3,-profile.size*2-12),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("ffd166"))
 if attacking:draw_arc(Vector2.ZERO,profile.reach,face.angle()-1.2,face.angle()+1.2,14,Color("f19b58"),2)
 if health<max_health:
  var at:=Vector2(-16,-profile.size*2-9)
  draw_rect(Rect2(at,Vector2(32,4)),Color("261720"))
  draw_rect(Rect2(at,Vector2(32*health/max_health,3)),Color("ca5039"))
func begin_death() -> void:
 dying=true;attacking=false;hurt=0;queue_redraw()
 var tween:=create_tween()
 tween.tween_method(fall,0.0,1.0,.54)
 tween.tween_property(self,"modulate:a",0.0,.4)
 tween.tween_callback(queue_free)
func fall(progress: float) -> void:
 animate("death",face,0,0,progress)
