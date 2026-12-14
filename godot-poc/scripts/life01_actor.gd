extends CharacterBody2D
const Typography=preload("res://scripts/ui_theme.gd")
## Civilian presentation/physics only. No health, damage, enemy role or targeting API.
var profile:="merchant"
var direction:=0
var moving:=false
var activity:="waiting"
var paused:=false
static var animation_usec:=0
var phase:=0.0
var sprite: AnimatedSprite2D
var fine_path:=PackedVector2Array()
var stuck:=0.0
var navigation_due:=0.0
var foot_offsets: Array=[]
var last_activity:=""
static var libraries: Dictionary={}
const CELL=80
const CADENCE={"merchant":7.0,"worker":7.5,"guard":8.0,"pilgrim":6.5}
func _ready() -> void:
	collision_layer=0;collision_mask=1
	var collider:=CollisionShape2D.new();var shape:=CircleShape2D.new();shape.radius=10;collider.shape=shape;add_child(collider)
	sprite=AnimatedSprite2D.new();sprite.centered=false;sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;add_child(sprite)
	if not libraries.has(profile):
		var frames:=SpriteFrames.new();frames.remove_animation("default")
		var atlas: Texture2D=load("res://assets/life01/"+profile+".png")
		for row in range(4):
			frames.add_animation(str(row));frames.set_animation_speed(str(row),CADENCE[profile]);frames.set_animation_loop(str(row),true)
			for column in range(4):
				var frame:=AtlasTexture.new();frame.atlas=atlas;frame.region=Rect2(column*CELL,row*CELL,CELL,CELL);frame.filter_clip=true;frames.add_frame(str(row),frame)
		libraries[profile]=frames
	sprite.sprite_frames=libraries[profile]
	var metadata: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/life01_art.json"))
	foot_offsets=metadata[profile].feet
	sprite.frame_changed.connect(align_feet);sprite.animation_changed.connect(align_feet)
	sprite.play("0");align_feet()
func align_feet() -> void:
	if foot_offsets.is_empty(): return
	var frame:=int(sprite.animation)*4+sprite.frame
	sprite.position=Vector2(-CELL/2,-int(foot_offsets[frame]))
func face(v: Vector2) -> void:
	if v.length_squared()<.1: return
	direction=(2 if v.x>0 else 1) if absf(v.x)>absf(v.y) else (0 if v.y>0 else 3)
func advance(delta: float,area: Node,speed: float) -> void:
	moving=false;velocity=Vector2.ZERO
	if paused or fine_path.is_empty(): return
	while not fine_path.is_empty() and position.distance_to(fine_path[0])<7: fine_path.remove_at(0)
	if fine_path.is_empty(): return
	var motion:=position.direction_to(fine_path[0])*minf(speed,position.distance_to(fine_path[0])/maxf(delta,.001))
	var next:=position+motion*delta
	if not area.clear(next,11): fine_path.clear();stuck+=delta;return
	var old:=position;velocity=motion;move_and_slide();moving=position.distance_to(old)>.02
	if moving: face(velocity);stuck=0
	else: stuck+=delta
	if stuck>1: fine_path.clear();stuck=0
func _process(delta: float) -> void:
	if paused: sprite.pause();return
	var started:=Time.get_ticks_usec()
	phase+=delta
	if sprite.animation!=str(direction):
		var previous:=sprite.frame
		var progress:=sprite.frame_progress
		sprite.play(str(direction))
		sprite.set_frame_and_progress(previous,progress)
	if moving:
		if not sprite.is_playing(): sprite.play()
	elif sprite.is_playing() or sprite.frame!=1:
		sprite.pause();sprite.frame=1
	# Small working and reflective poses; they never affect the collision transform.
	align_feet()
	if activity=="working": sprite.position.y+=roundi(sin(phase*5)*1.5)
	if activity=="working" or activity!=last_activity: queue_redraw()
	last_activity=activity
	animation_usec+=Time.get_ticks_usec()-started
func _draw() -> void:
	draw_set_transform(Vector2(0,2),0,Vector2(1,.3));draw_circle(Vector2.ZERO,15,Color(.02,.05,.04,.35));draw_set_transform(Vector2.ZERO)
	if activity=="working":
		var tip:=Vector2(20,-38)+Vector2.from_angle(-1.4+sin(phase*5)*.65)*17
		draw_line(Vector2(18,-33),tip,Color("846447"),3)
		draw_rect(Rect2(tip-Vector2(5,3),Vector2(10,6)),Color("a5aaa1"))
	elif activity in ["alert","fleeing"]:
		draw_string(Typography.BODY_FONT,Vector2(-4,-82),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("b7d3c8"))
