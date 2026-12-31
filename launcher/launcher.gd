extends Control
## Small program that stays on the Steam Deck or laptop. It checks the GitHub repo for a newer build,
## asks before updating, downloads and verifies it, then starts the game. Works offline once installed.
const DEFAULT_REPO := "noahpopack-create/shoresh-dungeon"
const DIR := "user://game/"
var base := ""; var info: Label; var note: Label; var fill: ColorRect; var track: ColorRect; var row: HBoxContainer
var req: HTTPRequest; var picked := -1; var btns := []; var cur := 0; var stick := false
signal chosen(i: int)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if FileAccess.file_exists("res://game/main.tscn") or ResourceLoader.exists("res://game/main.tscn"):
		if not "--launcher" in args: get_tree().change_scene_to_file.call_deferred("res://game/main.tscn"); return   # running from source
	set_anchors_preset(PRESET_FULL_RECT); _ui(); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var repo := DEFAULT_REPO; var cfg := OS.get_executable_path().get_base_dir() + "/repo.txt"
	if FileAccess.file_exists(cfg): repo = FileAccess.get_file_as_string(cfg).strip_edges()
	base = "https://raw.githubusercontent.com/%s/main/release/" % repo
	for a in args:
		if a.begins_with("--base="): base = a.substr(7)
	if not "--windowed" in args and not FileAccess.file_exists("user://windowed"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	req = HTTPRequest.new(); req.use_threads = true; add_child(req); await run()
func run() -> void:
	var have := _have()
	while true:
		info.text = "Checking for updates"; note.text = ""
		req.timeout = 8.0 if have.build > 0 else 20.0
		var r := await _fetch(base + "version.json?t=%d" % int(Time.get_unix_time_from_system())); var m = JSON.parse_string(r[1].get_string_from_utf8()) if r[0] else null
		if not (m is Dictionary and m.has("build") and m.has("sha256")):
			if have.build > 0: info.text = "Offline. Starting version " + have.version; await get_tree().create_timer(0.8).timeout; if start(): return
			info.text = "Can't reach the game download"; note.text = "Check the Wi-Fi. If it's working, make sure the GitHub repo is public."
			if await choose(["Try again", "Quit"]) == 1: get_tree().quit(); return
			continue
		if int(m.build) <= have.build:
			info.text = "Up to date"; if start(): return
			have.build = 0
		if have.build > 0:
			info.text = "Version %s is out. Update now?" % m.version; note.text = "You have %s.   %.0f MB\n%s" % [have.version, float(m.size) / 1048576.0, str(m.get("notes", ""))]
			if await choose(["Update", "Not now"]) == 1:
				if start(): return
		if await fetch(m):
			if start(): return
			info.text = "The new version didn't open"
		note.text = "Your saved progress is safe."
		var opts := ["Try again", "Play the old version", "Quit"] if _have().build > 0 else ["Try again", "Quit"]; var c := await choose(opts)
		if opts[c] == "Quit": get_tree().quit(); return
		if c == 1 and start(): return
		have = _have()
func _have() -> Dictionary:
	if FileAccess.file_exists(DIR + "installed.json") and FileAccess.file_exists(DIR + "game.pck"):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + "installed.json"))
		if d is Dictionary and d.has("build"): d.build = int(d.build); return d
	# first start from a downloaded folder: use the copy of the game that came with it
	var here := OS.get_executable_path().get_base_dir() + "/"
	if FileAccess.file_exists(here + "game.pck") and FileAccess.file_exists(here + "version.json"):
		var v = JSON.parse_string(FileAccess.get_file_as_string(here + "version.json"))
		if v is Dictionary and v.has("build") and FileAccess.get_sha256(here + "game.pck") == str(v.sha256) and DirAccess.copy_absolute(here + "game.pck", ProjectSettings.globalize_path(DIR + "game.pck")) == OK:
			var f := FileAccess.open(DIR + "installed.json", FileAccess.WRITE); f.store_string(JSON.stringify({"build":int(v.build),"version":str(v.version)})); f.close(); return {"build":int(v.build),"version":str(v.version)}
	return {"build":0,"version":""}
func _fetch(url: String) -> Array:
	req.download_file = ""; if req.request(url) != OK: return [false, PackedByteArray()]
	var r = await req.request_completed; return [r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200, r[3]]
func fetch(m: Dictionary) -> bool:
	info.text = "Downloading version " + str(m.version); track.visible = true; req.timeout = 0; var tmp := DIR + "new.pck"; req.download_file = tmp
	if req.request(base + "game.pck?b=%d" % int(m.build)) != OK: info.text = "The download didn't start"; track.visible = false; return false
	var done := [false, null]; req.request_completed.connect(func(a, b, _c, _d): done[0] = true; done[1] = [a, b], CONNECT_ONE_SHOT); var last := 0; var idle := 0.0
	while not done[0]:
		await get_tree().process_frame; var n := req.get_downloaded_bytes(); idle = 0.0 if n != last else idle + get_process_delta_time(); last = n
		fill.size.x = track.size.x * clampf(float(n) / float(m.size), 0, 1); note.text = "%.1f of %.1f MB" % [n / 1048576.0, float(m.size) / 1048576.0]
		if idle > 30: req.cancel_request(); break
	track.visible = false; req.download_file = ""
	if done[1] == null or done[1][0] != HTTPRequest.RESULT_SUCCESS or done[1][1] != 200: info.text = "The download stopped"; return false
	if FileAccess.get_sha256(tmp) != str(m.sha256).to_lower(): info.text = "The download was damaged"; return false
	var g := func(p): return ProjectSettings.globalize_path(DIR + p)
	DirAccess.rename_absolute(g.call("new.pck"), g.call("game.pck"))
	var f := FileAccess.open(DIR + "installed.json", FileAccess.WRITE); f.store_string(JSON.stringify({"build":int(m.build),"version":str(m.version)})); f.close(); return true
func start() -> bool:
	if not ProjectSettings.load_resource_pack(DIR + "game.pck", true) or not ResourceLoader.exists("res://game/main.tscn"): return false
	return get_tree().change_scene_to_file("res://game/main.tscn") == OK

func _ui() -> void:
	RenderingServer.set_default_clear_color(Color("#141226")); var bk := TextureRect.new(); bk.texture = load("res://launcher/back.png"); bk.texture_filter = TEXTURE_FILTER_NEAREST; bk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bk.size = Vector2(1280, 800); bk.modulate = Color(0.34, 0.34, 0.4); add_child(bk)
	var ic := TextureRect.new(); ic.texture = load("res://launcher/icon.png"); ic.position = Vector2(512, 84); ic.size = Vector2(256, 256); ic.texture_filter = TEXTURE_FILTER_NEAREST; add_child(ic)
	_lab("Shoresh Dungeon", 360, 64, "#ffc84f"); info = _lab("", 450, 36, "#fff4d6"); note = _lab("", 506, 24, "#cbab82"); note.size.y = 90
	track = ColorRect.new(); track.color = Color("#34305c"); track.position = Vector2(340, 610); track.size = Vector2(600, 20); track.visible = false; add_child(track); fill = ColorRect.new(); fill.color = Color("#ee8f2c"); fill.size = Vector2(0, 20); track.add_child(fill)
	row = HBoxContainer.new(); row.position = Vector2(0, 640); row.size = Vector2(1280, 80); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 24); add_child(row)
func _lab(x: String, y: float, z: int, c: String) -> Label:
	var l := Label.new(); l.text = x; l.position = Vector2(140, y); l.size = Vector2(1000, 60); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_size_override("font_size", z); l.add_theme_color_override("font_color", Color(c)); l.add_theme_color_override("font_outline_color", Color("#141226")); l.add_theme_constant_override("outline_size", 10); add_child(l); return l
func choose(o: Array) -> int:
	btns.clear(); cur = 0
	for i in o.size(): var b := Button.new(); b.text = "  %s  " % o[i]; b.custom_minimum_size = Vector2(240, 72); b.add_theme_font_size_override("font_size", 30); b.focus_mode = FOCUS_NONE; b.pressed.connect(func(): chosen.emit(i)); row.add_child(b); btns.append(b)
	_mark(); var c: int = await chosen
	for b in btns: b.queue_free()
	btns.clear(); return c
func _mark() -> void:
	for i in btns.size(): btns[i].modulate = Color.WHITE if i == cur else Color(0.5, 0.5, 0.6)
func _input(e: InputEvent) -> void:
	if btns.is_empty(): return
	var d := 0; var ok := false
	if e is InputEventJoypadButton and e.pressed: d = int(e.button_index == JOY_BUTTON_DPAD_RIGHT) - int(e.button_index == JOY_BUTTON_DPAD_LEFT); ok = e.button_index == JOY_BUTTON_A
	elif e is InputEventKey and e.pressed: d = int(e.keycode == KEY_RIGHT) - int(e.keycode == KEY_LEFT); ok = e.keycode in [KEY_ENTER, KEY_SPACE]
	elif e is InputEventJoypadMotion and e.axis == JOY_AXIS_LEFT_X:
		if absf(e.axis_value) > 0.6 and not stick: stick = true; d = int(signf(e.axis_value))
		elif absf(e.axis_value) < 0.3: stick = false
	if d: cur = posmod(cur + d, btns.size()); _mark()
	if ok: chosen.emit(cur)
