extends Control
## Drawing helpers, input and audio shared by every screen.
signal pressed(id: String)
const C := {"ink":"#1a1420","cream":"#fff4d6","gold":"#ffc84f","sand":"#cbab82","brown":"#4d3b42","dark":"#2e2430","red":"#a02c38","green":"#43553a","teal":"#8bd6bf","purple":"#dda6e8","orange":"#c0521f"}
const FACE := ["x","y","a","b"]
var ui_f: Font; var he_f: Font; var px_f: Font
var stage: Node2D; var hud: Control; var over: Control
var music: AudioStreamPlayer; var voice: AudioStreamPlayer; var sfx: Array = []
var cur_music := ""; var texc := {}; var anims := []; var glows := []; var t := 0.0
var core
var motes := []; var fogs := []; var backs := []; var back_anim: Sprite2D = null
var stick := Vector2.ZERO; var shake := 0.0
var kb := false; var prompts := []; var moved := -9.0   # kb: show keyboard keys instead of controller buttons

func _setup() -> void:
	kb = Input.get_connected_joypads().is_empty() and OS.get_environment("SteamDeck") != "1"
	set_anchors_preset(PRESET_FULL_RECT)
	ui_f = _font("Rubik", 500); he_f = _font("FrankRuhlLibre", 600); px_f = _font("PixelifySans", 600)
	var th := Theme.new(); th.default_font = ui_f; th.default_font_size = 26; theme = th
	stage = Node2D.new(); add_child(stage)
	hud = Control.new(); hud.size = Vector2(1280, 800); hud.mouse_filter = MOUSE_FILTER_IGNORE; hud.z_index = 20; add_child(hud)
	over = Control.new(); over.size = Vector2(1280, 800); over.mouse_filter = MOUSE_FILTER_IGNORE; over.z_index = 30; add_child(over)
	music = AudioStreamPlayer.new(); add_child(music); voice = AudioStreamPlayer.new(); add_child(voice)
	for i in 5: var p := AudioStreamPlayer.new(); add_child(p); sfx.append(p)
func _font(n: String, w: int) -> Font:
	var v := FontVariation.new(); v.base_font = load("res://game/fonts/%s.ttf" % n); v.variation_opentype = {"wght": w}
	v.fallbacks = [load("res://game/fonts/Rubik.ttf"), load("res://game/fonts/NotoSansHebrew.ttf")]
	return v
func col(n: String) -> Color: return Color(C.get(n, n))
func art(n: String) -> Texture2D:
	if texc.has(n): return texc[n]
	var p := "res://game/art/%s.png" % n; var r: Texture2D
	if ResourceLoader.exists(p): r = load(p)
	else:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8); im.fill(Color(0.6, 0.2, 0.5)); r = ImageTexture.create_from_image(im); push_warning("missing art " + n)
	texc[n] = r; return r
func box(n: String, pad := 32) -> StyleBoxTexture:
	if not texc.has("sb" + n):
		var im := art(n).get_image(); im = im.duplicate(); im.resize(im.get_width() * 3, im.get_height() * 3, Image.INTERPOLATE_NEAREST); texc["sb" + n] = ImageTexture.create_from_image(im)
	var sb := StyleBoxTexture.new(); sb.texture = texc["sb" + n]; sb.set_texture_margin_all(24); sb.set_content_margin_all(pad); return sb

func is_he(s: String) -> bool:
	for c in s:
		var u := c.unicode_at(0)
		if u >= 0x05D0 and u <= 0x05EA: return true
		if (u >= 65 and u <= 90) or (u >= 97 and u <= 122): return false
	return false
func label(par: Node, txt: String, r: Rect2, sz := 26, c := "cream", al := HORIZONTAL_ALIGNMENT_CENTER, font: Font = null) -> Label:
	var en := txt; txt = core.tl(txt)
	if en != txt: font = null
	var l := Label.new(); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.clip_text = true; l.position = r.position; l.size = r.size; l.text = txt; l.horizontal_alignment = al; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col(c))
	var he := is_he(txt); l.add_theme_font_override("font", font if font else (he_f if he else ui_f))
	if he: l.text_direction = Control.TEXT_DIRECTION_RTL
	else: l.text_direction = Control.TEXT_DIRECTION_LTR
	if en != txt: l.set_meta("en", en); l.set_meta("he", txt)
	l.mouse_filter = MOUSE_FILTER_IGNORE; par.add_child(l); fit(l, sz, r.size); l.clip_text = false
	var h := l.get_combined_minimum_size().y
	if h > r.size.y: l.position.y -= (h - r.size.y) / 2   # stay centred when the font is taller than the box
	return l
func fit(l: Label, sz: int, want: Vector2) -> void:
	var f := l.get_theme_font("font")
	while sz > 16:
		var m := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, want.x, sz)
		var longest := 0.0
		for w in l.text.split(" "): longest = maxf(longest, f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
		if m.y <= want.y + 4 and longest <= want.x: break
		sz -= 2
	l.add_theme_font_size_override("font_size", sz); l.size = want
func outline(l: Label, n := 8) -> Label: l.add_theme_color_override("font_outline_color", col("ink")); l.add_theme_constant_override("outline_size", n); return l
func panel(par: Node, r: Rect2, skin := "ui_panel") -> Panel:
	var p := Panel.new(); p.position = r.position; p.size = r.size; p.add_theme_stylebox_override("panel", box(skin)); p.mouse_filter = MOUSE_FILTER_IGNORE; p.texture_filter = TEXTURE_FILTER_NEAREST; par.add_child(p); return p
func pic(par: Node, n: String, pos: Vector2, sc := 3.0) -> TextureRect:
	var x := TextureRect.new(); x.texture = art(n); x.texture_filter = TEXTURE_FILTER_NEAREST; x.stretch_mode = TextureRect.STRETCH_SCALE; x.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	x.position = pos; x.size = x.texture.get_size() * sc; x.mouse_filter = MOUSE_FILTER_IGNORE; par.add_child(x); return x
## A button prompt that switches between controller and keyboard pictures.
func btn(par: Node, pad: String, key: String, pos: Vector2) -> void:
	var x := pic(par, key if kb else pad, pos, 2); prompts.append([x, pad, key])
## Text that names a button, in a controller and a keyboard version.
func prompt(par: Node, pad: String, key: String, r: Rect2, sz := 26, c := "cream") -> Label:
	var l := label(par, key if kb else pad, r, sz, c); prompts.append([l, pad, key]); return l
func use_keys(on: bool) -> void:
	if on == kb: return
	kb = on; prompts = prompts.filter(func(p): return is_instance_valid(p[0]))
	for p in prompts:
		var n: String = p[2] if on else p[1]
		if p[0] is TextureRect: p[0].texture = art(n)
		else:
			p[0].text = core.tl(n)
			if p[0].has_meta("en"): p[0].set_meta("en", n); p[0].set_meta("he", core.tl(n))
func dim(a := 0.6) -> void:
	var r := ColorRect.new(); r.color = Color(0.08, 0.05, 0.12, a); r.size = Vector2(1280, 800); r.mouse_filter = MOUSE_FILTER_IGNORE; hud.add_child(r)
func wipe(n: Node) -> void:
	for c in n.get_children(): n.remove_child(c); c.queue_free()
func bg(n: String) -> void:
	wipe(stage); wipe(hud); wipe(over); anims.clear(); glows.clear(); motes.clear(); fogs.clear(); prompts = prompts.filter(func(p): return is_instance_valid(p[0])); backs.clear(); back_anim = null
	var s := Sprite2D.new(); s.texture = art(n); s.centered = false; s.scale = Vector2(4, 4); s.texture_filter = TEXTURE_FILTER_NEAREST; stage.add_child(s)
	var lamps = JSON.parse_string(FileAccess.get_file_as_string("res://game/art/lamps.json")) if FileAccess.file_exists("res://game/art/lamps.json") else {}
	if lamps is Dictionary and ResourceLoader.exists("res://game/art/glow.png"):
		for p in lamps.get(n + ".png", []):
			var g := Sprite2D.new(); g.texture = art("glow"); g.position = Vector2(p[0], p[1]) * 4; g.scale = Vector2(4, 4); g.texture_filter = TEXTURE_FILTER_NEAREST
			var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; g.material = m; g.modulate.a = 0.35; stage.add_child(g); glows.append([g, randf() * 9])
	backs = [s]
	if ResourceLoader.exists("res://game/art/%s_anim.png" % n):
		var a := Sprite2D.new(); a.texture = art(n + "_anim"); a.hframes = 8; a.centered = false; a.scale = Vector2(4, 4); a.texture_filter = TEXTURE_FILTER_NEAREST; stage.add_child(a); stage.move_child(a, 1); backs.append(a); back_anim = a
	if n != "bg_map": _air(n)
## Living air: drifting motes everywhere, creeping fog underground
func _air(n: String) -> void:
	var cols: Array = {"bg_tunnel":["teal","#3a9490"],"bg_gate":["purple","#643080"],"bg_title":["gold","cream"]}.get(n, ["gold","sand"])
	for i in 26:
		var r := ColorRect.new(); r.color = col(cols.pick_random()); r.size = Vector2(4, 4); r.mouse_filter = MOUSE_FILTER_IGNORE; stage.add_child(r); motes.append([r, Vector2(randf() * 1280, randf() * 640), randf_range(6, 20), randf() * TAU])
	if n in ["bg_gate", "bg_tunnel"] and ResourceLoader.exists("res://game/art/fog.png"):
		for i in 2:
			var f := Sprite2D.new(); f.texture = art("fog"); f.centered = false; f.region_enabled = true; f.texture_repeat = TEXTURE_REPEAT_ENABLED; f.region_rect = Rect2(0, 0, 340, 64); f.scale = Vector2(4, 4); f.texture_filter = TEXTURE_FILTER_NEAREST
			f.position = Vector2(-20, 470 + i * 70); f.modulate.a = (0.4 if n == "bg_gate" else 0.2); f.z_index = i * 2; stage.add_child(f); fogs.append([f, 5.0 + i * 8.0])
func sprite(n: String, feet: Vector2, frames := 12) -> Sprite2D:
	var s := Sprite2D.new(); s.texture = art(n); s.hframes = frames; s.centered = false; s.scale = Vector2(4, 4); s.texture_filter = TEXTURE_FILTER_NEAREST
	var fw := s.texture.get_width() / float(frames); s.offset = Vector2(-fw / 2.0, -s.texture.get_height()).round(); s.position = feet; stage.add_child(s)
	anims.append({"s":s,"seq":[],"q":0.0,"o":randf() * 6,"n":mini(frames, 6) if frames != 8 else 8,"fps":7.0 if frames != 8 else 15.0}); return s
## Plays a list of [frame, seconds]; the last frame holds if its time is negative.
func act(s: Sprite2D, seq: Array) -> void:
	for a in anims:
		if a.s == s: a.seq = seq.duplicate(true); a.q = 0.0
func attack_anim(s: Sprite2D, dir: float, reach := 90.0, heavy := false) -> void:
	# wind up, dash, connect (returns here so damage lands on the hit), then ease home
	var x := s.position.x; var k := 1.5 if heavy else 1.0
	act(s, [[6, 0.22 * k], [7, 0.10 * k], [8, 0.18 * k], [9, 0.22 * k]])
	var tw := create_tween(); tw.tween_property(s, "position:x", x - dir * 22, 0.22 * k).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "position:x", x + dir * reach, 0.10 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.14 * k); tw.tween_property(s, "position:x", x, 0.32 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await wait(0.31 * k)
## Bosses have a separate 14-frame attack strip; falls back to the short one.
func boss_attack(s: Sprite2D, id: String, dir: float, reach: float) -> void:
	if not ResourceLoader.exists("res://game/art/%s_atk.png" % id): await attack_anim(s, dir, reach, true); return
	var x := s.position.x; var a := Sprite2D.new(); a.texture = art(id + "_atk"); a.hframes = 14; a.centered = false; a.scale = s.scale; a.offset = s.offset; a.position = s.position; a.texture_filter = TEXTURE_FILTER_NEAREST
	stage.add_child(a); stage.move_child(a, s.get_index()); s.visible = false; var tw := create_tween()
	tw.tween_property(a, "position:x", x - dir * 34, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT); tw.tween_property(a, "position:x", x + dir * reach, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.2); tw.tween_property(a, "position:x", x, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var play_on := func():
		for i in range(8, 14): a.frame = i; await wait(0.09 if i < 10 else 0.075)
		await wait(0.1); s.visible = true; a.queue_free()
	for i in 8: a.frame = i; await wait(0.08 if i < 5 else 0.06)
	play_on.call()
func hurt_anim(s: Sprite2D, dir: float, big := false) -> void:
	var x: float = s.get_meta("home", s.position.x); act(s, [[10, 0.36]]); flash(s); shake = 14.0 if big else 7.0
	var tw := create_tween(); tw.tween_property(s, "position:x", x + dir * (46 if big else 26), 0.07).set_ease(Tween.EASE_OUT); tw.tween_property(s, "position:x", x, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func flash(s: Sprite2D, c := Color(3, 3, 3)) -> void:
	s.modulate = c; create_tween().tween_property(s, "modulate", Color.WHITE, 0.22)
func burst(at: Vector2, c: Array, n := 18, sp := 420.0, up := 0.0) -> void:
	for i in n:
		var r := ColorRect.new(); r.color = col(c.pick_random()); r.size = Vector2.ONE * [4, 8, 8, 12].pick_random(); r.position = at.snapped(Vector2(4, 4)); r.mouse_filter = MOUSE_FILTER_IGNORE; r.z_index = 5; stage.add_child(r)
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.25, 1) * sp; var d := randf_range(0.35, 0.75); var tw := r.create_tween()
		tw.tween_method(func(q: float): r.position = (at + v * q * d + Vector2(0, (520 - up) * q * q * d * d)).snapped(Vector2(4, 4)), 0.0, 1.0, d).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(r, "modulate:a", 0.0, 0.15).set_delay(d - 0.15); tw.tween_callback(r.queue_free)
func _process(dt: float) -> void:
	t += dt
	for a in anims:
		if not is_instance_valid(a.s): continue
		if a.seq.size():
			a.s.frame = a.seq[0][0]; a.q += dt
			if a.seq[0][1] >= 0 and a.q >= a.seq[0][1]: a.q -= a.seq[0][1]; a.seq.pop_front()
		else: a.s.frame = int(t * a.fps + a.o) % int(a.n)
	for g in glows:
		if is_instance_valid(g[0]): g[0].modulate.a = 0.33 + 0.07 * sin(t * 7 + g[1]) + 0.04 * sin(t * 17 + g[1] * 3)
	if is_instance_valid(back_anim): back_anim.frame = int(t * 7) % 8
	for m in motes:
		m[1].x = fposmod(m[1].x + dt * m[2] * 0.7, 1280.0); m[1].y = fposmod(m[1].y - dt * m[2], 640.0)
		m[0].position = (m[1] + Vector2(sin(t * 0.8 + m[3]) * 18, 0)).snapped(Vector2(4, 4)); m[0].modulate.a = 0.15 + 0.4 * absf(sin(t * 0.6 + m[3]))
	for f in fogs: f[0].region_rect.position.x = floorf(t * f[1] * (1 if f[1] < 10 else -1)); f[0].position.y += sin(t * 0.7 + f[1]) * dt * 5
	shake = maxf(0, shake - dt * 40); stage.position = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round() if shake > 0 else Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick == Vector2.ZERO and v.length() > 0.6:
		stick = v; pressed.emit(("right" if v.x > 0 else "left") if absf(v.x) > absf(v.y) else ("down" if v.y > 0 else "up"))
	elif v.length() < 0.3: stick = Vector2.ZERO
## Hold View (Tab on a keyboard) to see the English behind Hebrew menu words.
func peek(on: bool, n: Node = self) -> void:
	for c in n.get_children():
		if c is Label and c.has_meta("en"):
			var z: Vector2 = c.size; c.text = c.get_meta("en" if on else "he"); c.text_direction = Control.TEXT_DIRECTION_LTR if on else Control.TEXT_DIRECTION_RTL; c.add_theme_font_override("font", ui_f if on else he_f); c.size = z
		peek(on, c)
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion: moved = t; return
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.6): use_keys(false)
	elif e is InputEventKey: use_keys(true)
	# letters go by their place on the keyboard, so they also work while it is set to Hebrew
	var key: int = 0 if not e is InputEventKey else (e.physical_keycode if e.physical_keycode else e.keycode)
	if (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_BACK) or (key == KEY_TAB and not e.echo): peek(e.pressed); return
	var id := ""
	if e is InputEventJoypadButton and e.pressed:
		id = {JOY_BUTTON_A:"a",JOY_BUTTON_B:"b",JOY_BUTTON_X:"x",JOY_BUTTON_Y:"y",JOY_BUTTON_LEFT_SHOULDER:"l",JOY_BUTTON_RIGHT_SHOULDER:"r",JOY_BUTTON_START:"start",JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right"}.get(e.button_index, "")
	elif key and e.pressed and not e.echo:
		if key == KEY_F11: full_screen(); return
		id = {KEY_1:"x",KEY_2:"y",KEY_3:"a",KEY_4:"b",KEY_KP_1:"x",KEY_KP_2:"y",KEY_KP_3:"a",KEY_KP_4:"b",KEY_H:"l",KEY_J:"r",KEY_UP:"up",KEY_DOWN:"down",KEY_LEFT:"left",KEY_RIGHT:"right"}.get(key, "")
		# while a question is open only 1 to 4 answer, so Enter can't pick one by accident
		if id == "" and not get("asking"): id = {KEY_ENTER:"a",KEY_KP_ENTER:"a",KEY_SPACE:"a",KEY_ESCAPE:"b",KEY_BACKSPACE:"b",KEY_E:"y"}.get(key, "")
	if id != "": pressed.emit(id)
## F11: window or full screen. The launcher reads the same file next time.
func full_screen() -> void:
	var full := DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if full: FileAccess.open("user://windowed", FileAccess.WRITE)
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://windowed"))

func hit(par: Node, r: Rect2, id: String) -> void:
	var b := Button.new(); b.flat = true; b.position = r.position; b.size = r.size; b.focus_mode = FOCUS_NONE
	for st in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(func(): pressed.emit(id)); par.add_child(b)
	if id.begins_with("#"): b.mouse_entered.connect(func(): if t - moved < 0.2: pressed.emit("~" + id.substr(1)))
func play(n: String) -> void:
	for p in sfx:
		if not p.playing: p.stream = load("res://game/audio/s_%s.ogg" % n); p.volume_db = linear_to_db(0.7); p.play(); return
func song(n: String) -> void:
	if cur_music == n: return
	cur_music = n; var st: AudioStreamOggVorbis = load("res://game/audio/m_%s.ogg" % n); st.loop = true
	var tw := create_tween(); tw.tween_property(music, "volume_db", -50.0, 0.4)
	tw.tween_callback(func(): music.stream = st; music.play()); tw.tween_property(music, "volume_db", linear_to_db(maxf(0.001, core.s.music * 0.6)), 0.8)
func say(key: String) -> void:
	var p := "res://game/audio/voice/%s.mp3" % key.md5_text(); voice.stop()
	if ResourceLoader.exists(p): voice.stream = load(p); voice.volume_db = linear_to_db(maxf(0.001, core.s.voice)); voice.play()
func wait(d: float) -> void: await get_tree().create_timer(d).timeout
func hint_bar(par: Node, items: Array, y := 752.0, right := 1256.0) -> void:
	var x := right
	for i in range(items.size() - 1, -1, -1):
		var it = items[i]; var shown: String = core.tl(it[1]); var w := (he_f if is_he(shown) else ui_f).get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 10
		x -= w; outline(label(par, it[1], Rect2(x, y, w, 36), 22, "cream", HORIZONTAL_ALIGNMENT_LEFT)); x -= 38; btn(par, "btn_" + it[0], "key_" + it[0], Vector2(x, y + 2)); hit(par, Rect2(x, y - 4, w + 38, 44), it[0]); x -= 20
func until(ids: Array) -> String:
	while true:
		var k: String = await pressed
		if k in ids: return k
	return ""
## d-pad menu. items: [{t, sub, icon, off}], rects supplied. Returns index or -1 (B).
func menu(par: Node, items: Array, rects: Array, start := 0, back := true, onmove := Callable()) -> int:
	var layer := Control.new(); layer.mouse_filter = MOUSE_FILTER_IGNORE; layer.size = Vector2(1280, 800); par.add_child(layer); var ps := []
	for i in items.size():
		var it = items[i]; var r: Rect2 = rects[i]; var p := panel(layer, r, "ui_card"); ps.append(p); var x: float = it.get("x", 20.0)
		if it.has("icon"): var im := pic(p, it.icon, Vector2(16, 0), it.get("isc", 2.5)); im.position.y = (r.size.y - im.size.y) / 2; x = 26 + im.size.x
		var has: bool = it.get("sub", "") != ""; var al := HORIZONTAL_ALIGNMENT_LEFT if it.has("icon") else HORIZONTAL_ALIGNMENT_CENTER
		label(p, it.t, Rect2(x, 8, r.size.x - x - 18, r.size.y * (0.52 if has else 1.0) - (8 if has else 16)), it.get("sz", 30), "ink", al)
		if has: label(p, it.sub, Rect2(x, r.size.y * 0.5, r.size.x - x - 18, r.size.y * 0.5 - 12), 20, "brown", al)
		if it.get("off", false): p.modulate = Color(0.6, 0.55, 0.6)
		hit(layer, r, "#%d" % i)
	var cur := clampi(start, 0, items.size() - 1)
	while true:
		for i in ps.size(): ps[i].add_theme_stylebox_override("panel", box("ui_card_sel" if i == cur else "ui_card"))
		if onmove.is_valid(): onmove.call(cur)
		var k: String = await pressed
		if k.begins_with("~"):
			if int(k.substr(1)) < items.size() and int(k.substr(1)) != cur: cur = int(k.substr(1)); play("move")
			continue
		if k.begins_with("#"):
			cur = int(k.substr(1)); k = "a"
			if cur >= items.size(): cur = 0; continue
		if k == "a":
			if items[cur].get("off", false): play("bad"); continue
			play("ok"); layer.queue_free(); return cur
		if k == "b" and back: play("move"); layer.queue_free(); return -1
		if k in ["up","down","left","right"]:
			var d: Vector2 = {"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT,"right":Vector2.RIGHT}[k]; var best := -1; var bd := 1e9; var c0: Vector2 = rects[cur].get_center()
			for i in rects.size():
				var v: Vector2 = rects[i].get_center() - c0; var al := v.dot(d)
				if i == cur or al < 8: continue
				var sc := al + absf(v.dot(d.orthogonal())) * 2.5
				if sc < bd: bd = sc; best = i
			if best >= 0: cur = best; play("move")
	return -1
func pop(txt: String, at: Vector2, c := "gold", sz := 44) -> void:
	var l := outline(label(over, txt, Rect2(at.x - 200, at.y, 400, 60), sz, c, HORIZONTAL_ALIGNMENT_CENTER, null if is_he(txt) else px_f), 12); var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 90, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6); tw.tween_callback(l.queue_free)
func fade(out: bool) -> void:
	var r := ColorRect.new(); r.color = Color("#141226"); r.size = Vector2(1280, 800); r.modulate.a = 0.0 if out else 1.0; r.z_index = 60; add_child(r); var tw := create_tween()
	tw.tween_property(r, "modulate:a", 1.0 if out else 0.0, 0.25); await tw.finished
	if out: get_tree().create_timer(0.05).timeout.connect(r.queue_free)
	else: r.queue_free()
func heading(par: Node, txt: String, y := 26.0, sz := 46) -> void:
	var w := px_f.get_string_size(core.tl(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 90; panel(par, Rect2(640 - w / 2, y, w, sz + 34)); label(par, txt, Rect2(640 - w / 2, y + 2, w, sz + 28), sz, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f)
