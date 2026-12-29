class_name LevelCodec
extends RefCounted
## Encodes levels as short shareable text codes ("CS1:" + base64 JSON).

const PREFIX := "CS1:"


static func encode(level: LevelData) -> String:
	var d: Dictionary = level.to_dict()
	d["v"] = 1
	var json: String = JSON.stringify(d)
	return PREFIX + Marshalls.raw_to_base64(json.to_utf8_buffer())


## Returns the decoded level, or null if the code is not a valid level code.
static func decode(code: String) -> LevelData:
	var text: String = code.strip_edges()
	text = text.replace("\n", "").replace("\r", "").replace("\t", "").replace(" ", "")
	if not text.begins_with(PREFIX):
		return null
	var b64: String = text.substr(PREFIX.length())
	if b64 == "":
		return null
	var raw: PackedByteArray = Marshalls.base64_to_raw(b64)
	if raw.is_empty():
		return null
	var json_text: String = raw.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(json_text) != OK:
		return null
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return null
	var d: Dictionary = parsed
	if not (d.get("bottles", null) is Array):
		return null
	var ld: LevelData = LevelData.from_dict(d)
	if ld.bottles.is_empty():
		return null
	return ld
