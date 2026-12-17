extends RefCounted
const Habitat=preload("res://scripts/habitats.gd")
const Animal=preload("res://scripts/wild_actor.gd")
const Gen=preload("res://scripts/world_generator_v1.gd")
const LIMIT=18
var profiles: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/fauna.json")).species
var game: Node
var sites: Array=[]
var alive: Dictionary={}
var clock:=0.0
var sound_wait:=5.0
var enabled:=true
var hero_gap:=INF
var sampled_at:=Vector2.INF
var metrics:={"frames":0,"animation_us":0,"physics_us":0,"stream_us":0,"peak":0,"flights":0,"landings":0,"alerts":0}
func detach() -> void:
 for entry in alive.values():
  if is_instance_valid(entry.actor):entry.actor.queue_free()
 for site in sites:
  if is_instance_valid(site.get("trail")):site.trail.queue_free()
 alive.clear();sites.clear()
func attach() -> void:
 var a=game.area
 sampled_at=Vector2.INF
 sites=Habitat.plan(a.area_id,a.layout if a.has_method("stream_step") else {})
 clock=0
 if a.area_id=="vigil":
  var nest_at:=Vector2(590,193)
  a.point("fauna-nest","Fallen nest",nest_at,"inspect","A fallen nest")
  var nest:=Sprite2D.new()
  nest.texture=load("res://assets/af03a/nest.png" if preload("res://scripts/art_review.gd").active else "res://assets/fauna/nest.png");nest.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
  nest.position=nest_at-Vector2(0,16);a.actors.add_child(nest)
func gather(materials: Array) -> String:
 var note:=""
 for key in materials:
  var id: String="forage:v1:"+key
  if game.campaign.data.claims.has(id):continue
  if not game.campaign.Gear.add(game.campaign.data.inventory,key,16):
   note+="\nMake room and return for the remaining materials."
   break
  game.campaign.data.claims[id]=true;game.campaign.revision+=1
  note+="\nFound "+game.campaign.Gear.ITEMS[key].name
 return note

func valid_home(site: Dictionary) -> Vector2:
 var area=game.area
 if area.has_method("stream_step"):
  var cell:=Vector2i(site.center)/Gen.CHUNK
  if not area.chunks.has(cell) or not area.chunks[cell].ready or cell not in area.desired:return Vector2.INF
  if not site.has("home"):
   for offset in [Vector2(-170,-170),Vector2(-170,170),Vector2(170,-170),Vector2(170,170)]:
    var neighbor:=Vector2i((site.center+offset).clamp(Vector2.ZERO,area.bounds-Vector2.ONE))/Gen.CHUNK
    if neighbor in area.desired and (not area.chunks.has(neighbor) or not area.chunks[neighbor].ready):return Vector2.INF
 if not site.has("home"):site.home=Habitat.nest(area,site,profiles[site.key])
 return site.home
func refresh() -> void:
 var start:=Time.get_ticks_usec()
 var hero: Vector2=game.hero.position
 for e in alive.values():
  if e.actor.position.distance_to(hero)>1100 or not game.area.clear(e.actor.position,2):
   if game.engaged_target==e.actor or game.target==e.actor:game.stop_auto_attack()
   if e.actor.profile.damage:game.enemies.erase(e)
   for site in sites:
    if site.id==e.id and site.has("trail"):
     site.trail.queue_free();site.erase("trail");break
   alive.erase(e.id);e.actor.queue_free()
 for site in sites:
  if alive.size()>=LIMIT:break
  if alive.has(site.id) or game.campaign.data.claims.has(site.id) or site.center.distance_to(hero)>950:continue
  var spec: Dictionary=profiles[site.key]
  var home:=valid_home(site)
  if not home.is_finite() or not game.area.clear(home,10):continue
  if game.civilians.active.values().any(func(n):return n.position.distance_to(home)<52):continue
  if alive.values().any(func(x):return x.actor.position.distance_to(home)<(32 if x.pack==site.pack and x.role==site.key else 154 if x.hostile or spec.damage else 99)):continue
  if alive.values().filter(func(x):return x.home.distance_to(home)<225).size()>=3:continue
  if site.habitat in ["wood","forest","deep"] and site.id.split(":")[4]=="0" and game.area.road_distance(home)>95 and not site.has("trail"):
   site.trail=preload("res://scripts/game_trail.gd").new()
   site.trail.lay(game.area,home,site.roll)
   game.area.add_child(site.trail)
  var actor=Animal.new();actor.setup(spec);actor.position=home;game.area.actors.add_child(actor);actor.reset_physics_interpolation()
  var e: Dictionary={"id":site.id,"pack":site.pack,"roll":site.roll,"actor":actor,"home":home,"wild":true,"cover":site.cover,"defensive":spec.aggression=="defensive","hostile":spec.damage>0 and spec.aggression!="defensive","retreat":0.0,"warning":0.0,"defend":0.0,"role":site.key,"random":false,"encounter":"","state":"idle","left":.5+site.roll%17*.1,"goal":home,"stagger":0.0,"cool":.5,"seq":0,"start":home,"duration":1.0,"aware":false}
  alive[site.id]=e
  actor.clock=site.roll%8
  if e.hostile:game.enemies.append(e)
 metrics.peak=maxi(metrics.peak,alive.size());metrics.stream_us+=Time.get_ticks_usec()-start
func tick(dt: float) -> void:
 if not enabled or not game.started or game.menu_open or game.fallen or game.tactical.active or sites.is_empty():return
 clock-=dt;sound_wait-=dt
 if clock<=0:clock=.3;refresh()
 var start:=Time.get_ticks_usec()
 var anim:=0
 if sampled_at.distance_to(game.hero.position)>6:
  sampled_at=game.hero.position;hero_gap=game.area.road_distance(sampled_at)
 for e in alive.values():
  var a=e.actor
  var dist: float=a.position.distance_to(game.hero.position)
  if dist>810:continue
  e.left-=dt;e.cool-=dt;e.stagger=maxf(0,e.stagger-dt)
  a.paused=false;a.moving=false;a.attacking=false
  if e.defensive and not e.hostile and game.target!=a and game.enemies.has(e):game.enemies.erase(e)
  var pose: String=defense(e,dist,dt) if e.defensive else threat(e,dist,dt) if e.hostile else peaceful(e,dist,dt)
  var height:=0.0
  if e.state=="flight":height=sin(PI*clampf(1-e.left/e.duration,0,1))*a.profile.flight
  var before:=Time.get_ticks_usec()
  a.animate(pose,a.face,dt,height,1-e.left/a.profile.windup if a.attacking else -1)
  anim+=Time.get_ticks_usec()-before
 metrics.frames+=1;metrics.animation_us+=anim;metrics.physics_us+=Time.get_ticks_usec()-start-anim
func call_sound(e: Dictionary) -> void:
 if sound_wait>0 or e.actor.position.distance_to(game.hero.position)>440:return
 sound_wait=8+e.roll%9
 game.play_sound("fauna_"+e.actor.profile.audio)
func walk(e: Dictionary,to: Vector2,speed: float,dt: float) -> bool:
 var a=e.actor
 if a.position.distance_to(to)<3:return false
 var heading: Vector2=a.position.direction_to(to)
 for offset in [0.0,.66,-.66,1.25,-1.25]:
  var dir:=heading.rotated(offset)
  var next: Vector2=a.position+dir*minf(speed*dt,a.position.distance_to(to))
  if not game.area.clear(next,10) or next.distance_to(e.home)>a.profile.leash+6:continue
  if e.get("road_at",Vector2.INF).distance_to(next)>8:
   var gap: float=game.area.road_distance(next)
   var limit:=minf(Habitat.setback(e.role)*.63,78)
   if e.role=="crow":limit=0
   if gap<limit and gap<game.area.road_distance(a.position):continue
   e.road_at=next
  a.face=dir;a.position=next;a.moving=true
  return true
 return false
func destination(e: Dictionary,away:=Vector2.ZERO) -> Vector2:
 var a=e.actor
 var spec: Dictionary=a.profile
 e.seq+=1
 var best: Vector2=e.home
 var score:=-INF
 for i in 9:
  var angle: float=fmod(e.roll*.015+(e.seq+i)*2.39996,TAU)
  var at: Vector2=e.home+Vector2.from_angle(angle)*spec.territory*(.55+.4*sin(e.seq+i))
  if away!=Vector2.ZERO:
   at=a.position+away.rotated(0 if not i else (1 if i%2 else -1)*(.32+i*.21))*minf(spec.leash*.72,170.0)*(.98-i*.089)
  if at.distance_to(e.home)>spec.leash-10 or at.distance_to(a.position)<22:continue
  if not game.area.clear(at,14) or not game.area.line_clear(a.position,at):continue
  var limit:=Habitat.setback(e.role)*.78
  if game.area.road_distance(at)<limit:continue
  if not spec.flight and game.area.road_distance(at.lerp(a.position,.5))<limit*.76:continue
  var rank:=Habitat.quality(at,e.cover,e.role)
  if away!=Vector2.ZERO:rank+=(at-a.position).dot(away)*.81
  if rank>score:best=at;score=rank
 if score==-INF and away!=Vector2.ZERO:
  # Confined yards and dense brush may have room only for a short sidestep.
  for j in 12:
   var at: Vector2=a.position+away.rotated((1 if j%2 else -1)*ceilf(j*.5)*PI/6)*32
   if at.distance_to(e.home)>spec.leash-4 or not game.area.clear(at,11):continue
   if game.area.line_clear(a.position,at) and game.area.road_distance(at)>=Habitat.setback(e.role)*.7:return at
 return best
func wander(e: Dictionary,dt: float) -> String:
 var a=e.actor
 var k: String=e.role
 if e.left<=0:
  if e.state=="wander":
   e.state="feed" if e.seq%3 else "idle"
   e.left=.42 if k=="rat" else 1.1+(e.roll+e.seq)%5*.61
   if a.profile.audio in ["rook","chirp"]:call_sound(e)
  else:
   e.goal=destination(e)
   if k in ["raven","songbird","finch","crow"] and e.seq%3==0 and fly(e):return "fly"
   e.state="wander";e.left=3.0
 if e.state=="wander":
  var speed: float=a.profile.speed*(.81 if k in ["squirrel","rat","rabbit"] else .34)
  if walk(e,e.goal,speed,dt):return "walk"
  e.left=0
 return "feed" if e.state=="feed" else "idle"
func fly(e: Dictionary) -> bool:
 var a=e.actor
 var dist: float=a.position.distance_to(e.goal)
 if dist<25 or dist>218 or not game.area.clear(e.goal,10) or not game.area.line_clear(a.position,e.goal):return false
 e.state="flight";e.start=a.position;e.duration=dist/192.0+.26;e.left=e.duration
 a.face=a.position.direction_to(e.goal);metrics.flights+=1
 call_sound(e)
 return true
func peaceful(e: Dictionary,dist: float,dt: float) -> String:
 var a=e.actor
 var spec: Dictionary=a.profile
 if e.state=="flight":
  var t:=clampf(1-e.left/e.duration,0,1)
  a.position=e.start.lerp(e.goal,smoothstep(0,1,t))
  if t>=1:
   e.state="perch";e.left=1.6;e.cool=1.9;metrics.landings+=1
  return "fly"
 if e.state=="alert":
  if e.left>0:return "alert"
  e.state="flee";e.left=1.3
  if spec.flight>0 and (spec.flight>36 or e.seq%2==0) and fly(e):return "fly"
 if e.state=="flee":
  if e.left>0 and walk(e,e.goal,spec.speed,dt):return "run"
  e.state="idle";e.left=.6;e.cool=1.2
 if e.cool<=0:
  e.cool=.18
  var danger: Vector2=game.hero.position
  var radius: float=spec.detect+(50 if game.attack_clock>=0 else 0)
  for other in alive.values():
   if not other.hostile:continue
   var gap: float=a.position.distance_to(other.actor.position)
   if gap<164 and gap<dist:dist=gap;danger=other.actor.position;radius=164
  if dist<radius and game.area.line_clear(a.position,danger):
   e.state="alert";e.left=.32 if e.role=="deer" else .09
   e.goal=destination(e,danger.direction_to(a.position))
   return "alert"
 return wander(e,dt)
func defense(e: Dictionary,dist: float,dt: float) -> String:
 var a=e.actor
 e.warning-=dt
 if e.retreat>0:
  e.retreat-=dt
  if walk(e,e.goal,a.profile.speed,dt):return "run"
  e.retreat=0;e.state="idle";e.left=1.4
 if not e.hostile:
  if e.role=="buck" and dist<85 and e.warning<=0 and game.area.line_clear(a.position,game.hero.position):
   e.warning=5;e.left=.75;e.state="warn";a.face=a.position.direction_to(game.hero.position)
  if e.state=="warn" and e.left>0:return "alert"
  return wander(e,dt)
 e.defend-=dt
 if e.defend<=0 or game.hero.position.distance_to(e.home)>a.profile.leash or e.state=="recover" or hero_gap<42:
  if game.engaged_target==a or game.target==a:game.stop_auto_attack()
  game.enemies.erase(e)
  e.hostile=false;e.aware=false;e.retreat=1.6;e.state="flee"
  e.goal=destination(e,game.hero.position.direction_to(a.position))
  return "run"
 return threat(e,dist,dt)

func threat(e: Dictionary,dist: float,dt: float) -> String:
 var a=e.actor
 var s: Dictionary=a.profile
 var hero: Vector2=game.hero.position
 var sight: bool=dist<maxf(s.detect,s.reach+15) and game.area.line_clear(a.position,hero)
 if e.stagger>0:return "hurt"
 if e.has("repel_until") and e.repel_until>game.civilians.data.clock:
  return "run" if walk(e,e.goal,s.speed,dt) else "alert"
 if (e.role in ["wolf","bear"] and dist<365 and hero_gap<69) or hero.distance_to(e.home)>s.leash or a.position.distance_to(e.home)>s.leash:
  if e.state in ["alert","chase","strike","recover"] or e.aware:e.state="return";e.aware=false
  elif e.state!="return":return wander(e,dt)
 if e.state=="return":
  if a.position.distance_to(e.home)<20:e.state="idle";e.left=1.3;e.cool=1.3
  elif walk(e,e.home,s.speed*.8,dt):return "run"
  return "idle"
 if e.state=="strike":
  if e.left>0:a.attacking=true;return "attack"
  if sight and dist<s.reach+12 and a.face.dot(a.position.direction_to(hero))>-.05:game.damage_hero(s.damage)
  e.state="recover";e.left=s.windup+.42
 if e.state=="recover":
  if e.left>0:return "idle"
  e.state="chase"
 if e.state=="chase":
  if dist<=s.reach and sight:
   e.state="strike";e.left=s.windup;a.face=a.position.direction_to(hero);a.attacking=true
   return "attack"
  return "run" if walk(e,hero,s.speed,dt) else "alert"
 if e.state=="alert":
  a.face=a.position.direction_to(hero)
  if e.left<=0:
   if dist>s.detect and not e.aware:e.state="return"
   elif s.aggression!="territorial" or dist<111 or e.aware:e.state="chase"
  return "alert"
 if e.aware or (e.cool<=0 and dist<s.detect and sight):
  e.state="alert";e.left=.97 if s.id=="bear" else .39;metrics.alerts+=1;call_sound(e)
  if s.aggression=="pack":
   for mate in alive.values():
    if mate.pack==e.pack and mate.role=="wolf" and mate.actor.position.distance_to(a.position)<220:mate.aware=true
  return "alert"
 return wander(e,dt)
func defeat(e: Dictionary) -> void:
 var a=e.actor
 var spec: Dictionary=a.profile
 if game.target==a or game.engaged_target==a:game.stop_auto_attack()
 game.enemies.erase(e);alive.erase(e.id);a.begin_death()
 if game.campaign.award(e.id,spec.xp,0):
  game.campaign.add_loot(e.id,spec.loot[0],game.area.area_id,game.safe_loot_position(a.position))
  if spec.loot.size()>1 and e.roll%4==0:
   game.campaign.add_loot(e.id+":rare",spec.loot[1],game.area.area_id,game.safe_loot_position(a.position+Vector2(36,0)))
  game.overlay.notify("%s · +%d XP · Materials nearby"%[spec.name,spec.xp])
  game.refresh_stats();game.persist()
