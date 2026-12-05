extends RefCounted
## Ten visibility/LOS checks per second; no navigation or enemy acquisition search.
var game: Node
var elapsed:=0.0
var actor: Node2D
var age:=0.0
var checks:=0
var check_usec:=0
const INTERVAL:=0.1
const DELAY:=0.7
func reset() -> void:
 actor=null;age=0;elapsed=0
func visible_body(target: Node2D) -> bool:
 var transform: Transform2D=game.get_viewport().get_canvas_transform()
 # Opaque character core, rather than the transparent animation atlas or shadow.
 var a: Vector2=transform*(target.position+Vector2(-18,-72))
 var b: Vector2=transform*(target.position+Vector2(18,-12))
 var body:=Rect2(a,b-a)
 var safe: Rect2=game.presentation.safe_rect(game.get_viewport_rect().size)
 var clipped:=body.intersection(safe)
 if not clipped.has_area() or clipped.get_area()<body.get_area()*0.7: return false
 var pieces: Array[Rect2]=[clipped]
 # Subtract the union of visible HUD rectangles, including safe-area offsets.
 for cover in game.overlay.occlusion_rects():
  if game.overlay.target_label.text.is_empty() and cover==game.overlay.target_label.get_global_rect().grow(4): continue
  var remaining: Array[Rect2]=[]
  for piece in pieces:
   var overlap: Rect2=piece.intersection(cover)
   if not overlap.has_area(): remaining.append(piece);continue
   for part in [Rect2(piece.position,Vector2(piece.size.x,overlap.position.y-piece.position.y)),Rect2(Vector2(piece.position.x,overlap.end.y),Vector2(piece.size.x,piece.end.y-overlap.end.y)),Rect2(Vector2(piece.position.x,overlap.position.y),Vector2(overlap.position.x-piece.position.x,overlap.size.y)),Rect2(Vector2(overlap.end.x,overlap.position.y),Vector2(piece.end.x-overlap.end.x,overlap.size.y))]:
    if part.has_area(): remaining.append(part)
  pieces=remaining
 var area:=0.0
 for piece in pieces: area+=piece.get_area()
 return area>=body.get_area()*0.7
func update(delta: float) -> void:
 if not game.started or game.menu_open or game.fallen or game.tactical.active or not is_instance_valid(game.hero): reset();return
 elapsed+=delta
 if elapsed<INTERVAL: return
 var step:=elapsed;elapsed=0
 var began:=Time.get_ticks_usec()
 evaluate(step)
 check_usec+=Time.get_ticks_usec()-began;checks+=1
func evaluate(step: float) -> void:
 var config: Dictionary=game.tc_data.mirror_warden
 var reach: float=config.get("aggro_range",0.0)
 if reach<=0 or game.area.area_id!=config.area: reset();return
 for enemy in game.enemies:
  if enemy.get("combat_mode","")!="tactical" or not is_instance_valid(enemy.actor) or enemy.actor.health<=0: continue
  var distance: float=game.hero.position.distance_to(enemy.actor.position)
  if game.aggro_suppressed.has(enemy.encounter):
   if distance>reach+float(config.get("aggro_reset_margin",32)): game.aggro_suppressed.erase(enemy.encounter)
   else: reset();return
  if distance>reach or not game.area.line_clear(game.hero.position,enemy.actor.position): reset();return
  if not visible_body(enemy.actor): reset();return
  if actor!=enemy.actor:
   actor=enemy.actor;age=0
  else: age+=step
  if age>=DELAY:
   reset();game.tactical.begin(enemy)
  return
 reset()
