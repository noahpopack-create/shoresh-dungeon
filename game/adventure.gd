extends Node2D
## The Cold Night: a walkable street where every word is something you see happen.
## A verb is a root (left/right) in a binyan (up/down). Whatever you choose is acted out, right or wrong.
const S := 4.0; const FEET := 716.0; const WORLD := 7680.0
var ui; var core; var D := {}
var cam := 0.0; var min_x := 60.0; var max_x := 7560.0; var busy := false; var hx := 170.0; var face := 1.0; var walking := false; var form := "cold"; var bob := 0.0
var world: Node2D; var sky: Sprite2D; var moon: Sprite2D; var far: Sprite2D; var hero: Sprite2D; var lay_hud: Control; var front: Node2D
var objs := {}; var near := ""; var named := {}; var tag: Label; var prompt_box: Control
var cat: Sprite2D; var cat_x := 1640.0; var cat_mode := "curl"; var cat_face := -1.0
var rat: Sprite2D; var rat_fat := 0; var rat_x := 5800.0
var dark: ColorRect; var lits := []; var glow: Sprite2D; var opened: Sprite2D
var roots := []; var frames := ["paal"]; var ri := 0; var fi := 0; var blind := false
var smoke := []; var ghost_on := false; var ghost := Vector2.ZERO; var mask: Sprite2D; var mask_t := 0.0; var smoke_n := 0
var step := 0; var goal := 0.0; var want := []; var tries := 0; var idle := 0.0; var bot := false; var done := false; var hearts := 3; var t := 0.0; var bubbles := {}
signal used(id: String)
const FORMS := {"cold":["a_cold",6,"a_coldw",8],"coat":["a_coat",6,"a_coatw",8],"scarf":["a_scarf",6,"a_scarfw",8],"lamp":["hero",12,"hero_walk",8]}
const LAMP_X := [4236.0, 4620.0, 5004.0]
const FR := {"paal":"fr_paal","hifil":"fr_hifil","hitpael":"fr_hitpael"}

func start(u, from := 0) -> void:
	ui = u; core = u.core; u.wipe(u.stage); u.wipe(u.hud); u.wipe(u.over); u.anims.clear(); u.glows.clear(); u.motes.clear(); u.fogs.clear(); u.back_anim = null; u.stage.add_child(self)
	D = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/adventure.json"))
	sky = spr(self, "adv_sky", Vector2.ZERO); moon = spr(self, "adv_moon", Vector2(900, 70)); far = spr(self, "adv_far", Vector2(0, 0))
	world = Node2D.new(); add_child(world); spr(world, "adv_street", Vector2.ZERO)
	for i in 3:
		var l := spr(world, "adv_lit%d" % i, Vector2([922, 1081, 1177][i] * 4.0, 0)); l.modulate.a = 0.0; lits.append(l)
	opened = spr(world, "adv_open", Vector2(5120, 0)); opened.modulate.a = 0.0
	obj("coat", 470, spr(world, "coat_line", Vector2(410, 292)))
	obj("window", 1950); obj("water", 1200); obj("jug", 1640 + 210); obj("crate", 1480); obj("apple", 2860); obj("fire", 3160); obj("bread", 3500); obj("door", 5964); obj("tree", 7120); obj("moon", 6760); obj("flower", 280)
	for i in 3: obj("lamp%d" % i, LAMP_X[i])
	actor("ezra", "npc_ezra", 2330); actor("miriam", "npc_miriam", 3740); cat = spr(world, "cat_curl", Vector2.ZERO, 6); obj("cat", cat_x, cat)
	rat = spr(world, "rat", Vector2.ZERO, 12); rat.z_index = 1; hero = spr(world, "a_cold", Vector2.ZERO, 6); hero.z_index = 2
	glow = spr(world, "glow", Vector2.ZERO); glow.centered = true; glow.z_index = 3; var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; glow.material = m; glow.visible = false
	front = Node2D.new(); front.z_index = 4; world.add_child(front)
	dark = ColorRect.new(); dark.color = Color("#0c0a1a"); dark.color.a = 0.0; dark.size = Vector2(1280, 800); dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; dark.z_index = 3; add_child(dark)
	mask = spr(front, "ghost_mask", Vector2.ZERO, 5); mask.modulate.a = 0.0; mask.z_index = 2
	lay_hud = Control.new(); lay_hud.size = Vector2(1280, 800); lay_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.hud.add_child(lay_hud)
	tag = ui.outline(ui.label(lay_hud, "א", Rect2(0, 0, 360, 80), 50, "cream"), 12); tag.visible = false
	prompt_box = Control.new(); prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(prompt_box); ui.btn(prompt_box, "btn_a", "key_a", Vector2(-20, 0)); prompt_box.visible = false
	hint_keys(); ui.song("camp"); set_form("cold"); jump(from); ui.pressed.connect(_key); _place(1.0); ui.fade(false); story()
func spr(par: Node, n: String, pos: Vector2, fr := 1) -> Sprite2D:
	var s := Sprite2D.new(); s.texture = ui.art(n); s.hframes = fr; s.centered = false; s.scale = Vector2(S, S); s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; s.position = pos; par.add_child(s)
	if fr > 1: s.offset = Vector2(-roundf(s.texture.get_width() / float(fr) / 2), -s.texture.get_height())
	return s
func obj(id: String, x: float, node = null) -> void: objs[id] = {"x":x,"node":node,"on":true}
func actor(id: String, n: String, x: float) -> void:
	var s := spr(world, n, Vector2(x, FEET - 12), 6); obj(id, x, s)
func strip(s: Sprite2D, n: String, fr: int) -> void:
	if s.texture == ui.art(n) and s.hframes == fr: return
	s.frame = 0; s.texture = ui.art(n); s.hframes = fr; s.offset = Vector2(-roundf(s.texture.get_width() / float(fr) / 2), -s.texture.get_height())
func set_form(f: String) -> void: form = f; strip(hero, FORMS[f][0], FORMS[f][1]); glow.visible = f == "lamp"
func hint_keys() -> void:
	var c := Control.new(); c.name = "keys"; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(c); ui.btn(c, "btn_l", "key_l", Vector2(1160, 22)); ui.pic(c, "ic_sound", Vector2(1200, 14), 2.0)
## Restarting partway puts everything where it would be by then.
func jump(n: int) -> void:
	step = n
	if n >= 1: hx = 700; set_form("coat"); learn_quiet("lbsh", "paal"); _hide_coat()
	if n >= 2: hx = 1900; cat_mode = "follow"; cat_x = 1800; learn_quiet("lbsh", "hifil")
	if n >= 3: hx = 3700; learn_quiet("akl", "paal")
	if n >= 4: hx = 3900; set_form("lamp"); learn_quiet("dlq", "hifil")
	if n >= 5: hx = 5250; learn_quiet("str", "hitpael"); for l in lits: l.modulate.a = 1.0
	if n >= 6: hx = 6250; learn_quiet("ptch", "paal"); opened.modulate.a = 1.0; rat.visible = false
	cat_x = hx - 130 if n >= 2 else cat_x; cam = clampf(hx - 520, 0, WORLD - 1280)
func learn_quiet(r: String, f: String) -> void:
	if not r in roots: roots.append(r)
	if not f in frames: frames.append(f)
func _hide_coat() -> void: objs.coat.on = false; if objs.coat.node: objs.coat.node.visible = false

# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	t += dt
	if done: return
	var v := 0.0
	if not busy:
		if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT): v -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): v += 1.0
		var j := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(j) > 0.3: v = signf(j)
		if bot and goal > 0 and absf(goal - hx) > 24: v = signf(goal - hx)
		if hx + v * 10 > max_x and v > 0: blocked(); v = 0
	walking = v != 0.0; idle = 0.0 if walking or busy else idle + dt
	if walking: face = v; hx = clampf(hx + v * (260.0 if form == "cold" else 330.0) * dt, min_x, max_x)
	if not busy or walking:
		var F: Array = FORMS[form]
		if walking: strip(hero, F[2], F[3]); hero.frame = int(t * 12) % 8
		else: strip(hero, F[0], F[1]); hero.frame = int(t * 6) % 6
	_place(dt); _cat(dt); _rat(); _smoke(dt); _near()
	for id in ["ezra", "miriam"]: objs[id].node.frame = int(t * 6 + 2) % 6; objs[id].node.flip_h = hx < objs[id].x and id == "ezra" or id == "miriam" and hx < objs[id].x
func _place(dt: float) -> void:
	cam = lerpf(cam, clampf(hx - 560 + face * 90, 0, WORLD - 1280), minf(1, dt * 4)); var c := snappedf(cam, 4)
	world.position.x = -c; sky.position.x = -snappedf(cam * 0.06, 4); far.position.x = -snappedf(cam * 0.33, 4); moon.position = Vector2(930 - snappedf(cam * 0.02, 4), 60)
	hero.position = Vector2(snappedf(hx, 4), FEET); hero.flip_h = face < 0; glow.position = hero.position + Vector2(76 * face, -150); glow.modulate.a = 0.42 + 0.06 * sin(t * 9) + 0.04 * sin(t * 23); glow.scale = Vector2(6, 6)
	# the archway is dark until its lamps are lit
	var inside := clampf((hx - 3800) / 300, 0, 1) * clampf((5400 - hx) / 300, 0, 1); var lit := 0.0
	for l in lits: lit += l.modulate.a / 3
	dark.color.a = lerpf(dark.color.a, maxf(inside * (0.62 - 0.62 * lit) * (0.75 if form == "lamp" else 1.0), extra_dark), minf(1, dt * 3))
	for id in bubbles.keys():
		var b = bubbles[id]
		if is_instance_valid(b[0]): b[0].position = Vector2(clampf(b[1].call() - c - b[0].size.x / 2, 10, 1270 - b[0].size.x), b[2] + 4 * sin(t * 2.4))
		else: bubbles.erase(id)
var extra_dark := 0.0
func _cat(dt: float) -> void:
	if not cat.visible: return
	match cat_mode:
		"curl": strip(cat, "cat_curl", 6); cat.frame = int(t * 11) % 6; cat.flip_h = false
		"lump": strip(cat, "cat_lump", 8); cat.frame = mini(7, cat.frame + (1 if fmod(t, 0.09) < dt else 0))
		"eat": strip(cat, "cat_eat", 6); cat.frame = int(t * 8) % 6; cat.flip_h = cat_face > 0
		"sit": strip(cat, "cat_scarf", 6); cat.frame = int(t * 6) % 6
		"follow":
			var tx := hx - 130 * face; var d := tx - cat_x
			if absf(d) > 60 or (cat.texture == ui.art("cat_walk") and absf(d) > 14): cat_x += signf(d) * minf(absf(d), 340 * dt); cat_face = signf(d); strip(cat, "cat_walk", 6); cat.frame = int(t * 13) % 6
			else: strip(cat, "cat_scarf", 6); cat.frame = int(t * 6) % 6; cat_face = -1
			cat.flip_h = cat_face > 0
	cat.position = Vector2(snappedf(cat_x, 4), FEET - 4 + (1 if cat_mode == "curl" else 0) * -4); objs.cat.x = cat_x
var rat_seq := []; var rat_shake := 0.0; var rat_y := 0.0
func _rat() -> void:
	if not rat.visible: return
	if rat_seq.is_empty(): rat.frame = int(t * (5 + rat_fat)) % 6
	rat.position = Vector2(snappedf(rat_x, 4) + (randf_range(-rat_shake, rat_shake) if rat_shake > 0 else 0.0), FEET - rat_y)
func _near() -> void:
	near = ""; var best := 105.0
	for id in objs:
		var o = objs[id]
		if o.on and absf(o.x - hx) < best: best = absf(o.x - hx); near = id
	for id in usable:   # whatever the story needs next wins over scenery beside it
		if objs[id].on and absf(objs[id].x - hx) < 170: near = id
	var show := near != "" and not busy and word_of(near) != ""
	tag.visible = show
	if show:
		var w := word_of(near)
		if tag.text != w: tag.text = w
		var y: float = {"moon":190,"tree":250,"window":170,"coat":190,"bread":400,"fire":330,"door":270,"water":330}.get(near, 330 if near.begins_with("lamp") else 376)
		tag.position = Vector2(clampf(objs[near].x - snappedf(cam, 4) - 180, -60, 980), y + 5 * sin(t * 2)); tag.modulate = Color("#ffc84f") if not named.has(w) else Color("#fff4d6")
		if not named.has(w) and not walking or (not named.has(w) and best < 60): named[w] = true; ui.say(w); core.grade("w:" + w, true)
	# standing still for a while: point the way
	if is_instance_valid(arrow):
		arrow.visible = goal > 0 and not busy and (idle > 7.0 or t < 9.0 and step == 0) and absf(goal - hx) > 60 and fmod(t, 1.0) < 0.7
		if arrow.visible: var gr := goal > hx; arrow.text = "►" if gr else "◄"; arrow.position = Vector2(hx - cam + (90 if gr else -180), 560)
	prompt_box.visible = near != "" and not busy and can_use(near); prompt_box.position = Vector2(objs[near].x - snappedf(cam, 4), 480) if near != "" else Vector2.ZERO
	if bot and near != "" and not busy and can_use(near) and (goal == 0 or absf(goal - hx) < 40) and fmod(t, 0.4) < 0.05: used.emit(near)
func word_of(id: String) -> String: return D.nouns.get("lamp" if id.begins_with("lamp") else id, "")
func can_use(id: String) -> bool: return id in usable
var usable := []
func _key(k: String) -> void:
	if busy or done: return
	if k == "a" and near != "" and can_use(near): used.emit(near)
	elif k == "a" and near != "" and word_of(near) != "": ui.say(word_of(near)); tag.modulate = Color("#ffc84f")
	elif k == "l" and near != "" and word_of(near) != "": ui.say(word_of(near))
	elif k == "b" or k == "start": pause()
func pause() -> void:
	busy = true; ui.dim(0.6); var r = await ui.menu(ui.hud, [{"t":"Keep playing"},{"t":"Back to the title"}], [Rect2(440, 300, 400, 80), Rect2(440, 400, 400, 80)])
	for c in ui.hud.get_children():
		if c is ColorRect: c.queue_free()
	busy = false
	if r == 1: finish()
func finish() -> void: done = true; core.save(); over.emit()
signal over
var bump := 0.0; var arrow: Label
func blocked() -> void:
	if t - bump < 2.6: return
	bump = t; bumped.emit()
signal bumped

# ---------------------------------------------------------------- pictures instead of explanations
func wait(d: float) -> void: await ui.wait(d)
## A thought or speech bubble with pictures (and Hebrew, if someone speaks).
func bubble(id: String, xf: Callable, pics: Array, y := 330.0, he := "", life := 0.0) -> void:
	unbubble(id); var w := pics.size() * 78 + 34.0; var fs := 34
	if he != "": w = maxf(w, ui.he_f.get_string_size(he, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 64)
	var h := (92.0 if pics.size() else 20.0) + (54.0 if he != "" else 0.0); var p: Panel = ui.panel(lay_hud, Rect2(0, y, w, h), "ui_card"); var x := w / 2 - pics.size() * 39.0
	for n in pics: var im: TextureRect = ui.pic(p, n, Vector2(x, 0), 3); var k := minf(1.0, 72.0 / maxf(im.size.x, im.size.y)); im.size *= k; im.position = Vector2(x + (78 - im.size.x) / 2, 46 - im.size.y / 2); x += 78
	if he != "": ui.label(p, he, Rect2(16, h - 64, w - 32, 52), fs, "ink")
	bubbles[id] = [p, xf, y - h + 60]; p.scale = Vector2(0.2, 0.2); p.pivot_offset = Vector2(w / 2, h); create_tween().tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if life > 0: get_tree().create_timer(life).timeout.connect(func(): if is_instance_valid(p): p.queue_free())
func unbubble(id: String) -> void:
	if bubbles.has(id) and is_instance_valid(bubbles[id][0]): bubbles[id][0].queue_free()
	bubbles.erase(id)
func talk(id: String, pics: Array) -> void:
	var q: Array = D.talk[id]; var xf := func(): return ghost.x if q[0] == "shikhcha" else objs[q[0]].x
	if q[0] == "miriam": ui.say("miriam|" + q[1])
	else: ui.say(q[0] + "|" + q[1])
	bubble("talk", xf, pics, 440.0, q[1]); await wait(0.6); await voice_end(1.6); await wait(0.5); unbubble("talk")
func voice_end(least := 0.8) -> void:
	await wait(least); var n := 0
	while ui.voice.playing and n < 50: await wait(0.1); n += 1
## What just happened, said as one short sentence. The verb glows.
func tell(txt: String, verb := "") -> void:
	ui.say(txt); var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(c); var r := rich(c, txt, verb, Rect2(140, 56, 1000, 90), 62); r.modulate.a = 0
	var tw := create_tween(); tw.tween_property(r, "modulate:a", 1.0, 0.2); tw.tween_interval(2.6); tw.tween_property(r, "modulate:a", 0.0, 0.4); tw.tween_callback(c.queue_free)
func rich(par: Node, txt: String, verb: String, r: Rect2, sz: int) -> RichTextLabel:
	var l := RichTextLabel.new(); l.bbcode_enabled = true; l.scroll_active = false; l.position = r.position; l.size = r.size; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.text_direction = Control.TEXT_DIRECTION_RTL; l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_font_override("normal_font", ui.he_f); l.add_theme_font_size_override("normal_font_size", sz); l.add_theme_color_override("default_color", ui.col("cream")); l.add_theme_color_override("font_outline_color", ui.col("ink")); l.add_theme_constant_override("outline_size", 14)
	var s := txt.replace(verb, "[color=#ffc84f]" + verb + "[/color]") if verb != "" else txt
	l.text = "[center]" + s + "[/center]"; par.add_child(l); return l
func seg_bb(sg: String) -> String:
	var o := ""; var hot := false; var run := ""
	for ch in sg + "\n":
		if ch in ["[", "]", "\n"]:
			if run != "": o += "[color=%s]%s[/color]" % ["#ff8a4a" if hot else "#ffc84f", run]
			run = ""; hot = ch == "["
		else: run += ch
	return o
## The word lifts off the thing that taught it and flies into the kid's satchel.
func learn(r: String, f: String, from: Vector2) -> void:
	var v: Dictionary = D.verbs[r][f]; var had: bool = r in roots; learn_quiet(r, f); ui.play("crit"); var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size = Vector2(700, 200); lay_hud.add_child(c)
	var p := Vector2(clampf(from.x - snappedf(cam, 4), 350, 930), from.y); c.position = p - Vector2(350, 100); c.pivot_offset = Vector2(350, 100); c.scale = Vector2(0.3, 0.3)
	var l := rich(c, "", "", Rect2(0, 60, 700, 130), 92); l.text = "[center]" + seg_bb(v.seg) + "[/center]"; ui.pic(c, "tk_" + r, Vector2(278, -18), 3); ui.pic(c, FR[f], Vector2(352, -18), 3); ui.burst(Vector2(p.x, p.y), ["gold", "cream", "orange"], 22, 420, 200)
	var tw := create_tween(); tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); tw.parallel().tween_property(c, "position:y", 170.0, 0.5).set_ease(Tween.EASE_OUT)
	await wait(0.5); ui.say(v.w); await wait(1.7); ui.say(v.w); await wait(1.3); core.grade(r + ":" + f, true)
	tw = create_tween(); tw.tween_property(c, "scale", Vector2(0.12, 0.12), 0.45).set_ease(Tween.EASE_IN); tw.parallel().tween_property(c, "position", Vector2(hx - cam, 600) - Vector2(350, 100), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN); await tw.finished; c.queue_free(); ui.play("ok"); ri = roots.find(r); fi = frames.find(f)

# ---------------------------------------------------------------- choosing a verb
func pick_verb() -> Array:
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(c); ri = clampi(ri, 0, roots.size() - 1); ui.play("page"); var said := ""; var hold := t
	var sx := clampf(hx - cam, 340, 940)
	while true:
		for x in c.get_children(): x.queue_free()
		ui.panel(c, Rect2(sx - 320, 120, 640, 300))
		for i in roots.size():
			var on := i == ri; var im: TextureRect = ui.pic(c, "smoke_tk" if blind else "tk_" + roots[i], Vector2(sx - roots.size() * 44.0 + i * 88 + (2 if on else 14), 142 if on else 154), 3.4 if on else 2.4); im.modulate = Color.WHITE if on else Color(0.55, 0.5, 0.6)
			ui.hit(c, Rect2(sx - roots.size() * 44.0 + i * 88, 136, 88, 84), "R%d" % i)
		var f: String = frames[fi]; var v = D.verbs[roots[ri]].get(f, null)
		var l := rich(c, "", "", Rect2(sx - 300, 226, 470, 110), 76); l.text = "[center]" + (seg_bb(v.seg) if v else "[color=#8a6f9e]...[/color]") + "[/center]"
		for i in frames.size():
			var on2 := i == fi; var im2: TextureRect = ui.pic(c, FR[frames[i]], Vector2(sx + 186 + (0 if on2 else 12), 232 + i * 58 - (0 if on2 else -8)), 2.6 if on2 else 1.7); im2.modulate = Color.WHITE if on2 else Color(0.55, 0.5, 0.6); ui.hit(c, Rect2(sx + 180, 226 + i * 58, 80, 56), "F%d" % i)
		if tries >= 3 and v: ui.label(c, v.en, Rect2(sx - 300, 338, 470, 32), 22, "sand")
		var hb := [["a", " "], ["l", " "]]; if roots.size() > 1: ui.outline(ui.label(c, "◄  ►", Rect2(sx - 75, 374, 150, 40), 30, "gold"), 4)
		if frames.size() > 1: ui.outline(ui.label(c, "▲▼", Rect2(sx + 176, 380, 90, 36), 26, "gold"), 4)
		ui.btn(c, "btn_a", "key_a", Vector2(sx - 296, 376)); ui.btn(c, "btn_l", "key_l", Vector2(sx - 250, 376)); ui.pic(c, "ic_sound", Vector2(sx - 214, 372), 1.6); ui.hit(c, Rect2(sx - 300, 226, 470, 140), "a"); ui.hit(c, Rect2(sx - 252, 370, 90, 44), "l")
		if v and said != v.w and hold <= t: ui.say(v.w); said = v.w
		if bot: _bot_pick.call_deferred()
		var k: String = await ui.pressed
		if k == "left" or k == "right": ri = posmod(ri + (1 if k == "right" else -1), roots.size()); ui.play("move")
		elif k.begins_with("R"): ri = int(k.substr(1)); ui.play("move")
		elif k.begins_with("F"): fi = int(k.substr(1)); ui.play("move")
		elif k == "up" or k == "down": fi = posmod(fi + (1 if k == "down" else -1), frames.size()); ui.play("move")
		elif k == "l": said = ""; ui.voice.stop(); await memory()
		elif k == "a":
			if v == null: ui.play("bad"); continue
			c.queue_free(); return [roots[ri], f]
		elif k == "b" and can_back: c.queue_free(); return []
	return []
var can_back := false; var at_target := ""
func _bot_pick() -> void:
	await wait(0.35)
	if want.is_empty(): ui.pressed.emit("a"); return
	var w: String = want[0]
	if randf() < bot_wrong: ui.pressed.emit(["left", "down", "a"].pick_random()); return
	if roots[ri] != w.get_slice(":", 0): ui.pressed.emit("right")
	elif frames[fi] != w.get_slice(":", 1): ui.pressed.emit("down")
	else: ui.pressed.emit("a")
var bot_wrong := 0.0
## Help: a slow replay of the moment that fits, with no English.
func memory() -> void:
	if want.is_empty(): return
	var r: String = want[0].get_slice(":", 0); var f: String = want[0].get_slice(":", 1); var A := anim_of(r, f); var p: Panel = ui.panel(lay_hud, Rect2(850, 448, 400, 250), "ui_card"); var s := Sprite2D.new(); s.texture = ui.art(A[0]); s.hframes = A[1]; s.scale = Vector2(3, 3); s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; s.position = Vector2(170 if f == "hifil" else 200, 126); p.add_child(s)
	if f == "hifil": var g: String = {"cat":"cat_face","rat":"rat_face"}.get(at_target, "tk_dlq" if r == "dlq" else "ic_what"); ui.pic(p, g, Vector2(270, 126), 3)
	for i in A[1]:
		s.frame = i
		if i == 2: ui.say(D.verbs[r][f].w)
		await wait(0.15)
	await wait(0.5); p.queue_free()

# ---------------------------------------------------------------- acting a verb out
func anim_of(r: String, f: String) -> Array:
	return {"lbsh:paal":["a_labash",16],"lbsh:hifil":["a_hilbish",14],"lbsh:hitpael":["a_hitlabesh",18],"akl:paal":["a_akhal",16],"akl:hifil":["a_heekhil",12],"dlq:hifil":["a_hidlik",12],"ptch:paal":["a_patach",12],"str:hitpael":["a_histater",14],"str:hifil":["a_hilbish",14]}[r + ":" + f]
func play_anim(n: String, fr: int, step_t := 0.085, marks := {}) -> void:
	strip(hero, n, fr); glow.visible = n == "a_hidlik"
	for i in fr:
		hero.frame = i
		if marks.has(i): marks[i].call()
		await wait(step_t)
## target: "cat", "rat", "lamp0".. or "". Always shows what the chosen words mean.
func perform(r: String, f: String, target: String) -> void:
	var A := anim_of(r, f); var tk: String = "lamp" if target.begins_with("lamp") else target; var x: float = objs[target].x if objs.has(target) else (rat_x if target == "rat" else hx + 180 * face)
	if target != "": face = signf(x - hx) if absf(x - hx) > 8 else face; hero.flip_h = face < 0
	if target != "" and absf(x - hx) < 110 and target != "rat": await slide_to(x - 150 * face)
	var line: String = {"lbsh:paal":"coat","lbsh:hitpael":"got_dressed","akl:paal":"ate","dlq:hifil":"lit","str:hitpael":"hid","ptch:paal":"opened"}.get(r + ":" + f, r + "_" + tk); if line == "opened" and target == "box": line = "opened_box"
	var txt: String = D.lines.get(line, D.verbs[r][f].w); tell(txt, D.verbs[r][f].w); var m := {}
	match r + ":" + f:
		"lbsh:paal": m = {5: func(): ui.play("page"), 9: func(): ui.burst(at(hx, 560), ["#4f86c6", "cream"], 8, 200)}
		"lbsh:hifil", "str:hifil": m = {5: func(): ui.play("page"), 9: func(): drape(target, x)}
		"lbsh:hitpael": m = {0: func(): ui.play("page"), 6: func(): ui.play("page"), 12: func(): ui.play("shield"); ui.burst(at(hx, 540), ["gold", "teal", "cream"], 20, 360, 150)}
		"akl:paal": m = {4: func(): ui.play("move"), 7: func(): ui.play("move"), 10: func(): ui.play("move"); ui.pop("♥", at(hx, 430), "red", 40)}
		"akl:hifil": m = {6: func(): toss(x, target)}
		"dlq:hifil": m = {5: func(): ui.play("fire"); ui.burst(at(hx + 120 * face, 440), ["gold", "orange", "cream"], 16, 260, 260)}
		"ptch:paal": m = {5: func(): ui.play("door"); ui.shake = 5.0}
		"str:hitpael": m = {4: func(): ui.play("page")}
	await play_anim(A[0], A[1], 0.09, m)
	if r + ":" + f == "str:hitpael": await wait(0.5)
	else: strip(hero, FORMS[form][0], FORMS[form][1]); glow.visible = form == "lamp"
func at(x: float, y: float) -> Vector2: return Vector2(x - snappedf(cam, 4), y)
func slide_to(x: float) -> void:
	var d := signf(x - hx); var keep := face; strip(hero, FORMS[form][2], 8); face = d
	while absf(x - hx) > 8:
		hx = move_toward(hx, x, 5.5); hero.frame = int(t * 12) % 8; await get_tree().process_frame
	face = keep
func toss(x: float, target: String) -> void:
	var b := spr(front, "tk_akl", Vector2.ZERO); b.scale = Vector2(3, 3); b.centered = true; var a := Vector2(hx + 90 * face, FEET - 150); var ty := FEET - (130 if target == "rat" else (330 if target.begins_with("lamp") else 60)); var tw := create_tween()
	tw.tween_method(func(q: float): b.position = a.lerp(Vector2(x - (40 * face if target == "rat" else 0.0), ty), q) - Vector2(0, 110 * sin(q * PI)); b.rotation = q * 7, 0.0, 1.0, 0.38); await tw.finished
	if target == "" or target.begins_with("lamp"): tw = create_tween(); tw.tween_property(b, "position:y", FEET - 10, 0.3).set_ease(Tween.EASE_IN); ui.play("bad"); await wait(1.2)
	else: ui.play("coin"); ui.burst(at(x, ty), ["gold", "sand", "cream"], 8, 160)
	b.queue_free()
func drape(target: String, x: float) -> void:
	var s := spr(front, "shawl", Vector2(x, FEET - 200), 4); s.name = "shawl_" + target; s.offset = Vector2(-22, -32); ui.play("shield"); var y: float = {"rat":FEET - 92,"cat":FEET - 40}.get(target, FEET - 300 if target.begins_with("lamp") else FEET); if target == "rat": s.position.x = x - 56
	var tw := create_tween(); tw.tween_property(s, "position:y", y, 0.16); await wait(1.5)
	if is_instance_valid(s): tw = create_tween(); tw.tween_property(s, "modulate:a", 0.0, 0.3); tw.tween_callback(s.queue_free)
## Asks for a verb until one that fits is acted out. bad: what happens after a wrong one.
func cast(target: String, ok: Array, bad := Callable(), clue := Callable()) -> String:
	want = ok; tries = 0; busy = true; at_target = target
	while true:
		if clue.is_valid(): clue.call()
		var v := await pick_verb()
		if v.is_empty(): busy = false; return ""
		var k: String = v[0] + ":" + v[1]; await perform(v[0], v[1], target); var right: bool = k in ok
		if right or tries == 0: core.grade(k, right)
		if right: ui.play("good"); want = []; return k
		tries += 1; if bad.is_valid(): await bad.call(k)
		else: await cat_glare()
		if tries >= 2: await memory()
	return ""
func cat_glare() -> void:
	ui.play("meow"); bubble("glare", func(): return cat_x, ["ic_no"], 520.0, "", 1.2); await wait(1.2)
func use(id: String, x := -1.0) -> void:
	usable = [id]; goal = x if x >= 0 else objs[id].x - 90
	while true:
		var u: String = await used
		if u == id: usable = []; goal = 0; busy = true; return
func reach(x: float) -> void:
	goal = x
	while hx < x - 30 and not done: await get_tree().process_frame
	goal = 0
func checkpoint(n: int) -> void: step = n; core.s["adv"] = n; core.save()

# ---------------------------------------------------------------- the night itself
func story() -> void:
	arrow = ui.outline(ui.label(lay_hud, "►", Rect2(1180, 400, 90, 90), 64, "gold"), 12); arrow.visible = false
	await wait(0.8)
	if step == 0: await b_coat()
	if step == 1: await b_cat()
	if step == 2: await b_bread()
	if step == 3: await b_fire()
	if step == 4: await b_dark()
	if step == 5: await b_rat()
	if step == 6: await b_ghost()
func b_coat() -> void:
	max_x = 760; bumped.connect(_wind); bubble("me", func(): return hx, ["tk_lbsh", "ic_what"], 400.0, "", 5.0); await use("coat", 440); unbubble("me"); if hx > 470: face = -1
	_hide_coat(); tell(D.lines.coat, "לָבַשׁ"); await play_anim("a_labash", 16, 0.12, {5: func(): ui.play("page"), 10: func(): ui.play("shield")}); set_form("coat"); await wait(1.2)
	await learn("lbsh", "paal", Vector2(hx, 420)); bumped.disconnect(_wind); max_x = 7560; checkpoint(1); busy = false
func _wind() -> void:
	busy = true; ui.play("shield")
	for i in 26: _streak()
	bubble("me", func(): return hx, ["ic_cold", "tk_lbsh"], 400.0, "", 2.4); var tw := create_tween(); tw.tween_property(self, "hx", hx - 150, 0.7).set_ease(Tween.EASE_OUT); await wait(1.0); busy = false
func _streak() -> void:
	var r := ColorRect.new(); r.color = Color(0.65, 0.8, 0.95, 0.5); r.size = Vector2(randi_range(10, 30) * 4, 4); r.position = Vector2(1300 + randf() * 300, snappedf(randf_range(260, 700), 4)); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(r); r.z_index = 6; var tw := r.create_tween(); tw.tween_property(r, "position:x", -300.0, randf_range(0.4, 0.8)); tw.tween_callback(r.queue_free)
func b_cat() -> void:
	max_x = 2520; bubble("cat", func(): return cat_x, ["ic_cold", "tk_lbsh"], 560.0); await use("cat", cat_x - 130); unbubble("cat")
	# all the kid can do so far is put on his own coat, and the cat is not impressed
	want = ["lbsh:paal"]; await pick_verb(); want = []; await perform("lbsh", "paal", "cat"); await cat_glare(); bubble("cat", func(): return cat_x, ["cat_face", "tk_lbsh"], 560.0); busy = false
	await reach(2180); busy = true; unbubble("cat"); face = 1; await talk("ezra1", ["ic_cold", "tk_lbsh"]); await slide_to(2210)
	var s := spr(front, "shawl", Vector2(2330, FEET - 90), 4); s.offset = Vector2(-22, -16); var tw := create_tween(); tw.tween_property(s, "position", Vector2(2290, FEET - 250), 0.35); tw.tween_property(s, "position", Vector2(hx, FEET - 190), 0.3).set_ease(Tween.EASE_IN); tell(D.lines.ezra_dress, "הִלְבִּישׁ"); await tw.finished; s.queue_free(); set_form("scarf"); ui.play("shield"); ui.burst(at(hx, 520), ["teal", "cream"], 14, 260); await wait(2.0)
	await learn("lbsh", "hifil", Vector2(hx, 430)); await talk("ezra2", ["cat_face", "ic_cold"]); busy = false
	bubble("cat", func(): return cat_x, ["ic_cold", "tk_lbsh"], 560.0); await use("cat", cat_x + 130); unbubble("cat"); var k := await cast("cat", ["lbsh:hifil"])
	set_form("coat"); cat_mode = "sit"; ui.play("meow"); ui.pop("♥", at(cat_x, 520), "red", 48); await wait(1.4); cat_mode = "follow"; checkpoint(2); max_x = 7560; busy = false
func b_bread() -> void:
	max_x = 3900; await reach(3420); await use("bread", 3500); face = 1; await talk("miriam1", ["tk_akl"])
	tell(D.lines.ate, "אָכַל"); await play_anim("a_akhal", 16, 0.12, {4: func(): ui.play("move"), 7: func(): ui.play("move"), 10: func(): ui.play("move")}); strip(hero, "a_coat", 6); ui.pop("♥", at(hx, 430), "red", 40); await wait(1.0); await learn("akl", "paal", Vector2(hx, 430))
	cat_mode = "sit"; ui.play("meow"); bubble("cat", func(): return cat_x, ["cat_face", "tk_akl"], 560.0); await talk("miriam2", ["cat_face", "tk_akl"])
	# nobody teaches this one: the binyan from the scarf works on bread too
	await cast("cat", ["akl:hifil"], Callable(), func(): bubble("cat", func(): return cat_x, ["cat_face", "tk_akl"], 560.0)); unbubble("cat"); cat_mode = "eat"; await wait(1.6); ui.play("meow"); ui.pop("♥ ♥", at(cat_x, 520), "red", 48); cat_mode = "follow"; await learn("akl", "hifil", Vector2(cat_x, 470)); checkpoint(3); max_x = 7560; busy = false
func b_fire() -> void:
	max_x = 4000; busy = true; face = 1; await talk("miriam3", ["ic_dark", "tk_dlq"]); busy = false; await use("fire", 3080); face = 1; hx = 3060; tell(D.lines.lit, "הִדְלִיק"); await play_anim("a_hidlik", 12, 0.13, {5: func(): ui.play("fire"); ui.burst(at(3170, 480), ["gold", "orange", "cream"], 18, 260, 260)}); set_form("lamp"); await wait(0.8)
	await learn("dlq", "hifil", Vector2(hx, 430)); checkpoint(4); max_x = 7560; busy = false
func b_dark() -> void:
	max_x = 5160; ui.song("gate")
	await light_lamp(0); await light_lamp(1)
	# something is here
	busy = true; ui.music.stop(); ui.cur_music = ""; await wait(0.8); ghost = Vector2(hx + 900, 420); summon(34); ui.shake = 6.0; await glide(Vector2(hx + 520, 430), 2.2); flicker(3); cat_mode = "lump"; ui.play("meow"); tell(D.lines.cat_hid, "הִסְתַּתֵּר"); await wait(2.4)
	await learn("str", "hitpael", Vector2(cat_x, 520))
	while true:
		bubble("me", func(): return hx, ["ghost_face", "tk_str"], 420.0); want = ["str:hitpael"]; tries = 0; var v := await pick_verb(); unbubble("me"); await perform(v[0], v[1], ""); 
		if v == ["str", "hitpael"]: break
		await glide(Vector2(hx + 60, 470), 0.8); ui.play("hurt"); extra_dark = 0.7; act_hurt(); await wait(0.9); ui.play("shield"); await glide(Vector2(hx + 520, 430), 1.4); extra_dark = 0.0; await memory()
	core.grade("str:hitpael", true); mask_t = 0.0; await glide(Vector2(hx + 40, 400), 2.0); show_mask(hx + 60, 300, 2); await wait(1.4); await glide(Vector2(hx - 900, 380), 2.4); smoke_n = 0; ghost_on = false; await wait(0.6); set_form("lamp"); cat_mode = "follow"; ui.play("good"); ui.song("gate"); busy = false
	await light_lamp(2); checkpoint(5); max_x = 7560
func light_lamp(i: int) -> void:
	var id := "lamp%d" % i; await use(id, LAMP_X[i] - 110); await cast(id, ["dlq:hifil"], func(_k): await cat_glare()); create_tween().tween_property(lits[i], "modulate:a", 1.0, 0.6); ui.burst(at(LAMP_X[i], 420), ["gold", "orange", "cream"], 22, 300, 260); await wait(0.6); busy = false
func act_hurt() -> void: strip(hero, "hero", 12); hero.frame = 10; ui.flash(hero)

# ---------------------------------------------------------------- the hungry one at the gate
func b_rat() -> void:
	max_x = 5420; min_x = 5020; hearts = 3; await reach(5380); busy = true; face = 1; cat_mode = "sit"; ui.song("battle"); ui.shake = 8.0; ui.play("crit"); named[D.nouns.rat] = true; ui.say(D.nouns.rat); var l: Label = ui.outline(ui.label(lay_hud, D.nouns.rat, Rect2(700, 180, 400, 90), 72, "red"), 14); await wait(1.8); l.queue_free(); hearts_ui()
	await rat_turn(["akl:hifil"], ["tk_akl"], "hungry"); await rat_grow()
	ui.play("shield"); await rat_act(); set_form("coat"); extra_dark = 0.72; await rat_turn(["dlq:hifil"], ["ic_dark", "tk_dlq"], "dark"); extra_dark = 0.0; set_form("lamp"); await rat_hurt()
	await rat_turn(["akl:hifil"], ["tk_akl"], "hungry"); await rat_grow()
	await rat_turn(["str:hitpael"], ["ic_claw", "tk_str"], "leap"); await rat_leap(); set_form("lamp")
	await rat_turn(["lbsh:hifil", "akl:hifil", "str:hifil"], ["ic_dizzy"], "dizzy"); if want_last != "akl:hifil": await rat_blind()
	else: await rat_grow()
	await rat_turn(["akl:hifil"], ["tk_akl", "tk_akl"], "hungry"); rat_fat = 3; await rat_grow(); await rat_pop(); hearts_ui(false); checkpoint(5)
	# the key opens the gate
	max_x = 5900; min_x = 60; ui.song("camp"); busy = false; await use("door", 5830); face = 1; hx = 5830; tell(D.lines.opened, "פָּתַח"); await play_anim("a_patach", 12, 0.12, {5: func(): ui.play("door"); ui.shake = 8.0; create_tween().tween_property(opened, "modulate:a", 1.0, 0.7)}); set_form("lamp"); await wait(1.4); await learn("ptch", "paal", Vector2(5960, 360)); checkpoint(6); max_x = 7560; cat_mode = "follow"; objs.door.on = false; busy = false
var want_last := ""
func hearts_ui(on := true) -> void:
	var old := lay_hud.get_node_or_null("hearts")
	if old: old.name = "x"; old.queue_free()
	if not on: return
	var c := Control.new(); c.name = "hearts"; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(c)
	for i in 3: var h: TextureRect = ui.pic(c, "ic_heart", Vector2(24 + i * 56, 20), 2.2); h.modulate = Color.WHITE if i < hearts else Color(0.25, 0.2, 0.3)
func rat_turn(ok: Array, pics: Array, mood: String) -> void:
	if mood == "leap": strip_rat(); rat_seq = [1]; rat.frame = 6; rat_shake = 4.0
	bubble("rat", func(): return rat_x, pics, 330.0 - rat_fat * 26)
	want_last = await cast("rat", ok, func(_k): await rat_bite(), func(): bubble("rat", func(): return rat_x, pics, 330.0 - rat_fat * 26)); unbubble("rat"); rat_shake = 0.0; rat_seq = []; busy = true
func strip_rat() -> void: strip(rat, "rat" if rat_fat == 0 else "rat_fat%d" % rat_fat, 12)
func rat_grow() -> void:
	rat_seq = [1]
	for i in 6:
		rat.frame = [7, 6][i % 2]; ui.play("move"); await wait(0.11)
	rat_fat = mini(4, rat_fat + 1); strip_rat(); var b := rat.scale; rat.scale = b * Vector2(1.12, 0.92); create_tween().tween_property(rat, "scale", b, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT); ui.play("hit"); ui.shake = 5.0; ui.burst(at(rat_x, 600), ["sand", "gold"], 12, 260); rat_seq = []; await wait(0.7)
func rat_act() -> void:
	rat_seq = [1]
	for f in [6, 6, 7, 8, 8, 9]:
		rat.frame = f; await wait(0.12)
	rat_seq = []
func rat_hurt() -> void:
	rat_seq = [1]; rat.frame = 10; ui.flash(rat); ui.play("fire"); ui.shake = 8.0; ui.burst(at(rat_x - 40, 580), ["orange", "gold", "red"], 26, 420, 200); var x := rat_x; var tw := create_tween(); tw.tween_property(self, "rat_x", x + 70, 0.12); tw.tween_property(self, "rat_x", x, 0.6); tw.parallel().tween_property(self, "rat_y", 0.0, 0.3); await wait(1.0); rat_seq = []
func rat_bite() -> void:
	var x := rat_x; rat_seq = [1]; rat.frame = 6; await wait(0.35); rat.frame = 7; var tw := create_tween(); tw.tween_property(self, "rat_x", hx + 150, 0.14); await tw.finished; rat.frame = 8; hearts -= 1; ui.play("hurt"); ui.shake = 9.0; act_hurt(); hearts_ui(); await wait(0.5); tw = create_tween(); tw.tween_property(self, "rat_x", x, 0.4); await tw.finished; rat_seq = []
	if hearts <= 0:
		hero.frame = 11; ui.play("lose"); await wait(1.4); cat_mode = "follow"; ui.play("meow"); ui.pop("♥ ♥ ♥", at(hx, 480), "red", 54); hearts = 3; hearts_ui(); ui.play("heal"); await wait(0.9); cat_mode = "sit"
	set_form(form)
func rat_leap() -> void:
	rat_seq = [1]; rat.frame = 7; ui.play("crit"); var x := rat_x; var tw := create_tween(); tw.tween_method(func(q: float): rat_x = lerpf(x, hx - 330, q); rat_y = 330 * sin(q * PI), 0.0, 1.0, 0.75); await tw.finished; ui.play("hit"); ui.shake = 16.0; rat.frame = 10; rat_y = 0; ui.burst(at(rat_x, 640), ["sand", "brown", "cream"], 30, 460); await wait(0.9); rat.frame = 11; await wait(0.7); rat.frame = 6; face = 1
	tw = create_tween(); tw.tween_method(func(q: float): rat_x = lerpf(hx - 330, x, q); rat_y = 200 * sin(q * PI), 0.0, 1.0, 0.6); await tw.finished; rat_y = 0; rat_seq = []
func rat_blind() -> void:
	rat_seq = [1]; var x := rat_x
	for i in 3:
		var tw := create_tween(); rat.frame = 7; tw.tween_property(self, "rat_x", x + (150 if i % 2 == 0 else -40), 0.22); await tw.finished; ui.play("hit"); ui.shake = 10.0; rat.frame = 10; ui.burst(at(rat_x, 580), ["sand", "cream"], 14, 320); await wait(0.25)
	rat_x = x; rat_seq = []
func rat_pop() -> void:
	rat_seq = [1]
	for i in 16:
		rat_shake = 2.0 + i * 0.8; rat.scale = Vector2(S, S) * (1.0 + 0.02 * i + 0.04 * (i % 2)); rat.frame = 10 if i % 4 < 2 else 0; await wait(0.09)
	rat_shake = 0; ui.play("crit"); ui.play("win"); ui.shake = 26.0
	for i in 4: ui.burst(at(rat_x + randf_range(-90, 90), 560 - i * 30), ["sand", "gold", "cream"], 36, 760, 260)
	rat.scale = Vector2(S, S); rat_fat = 0; strip_rat(); rat.frame = 11; await wait(1.4); bubble("rat", func(): return rat_x, ["ic_dizzy"], 560.0, "", 1.4); await wait(1.5); rat.flip_h = true; rat_seq = []
	var tw := create_tween(); tw.tween_property(self, "rat_x", rat_x + 900, 1.3).set_ease(Tween.EASE_IN); await tw.finished; rat.visible = false

# ---------------------------------------------------------------- the ghost
func summon(n: int) -> void:
	ghost_on = true; smoke_n = n
	while smoke.size() < n:
		var p := spr(front, "smoke", Vector2(-999, 0), 6); p.centered = true; p.offset = Vector2.ZERO; p.frame = randi() % 5; p.scale = Vector2(S, S) * [1, 1, 2].pick_random(); smoke.append([p, randf() * TAU, randf_range(0.2, 1.0), randf_range(0.4, 1.3), ghost])
func _smoke(dt: float) -> void:
	for i in smoke.size():
		var q = smoke[i]; q[1] += dt * q[3]; var r: float = 230 * q[2]; var goalp := ghost + Vector2(cos(q[1]) * r * 1.3, sin(q[1] * 1.4) * r * 0.9 + 60 * q[2]); q[4] = q[4].lerp(goalp, minf(1, dt * (1.0 + 3.0 * (1 - q[2])))); q[0].position = q[4].snapped(Vector2(4, 4)); q[0].modulate.a = move_toward(q[0].modulate.a, (0.92 if i < smoke_n else 0.0), dt * 1.4)
	mask_t -= dt; mask.modulate.a = move_toward(mask.modulate.a, 0.95 if mask_t > 0 else 0.0, dt * (3.0 if mask_t > 0 else 2.0)); mask.position.y += sin(t * 1.7) * dt * 14
	if ghost_on and mask_t < -1.5 and fighting: show_mask(ghost.x + randf_range(-230, 200), ghost.y + randf_range(-150, 90), -1)
var fighting := false
func show_mask(x: float, y: float, fr: int) -> void: mask.position = Vector2(x, y + 180).snapped(Vector2(4, 4)); mask.frame = clampi(2 + int(signf(x - hx)) * -1 + randi_range(-1, 1), 0, 4) if fr < 0 else fr; mask_t = randf_range(1.0, 1.9)
func glide(to: Vector2, d: float) -> void: var tw := create_tween(); tw.tween_property(self, "ghost", to, d).set_trans(Tween.TRANS_SINE); await tw.finished
func flicker(n: int) -> void:
	for i in n:
		extra_dark = 0.6; await wait(0.09); extra_dark = 0.15; await wait(0.12)
	extra_dark = 0.3
func b_ghost() -> void:
	await reach(6950); busy = true; face = 1; min_x = 6500; ui.music.stop(); ui.cur_music = ""; cat_x = maxf(cat_x, hx - 240); cat_mode = "sit"; await flicker(4); ghost = Vector2(7700, 380); summon(46); ui.song("boss"); await glide(Vector2(7340, 400), 2.4); show_mask(7300, 250, 1); await wait(1.2); await talk("ghost1", ["tk_lbsh", "tk_akl", "tk_dlq"]) 
	# it takes the coat, the light and the pictures: only the words are left
	await glide(Vector2(hx, 430), 1.0); ui.play("hurt"); ui.shake = 12.0; set_form("cold"); cat_mode = "curl"; cat.modulate = Color(0.8, 0.85, 1.0); extra_dark = 0.45; act_hurt(); await wait(0.6); set_form("cold"); await glide(Vector2(7360, 400), 1.2); extra_dark = 0.62; fighting = true
	for x in ["tk_lbsh", "tk_akl", "tk_dlq", "tk_str"]:
		var im := spr(front, x, Vector2(hx, 500)); var tw := create_tween(); tw.tween_property(im, "position", ghost + Vector2(randf_range(-80, 80), randf_range(-60, 60)), 0.9).set_ease(Tween.EASE_IN); tw.tween_callback(im.queue_free)
	await wait(1.2)
	await g_round("", ["lbsh:hitpael"], ["hero_cold", "ic_cold"], func(): return hx); set_form("coat"); blind = true; await ghost_hit()
	await g_round("cat", ["lbsh:hifil"], ["cat_face", "ic_cold"], func(): return cat_x); cat.modulate = Color.WHITE; cat_mode = "sit"; await ghost_hit()
	await g_round("lamp3", ["dlq:hifil"], ["ic_dark"], func(): return hx); extra_dark = 0.0; set_form("lamp"); await ghost_hit()
	await g_round("cat", ["akl:hifil"], ["cat_face", "ic_hungry"], func(): return cat_x); cat_mode = "eat"; await wait(1.2); cat_mode = "sit"; await ghost_hit()
	await glide(Vector2(hx + 330, 430), 1.0); await g_round("", ["str:hitpael"], ["ghost_face", "ic_claw"], func(): return hx); await glide(Vector2(hx - 500, 380), 1.2); set_form("lamp"); await glide(Vector2(7360, 360), 1.0); await ghost_hit(); 
	# gone, but it leaves its box behind
	fighting = false; show_mask(7330, 260, 2); mask_t = 1.6; ui.play("crit"); ui.shake = 20.0; smoke_n = 0; ghost_on = false; await wait(1.5); ui.burst(at(7330, 420), ["purple", "cream", "#643080"], 60, 700); await wait(0.8); blind = false; ui.song("camp")
	var bx := spr(world, "adv_box", Vector2(7330, FEET), 2); obj("box", 7330, bx); min_x = 6500; busy = false; blind = true; await use("box", 7210); hx = minf(hx, 7210); face = 1; await cast("box", ["ptch:paal"], func(_k): await cat_glare()); blind = false; bx.frame = 1; ui.play("win"); await dawn()
func g_round(target: String, ok: Array, pics: Array, xf: Callable) -> void:
	if target == "lamp3": objs["lamp3"] = {"x":hx + 200,"node":null,"on":false}
	await cast(target, ok, func(_k): await glide(Vector2(hx + 120, 430), 0.5); ui.play("hurt"); ui.shake = 8.0; await glide(Vector2(7360, 400), 0.9), func(): bubble("g", xf, pics, 520.0 if target == "cat" else 440.0)); unbubble("g"); busy = true
func ghost_hit() -> void:
	ui.play("hit"); ui.shake = 9.0; show_mask(ghost.x + randf_range(-160, 160), ghost.y - 120, 2); ui.flash(mask, Color(3, 3, 3)); smoke_n = maxi(10, smoke_n - 7); ui.burst(at(ghost.x, ghost.y), ["purple", "#643080", "cream"], 24, 520); var g := ghost; await glide(g + Vector2(90, -30), 0.25); await glide(g, 0.6)
## Morning: every word comes back out of the box and acts itself out once more.
func dawn() -> void:
	busy = true; var r := ColorRect.new(); r.color = Color("#ee8f2c"); r.color.a = 0.0; r.size = Vector2(1280, 800); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.z_index = 5; add_child(r); create_tween().tween_property(r, "color:a", 0.16, 3.0); create_tween().tween_property(sky, "modulate", Color(2.6, 1.7, 1.6), 3.0)
	for i in 5:
		ui.burst(at(7330, 600), ["gold", "cream", "orange", "teal"], 26, 620, 420); await wait(0.3)
	objs.ezra.x = hx - 330; objs.ezra.node.position.x = objs.ezra.x; await talk("ezra3", []); await wait(0.4); core.s["adv_done"] = true; core.s["adv"] = 0; core.save(); await gallery(); finish()
func gallery() -> void:
	ui.wipe(lay_hud); tag = Label.new(); lay_hud.add_child(tag); prompt_box = Control.new(); lay_hud.add_child(prompt_box); bubbles.clear(); var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; lay_hud.add_child(c); ui.dim(0.72); lay_hud.move_to_front(); var all := []
	for q in ["lbsh:paal", "lbsh:hifil", "lbsh:hitpael", "akl:paal", "akl:hifil", "dlq:hifil", "str:hitpael", "ptch:paal"]: all.append(q)
	var ss := []; var rs := []
	for i in all.size():
		var q: String = all[i]; var x := 40 + (i % 4) * 304; var y := 90 + (i / 4) * 310; var v: Dictionary = D.verbs[q.get_slice(":", 0)][q.get_slice(":", 1)]; ui.panel(c, Rect2(x, y, 288, 290)); var A := anim_of(q.get_slice(":", 0), q.get_slice(":", 1)); var s := Sprite2D.new(); s.texture = ui.art(A[0]); s.hframes = A[1]; s.scale = Vector2(3, 3); s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; s.position = Vector2(x + 144, y + 112); c.add_child(s); ss.append([s, A[1]]); var l := rich(c, "", "", Rect2(x, y + 206, 288, 74), 46); l.text = "[center]" + seg_bb(v.seg) + "[/center]"; ui.hit(c, Rect2(x, y, 288, 290), "#%d" % i); rs.append(Rect2(x, y, 288, 290))
	ui.hint_bar(c, [["a", " "]], 740)
	var cur := 0; var fr := Timer.new(); fr.wait_time = 0.1; add_child(fr); fr.timeout.connect(func(): for z in ss: z[0].frame = int(t * 9) % (z[1] + 5) if int(t * 9) % (z[1] + 5) < z[1] else z[1] - 1); fr.start()
	if bot: await wait(4.0); return
	while true:
		var k: String = await ui.pressed
		if k.begins_with("#"): cur = int(k.substr(1)); ui.say(D.verbs[all[cur].get_slice(":", 0)][all[cur].get_slice(":", 1)].w)
		elif k in ["a", "start", "b"]: ui.play("ok"); return
		elif k in ["left", "right", "up", "down"]: cur = posmod(cur + {"left":-1, "right":1, "up":-4, "down":4}[k], all.size()); ui.say(D.verbs[all[cur].get_slice(":", 0)][all[cur].get_slice(":", 1)].w); ss[cur][0].modulate = Color(1.6, 1.6, 1.6); create_tween().tween_property(ss[cur][0], "modulate", Color.WHITE, 0.4)
