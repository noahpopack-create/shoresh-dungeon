extends RefCounted
## Gives the game's own Steam entry its cover art (Steam Deck and Windows). Never replaces art that is already there.
static func install(roots := []) -> int:
	if roots.is_empty():
		if OS.get_name() == "Windows":
			for v in ["ProgramFiles(x86)", "ProgramFiles"]: roots.append(OS.get_environment(v).replace("\\", "/") + "/Steam")
		else: roots = [OS.get_environment("HOME") + "/.local/share/Steam", OS.get_environment("HOME") + "/.steam/steam"]
	var n := 0
	for r in roots:
		var users := DirAccess.get_directories_at(r + "/userdata") if DirAccess.dir_exists_absolute(r + "/userdata") else PackedStringArray()
		for u in users:
			var cfg: String = r + "/userdata/" + u + "/config"
			if FileAccess.file_exists(cfg + "/shortcuts.vdf"):
				for id in find_ids(FileAccess.get_file_as_bytes(cfg + "/shortcuts.vdf")): n += _put(cfg + "/grid", id)
	return n
## Steam's list of added games is binary: each entry has "appid" (4 bytes), then its name and program.
static func find_ids(d: PackedByteArray) -> Array:
	var ids := []; var hex := d.hex_encode().to_lower(); var mark := "026170706964" + "00"; var at := hex.find(mark)
	if at < 0: mark = "024170704964" + "00"; at = hex.find(mark)
	while at >= 0:
		var next := hex.find(mark, at + 14); var low := hex.substr(at, (next if next > 0 else hex.length()) - at)
		if at % 2 == 0 and (low.contains("Shoresh Dungeon".to_utf8_buffer().hex_encode()) or low.contains("ShoreshDungeon".to_utf8_buffer().hex_encode())): ids.append(d.decode_u32(at / 2 + 7))
		at = next
	return ids
static func _put(dir: String, id: int) -> int:
	var n := 0; DirAccess.make_dir_recursive_absolute(dir)
	for a in [["tall", "p"], ["wide", ""], ["banner", "_hero"], ["logo", "_logo"]]:
		var base := "%s/%d%s" % [dir, id, a[1]]
		if FileAccess.file_exists(base + ".png") or FileAccess.file_exists(base + ".jpg"): continue
		if (load("res://game/steam/%s.png" % a[0]) as Texture2D).get_image().save_png(base + ".png") == OK: n += 1
	return n
