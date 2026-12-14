extends RefCounted
## Version 1 contract: canonical unsigned 64-bit hex, exact integer arithmetic.
const VERSION=1
static func canonical(code: String) -> String:
	code=code.strip_edges()
	if code.is_empty():
		return "0x"+Crypto.new().generate_random_bytes(8).hex_encode()
	if code.begins_with("-") and code.substr(1).is_valid_int(): return ""
	if code.begins_with("0x"):
		var digits:=code.substr(2).to_lower()
		if digits.length()>16 or digits.is_empty() or not digits.is_valid_hex_number(): return ""
		return "0x"+digits.lpad(16,"0")
	if code.is_valid_int() and not code.begins_with("-"):
		var hi: int=0;var lo: int=0
		for digit in code.trim_prefix("+"):
			var next: int=lo*10+int(digit);lo=next&0xffffffff;hi=hi*10+(next>>32)
			if hi>0xffffffff: return ""
		return "0x%08x%08x"%[hi,lo]
	# Case-sensitive UTF-8 after trimming edge whitespace; SHA-256 first 64 bits.
	return "0x"+code.sha256_text().substr(0,16)

static func word(seed: String,region: String,category: String,key: String) -> int:
	return ("WE04B/1|"+seed+"|"+region+"|"+category+"|"+key).sha256_text().substr(0,8).hex_to_int()

class Stream:
	var state: int
	func _init(value: int) -> void: state=value if value!=0 else 0x6d2b79f5
	func next() -> int:
		state=(state^(state<<13))&0xffffffff;state=(state^(state>>17))&0xffffffff;state=(state^(state<<5))&0xffffffff
		return state
	func between(low: int,high: int) -> int: return low+next()%(high-low+1)

static func stream(seed: String,region: String,category: String,key: String="") -> Stream:
	return Stream.new(word(seed,region,category,key))
