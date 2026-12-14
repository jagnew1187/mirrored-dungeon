extends RefCounted
## Additive save state; never migrates or changes the campaign's main version.
static func number(value: Variant,fallback: float,low: float,high: float) -> float:
	return clampf(float(value),low,high) if (value is int or value is float) and is_finite(float(value)) else fallback
static func position(value: Variant,fallback: Vector2) -> Vector2:
	if value is Array and value.size()==2 and (value[0] is int or value[0] is float) and (value[1] is int or value[1] is float):
		if is_finite(float(value[0])) and is_finite(float(value[1])) and absf(float(value[0]))<20000 and absf(float(value[1]))<20000: return Vector2(value[0],value[1])
	return fallback
static func normalize(raw: Variant) -> Dictionary:
	var data: Dictionary=raw.duplicate(true) if raw is Dictionary else {}
	data.version=1;data.clock=number(data.get("clock"),0,0,1000000000)
	for key in ["npcs","rumors","encounters"]:
		if not data.get(key) is Dictionary: data[key]={}
	return data
static func npc(raw: Variant,spec: Dictionary) -> Dictionary:
	var data: Dictionary=raw if raw is Dictionary else {}
	var p:=position(data.get("pos"),Vector2(spec.stops[0].pos[0],spec.stops[0].pos[1]))
	return {"pos":[p.x,p.y],"stop":int(number(data.get("stop"),0,0,spec.stops.size()-1)),"wait":number(data.get("wait"),float(spec.stops[0].duration),0,120),"met":data.get("met",false)==true,"visits":int(number(data.get("visits"),0,0,1000000)),"relocation":str(data.get("relocation","")).left(80)}
