extends RefCounted
## Versioned cosmetic overlay. No shared RNG, collision, rewards or save fields.
const Registry=preload("res://scripts/art01_registry.gd")
const Seed=preload("res://scripts/world_seed.gd")
const GROUPS={
	"cross":[["offering_rocks",-35,5],["offering_rocks",36,2],["shrub",-58,-10],["shrub",54,-7]],
	"shrine":[["stone_altar",125,25],["standing_stone",72,-10],["offering_rocks",44,12],["shrub",-46,-20]],
	"camp":[["campfire",-78,57],["bedroll_supplies",76,48],["crate",99,-6],["supply_bundle",-91,-12]],
	"ruin":[["standing_stone",-84,-20],["grave_marker",75,-12],["rubble_pile",-65,20],["crate",88,25]]
}
static func add(out: Array,id: String,asset: String,p: Vector2,extent: Vector2) -> void:
	if not Rect2(Vector2(100,100),extent-Vector2(200,200)).has_point(p): return
	var spec:=Registry.get_prop(asset)
	for prior in out:
		if p.distance_to(prior.pos)<maxf(spec.minimum_spacing,Registry.get_prop(prior.art_id).minimum_spacing): return
	out.append({"id":"art01:v1:"+id,"art_id":asset,"kind":"art01","pos":p,"size":Vector2(spec.footprint[0],spec.footprint[1]),"solid":false,"label":"","color":Color.WHITE})
static func group(out: Array,id: String,kind: String,p: Vector2,extent: Vector2,mirror:=1) -> void:
	for i in range(GROUPS[kind].size()):
		var part: Array=GROUPS[kind][i]
		add(out,id+":"+str(i),part[0],p+Vector2(part[1]*mirror,part[2]),extent)
static func records(region: String,extent: Vector2,layout: Dictionary={}) -> Array:
	var out: Array=[]
	if region=="road":
		group(out,region+":cross","cross",Vector2(650,560),extent)
		add(out,region+":hedge","shrub",Vector2(747,536),extent)
		add(out,region+":mill-wagon","broken_wagon",Vector2(2450,610),extent)
		add(out,region+":mill-barrel","barrel",Vector2(2505,566),extent)
		add(out,region+":camp-tent","camp_tent",Vector2(940,1320),extent)
		group(out,region+":camp","camp",Vector2(940,1320),extent)
	else:
		group(out,region+":shrine","shrine",Vector2(860,1080),extent)
		add(out,region+":stores","supply_bundle",Vector2(2090,504),extent)
		add(out,region+":stores2","crate",Vector2(2056,510),extent)
		add(out,region+":ivy","shrub",Vector2(2120,474),extent)
		add(out,region+":ivy2","shrub",Vector2(2390,479),extent)
		out.append({"kind":"wall","id":"world01:watch-breach","pos":Vector2(2040,457),"size":Vector2(190,26),"solid":false,"label":"","color":Color.WHITE,"art_id":""})
	return out

static func dress(sites:RefCounted,extent:Vector2) -> Array:
	var out:Array=[]
	for j in sites.buildings:
		var p:Vector2=j.pos
		match j.template:
			"camp": group(out,j.id,"camp",p,extent)
			"shelter": add(out,j.id+":roll","bedroll_supplies",p+Vector2(80,20),extent)
			"outlaw":
				add(out,j.id+":fire","campfire",p+Vector2(80,54),extent)
				add(out,j.id+":loot","crate",p-Vector2(83,0),extent)
			"ruin": group(out,j.id,"ruin",p,extent)
			"shrine": group(out,j.id,"shrine",p,extent)
	return out.filter(func(j):return not sites.crosses(Rect2(j.pos-j.size/2,j.size).grow(36),sites.lanes))
