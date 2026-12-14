extends RefCounted
const Seed=preload("res://scripts/world_seed.gd")
static func definitions(campaign: Dictionary,city:=false) -> Array:
	var specs: Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/life01_npcs.json")).npcs
	if city: specs.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/city_npcs.json")))
	var world: Dictionary=campaign.get("world",{})
	for spec in specs:
		spec.stable_id="life01:"+spec.id
		spec.home_location=spec.stops[0].pos.duplicate();spec.routine="repeat";spec.persistence="campaign"
		if spec.get("procedural_destination",false) and world.get("version")==1:
			var layout: Dictionary=world.regions[spec.region]
			var candidates: Array=layout.pois.filter(func(p):return p.template in ["shrine","ruin","camp","shelter"])
			if not candidates.is_empty():
				var index:=Seed.word(world.seed,spec.region,"life01-destinations",spec.id)%candidates.size()
				var poi: Dictionary=candidates[index]
				spec.stops[1].pos=poi.pos.duplicate();spec.stops[1].name=poi.name
				spec.stable_id+="|"+world.seed+"|"+poi.id
	return specs
