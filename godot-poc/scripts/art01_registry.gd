extends RefCounted
## Presentation metadata only; never modifies campaign or generator state.
static var entries: Dictionary={}
static func all() -> Dictionary:
	if entries.is_empty(): entries=JSON.parse_string(FileAccess.get_file_as_string("res://data/art01_props.json")).props
	return entries
static func get_prop(id: String) -> Dictionary:
	return all()[id]
static func make(j: Dictionary) -> Node2D:
	var item:=Node2D.new()
	item.set_script(load("res://scripts/prop.gd"))
	item.kind=j.kind;item.position=j.pos;item.footprint=j.size;item.title=j.label;item.tint=j.color
	item.art_id=j.get("art_id","");item.set_meta("world_id",j.get("id","authored:%s:%s"%[j.kind,j.pos]))
	if j.has("road_exception"): item.set_meta("road_exception",j.road_exception)
	return item
