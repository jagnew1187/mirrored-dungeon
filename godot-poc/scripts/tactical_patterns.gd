extends RefCounted
## Reusable position-aware selection and committed geometry. No timers or damage here.
static func choose(distance: float, turn: int, last_quick: int, majors: int, data: Dictionary, context: Dictionary={}) -> String:
 # Scores are deterministic and contextual; repeated patterns lose priority.
 if majors==0: return "heavy" # Teach the readable committed attack first.
 var recent: Array=context.get("recent",[])
 var last: String=str(recent.back()) if not recent.is_empty() else ""
 var melee: bool=distance<=float(data.quick.range)
 var scores: Dictionary={"heavy":4.0,"tracking":1.0,"denial":2.0,"quick":-100.0}
 if distance>float(data.selection.retreat_distance): scores.tracking+=5
 if int(context.get("retreats",0))>=2: scores.tracking+=5
 if context.get("sidestepped",false): scores.tracking+=3
 if context.get("guarded",false): scores.denial+=3
 if context.get("stationary",false): scores.denial+=2
 if melee and turn-last_quick>=int(data.quick.cooldown_actions):
  scores.quick=7.0 if not context.get("guarded",false) else 3.0
 if int(context.get("hazards",0))>0:
  scores.denial=-100.0;scores.heavy+=3 # Use existing ground pressure, don't stack it.
 if last=="denial": scores.heavy+=2
 if last=="tracking" and melee: scores.quick+=2
 if last=="quick": scores.heavy+=2
 if not context.get("los",true): scores.quick=-100.0;scores.tracking+=2
 for choice in recent: scores[choice]-=2.5
 var selected:="heavy"
 for choice in ["heavy","tracking","denial","quick"]:
  if scores[choice]>scores[selected]: selected=choice
 return selected
static func polygon(origin: Vector2, direction: Vector2, data: Dictionary) -> PackedVector2Array:
 var side:=direction.orthogonal()*float(data.width)/2
 var end:=origin+direction*float(data.range)
 return PackedVector2Array([origin-direction*15-side*.3,origin-direction*15+side*.3,end+side,end-side])
