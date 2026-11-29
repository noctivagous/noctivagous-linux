extends SceneTree

# Spike proof: parse real pages through the lexbor binding, then
# recount the mirrored data tree entirely from GDScript and
# require both counts to agree exactly.

var failures: int = 0


func recount(node: Dictionary, depth: int, acc: Dictionary) -> void:
	acc["total"] = int(acc["total"]) + 1
	if depth > int(acc["max_depth"]):
		acc["max_depth"] = depth
	var tag: String = str(node.get("tag", "#other"))
	if tag == "#text":
		acc["texts"] = int(acc["texts"]) + 1
	elif tag == "#comment":
		acc["comments"] = int(acc["comments"]) + 1
	elif tag == "#other":
		acc["others"] = int(acc["others"]) + 1
	else:
		acc["elements"] = int(acc["elements"]) + 1
	var children: Array = node.get("children", [])
	for child in children:
		recount(child, depth + 1, acc)


func check_page(path: String) -> void:
	var html: String = FileAccess.get_file_as_string(path)
	var mirror: LexborMirror = LexborMirror.new()
	var result: Dictionary = mirror.parse(html)
	if not bool(result.get("ok", false)):
		print("FAIL ", path, " parse error: ", str(result.get("error", "?")))
		failures += 1
		return
	var stats: Dictionary = result["stats"]
	var acc: Dictionary = {
		"elements": 0, "texts": 0, "comments": 0,
		"others": 0, "total": 0, "max_depth": 0,
	}
	recount(result["tree"], 0, acc)
	var keys: Array = ["elements", "texts", "comments", "others", "total", "max_depth"]
	var match_all: bool = true
	for key in keys:
		if int(stats[key]) != int(acc[key]):
			match_all = false
	print("PAGE ", path, " bytes=", html.length(),
		" elements=", int(stats["elements"]),
		" texts=", int(stats["texts"]),
		" comments=", int(stats["comments"]),
		" total=", int(stats["total"]),
		" max_depth=", int(stats["max_depth"]),
		" distinct_tags=", (stats["tags"] as Dictionary).size(),
		" parse_ms=", int(result["ms"]),
		" recount_match=", match_all)
	if not match_all:
		failures += 1


func _init() -> void:
	check_page("res://example.html")
	check_page("res://w3.html")
	if failures == 0:
		print("SPIKE_OK")
	else:
		print("SPIKE_FAIL failures=", failures)
	quit()
