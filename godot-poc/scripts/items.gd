extends RefCounted
const ClassCatalog=preload("res://scripts/class_progression.gd")
## Stable IDs are serialized; display names and balance remain editable here.
const CAPACITY = 16
const STASH_CAPACITY = 40
static var ITEMS: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_registry.json"))
const SLOTS=["head","armor","hands","legs","feet","neck","ring1","accessory","weapon","offhand"]
const LABELS={"head":"Head","shoulders":"Shoulders","armor":"Chest","hands":"Hands","waist":"Waist","legs":"Legs","feet":"Feet","back":"Back","neck":"Neck","ring1":"Ring","ring2":"Ring 2","accessory":"Accessory","trinket2":"Trinket 2","weapon":"Main Hand","offhand":"Offhand"}
const RARITIES=["Common","Uncommon","Rare","Epic","Legendary"]
const STARTER = {"knight":"sword","mage":"staff","rogue":"daggers"}
const UPGRADE = {"knight":"steel_sword","mage":"ash_staff","rogue":"fine_daggers"}
const FALSE_MARK="counterfeit_people_mark"
const MARK_HOOKS={
	"false_prosperity":"False Prosperity",
	"missing_mint":"The Missing Mint",
	"merchants_loss":"A Merchant's Loss",
	"marks_of_rebellion":"Marks of Rebellion"
}
const FINDS={
	"salt":{"claim":"econ01a:salt-invoice:v1","hook":"merchants_loss","text":"A coin slips from a salt invoice. The wheat leans sideways. Someone has written ‘short again’ beside the total."},
	"wood":{"claim":"econ01a:pilgrim-pocket:v1","hook":"missing_mint","text":"A folded scrap under the provisions holds a dull coin. Its rim bears a second, crooked impression."},
	"road":{"claim":"econ01a:outlaw-purse:v1","hook":"marks_of_rebellion","text":"An empty toll purse lies among the bedrolls. One bent wheat coin is stitched inside the lining."}
}
const COLLECTOR_CLAIM="econ01a:sol-samples:v1"
static var SHOP: Array=ITEMS.keys().filter(func(id):return ITEMS[id].get("trade_good",true) and not ITEMS[id].get("legacy",false) and id not in ["sword","staff","daggers","coat","charm","enforcer_seal","pilgrim_cloak"])
const VENDORS={
	"camp":{"name":"Vigil · Quartermaster Iva","stock":["small_red","red","small_blue","blue","tonic","loaf","boots","padded_coat"]},
	"oren":{"name":"Oren’s Smithy","stock":["steel_sword","ash_staff","fine_daggers","padded_coat","boots","iron_sallet","linen_cowl","scout_mask"]},
	"general":{"name":"Tilda · General Goods","stock":["small_red","red","small_blue","blue","tonic","loaf","boots"]},
	"anja":{"name":"Anja’s Bakery","stock":["loaf"]},
	"travel":{"name":"Tomas · Road Goods","stock":["small_red","small_blue","tonic","boots"]}
}
static func stock(shop: String) -> Array:
	if not VENDORS.has(shop): return []
	# Keep Vigil's full legacy equipment catalogue behind the supplies.
	var ids: Array=VENDORS[shop].stock.duplicate()
	if shop=="camp":
		for id in SHOP:
			if not ids.has(id): ids.append(id)
	return ids

static func price(id: String,buying: bool) -> int:
	return int(ITEMS[id].get("buy_marks" if buying else "sell_marks",ITEMS[id].value*(6 if buying else 3)))

# All legacy prices and quest rewards keep their original units.
const COIN_BASE=100
const COPPER_PER_PEOPLE=COIN_BASE*COIN_BASE
static func proceeds_copper(id: String) -> int:
	return int(ITEMS[id].get("sell_copper",price(id,false)*COPPER_PER_PEOPLE))

static func sale_label(id: String, compact:=false) -> String:
	if ITEMS[id].has("sell_copper"):
		var n:=proceeds_copper(id)
		return str(n)+(" C" if compact else (" Copper Mark" if n==1 else " Copper Marks")+" of the People")
	return marks(price(id,false),compact)

static func marks(units: int,compact:=false) -> String:
	@warning_ignore("integer_division")
	var royal:=units/3
	var small:=units%3
	var parts:=PackedStringArray()
	if royal>0 or small==0: parts.append(str(royal)+(" K" if compact else " Kingdom Mark"+("" if royal==1 else "s")))
	if small>0: parts.append(str(small)+(" P" if compact else " People's Mark"+("" if small==1 else "s")))
	return " · ".join(parts)

const LOOT = ["tonic","padded_coat","boots"]

static func allowed(id: String, kind: String) -> bool:
	return ITEMS.has(id) and (ITEMS[id].classes.is_empty() or ITEMS[id].classes.any(func(tag):return tag in ClassCatalog.CLASSES.get(kind,{}).get("equipment_permissions",{}).get("class_tags",[])))

static func add(bag: Array, id: String, capacity: int) -> bool:
	if not ITEMS.has(id): return false
	var limit: int=ITEMS[id].get("stack",1)
	for entry in bag:
		if entry.id==id and entry.count<limit: entry.count+=1;return true
	if bag.size()>=capacity: return false
	bag.append({"id":id,"count":1});return true

static func remove(bag: Array, index: int) -> bool:
	if index<0 or index>=bag.size(): return false
	bag[index].count-=1
	if bag[index].count==0: bag.remove_at(index)
	return true

static func valid_bag(raw: Variant, capacity: int) -> bool:
	if not raw is Array or raw.size()>capacity: return false
	for entry in raw:
		if not entry is Dictionary or not ITEMS.has(entry.get("id","")): return false
		var count: Variant=entry.get("count",0)
		if not (count is int or count is float) or count!=int(count) or count<1 or count>ITEMS[entry.id].get("stack",1): return false
	return true
