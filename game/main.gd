extends "res://game/ui.gd"
## Screens and the run itself, written as one readable flow (each screen awaits input).
var REGIONS := []; var FOES := {}; var RELICS := {}; var WHO := {}
const Core := preload("res://game/core.gd")
var R := {}   # the current run
var B := {}   # the current battle
var speed := 1.0; var slow_n := 0
var auto := false; var auto_acc := 0.9; var asking := false

func _ready() -> void:
	randomize(); core = Core.new(); _setup(); REGIONS = core.world.regions; FOES = core.world.foes; RELICS = core.world.relics; WHO = core.world.who
	auto = "--autoplay" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): _shots(a.substr(8))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="): speed = float(a.substr(8)); Engine.time_scale = speed
		if a.begins_with("--demo="): demo.call_deferred(a.substr(7)); return
		if a.begins_with("--acc="): auto_acc = float(a.substr(6))
	if auto: _autoplay()
	else: preload("res://game/steam_art.gd").install()
	flow()
func flow() -> void:
	while true:
		await title()
		var n: int = await start_menu()
		if n < 0: continue
		if n < 9: await adventure(n)
		else: break
	if not core.s.seen.has("intro"):
		bg("bg_camp"); song("camp"); await scene("intro"); core.s.seen["intro"] = true; core.save()
	while true: await camp()

## The new walkable area comes first; the card-battle dungeon is still there.
func start_menu() -> int:
	bg("bg_title"); fade(false); var at := int(core.s.get("adv", 0)); var it := []
	if at > 0: it.append({"t":"Continue","icon":"tk_lbsh"})
	it += [{"t":"The Cold Night","sub":"New: walk, watch and use words","icon":"tk_dlq"}, {"t":"The tunnels","sub":"The first version, with maps and cards","icon":"ic_sword"}, {"t":"Quit","icon":"ic_cross_x"}]; var rs := []
	for i in it.size(): rs.append(Rect2(370, 230 + i * 116, 540, 100))
	var k: int = await menu(hud, it, rs, 0); await fade(true)
	if k < 0: return -1
	if at > 0: k -= 1
	if k == 2: core.save(); get_tree().quit()
	return at if k < 0 else (0 if k == 0 else 9)
func adventure(from := 0, robot := false, wrong := 0.0) -> void:
	var a = preload("res://game/adventure.gd").new(); a.bot = robot; a.bot_wrong = wrong; a.start(self, from); await a.over; await fade(true); a.queue_free(); wipe(hud); wipe(over)
# ---------- title, camp, book, settings ----------
func title() -> void:
	bg("bg_title"); song("title")
	outline(label(hud, "Shoresh Dungeon", Rect2(140, 70, 1000, 120), 96, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f), 20)
	outline(label(hud, "מַסַּע הַשֳּׁרָשִׁים", Rect2(140, 185, 1000, 80), 58, "cream"), 14)
	var l := outline(prompt(hud, "Press A to begin", "Press Enter to begin", Rect2(340, 640, 600, 60), 34)); hit(hud, Rect2(0, 0, 1280, 800), "a")
	var tw := create_tween().set_loops(); tw.tween_property(l, "modulate:a", 0.3, 0.9); tw.tween_property(l, "modulate:a", 1.0, 0.9)
	outline(label(hud, "Version " + version(), Rect2(20, 756, 400, 32), 18, "sand", HORIZONTAL_ALIGNMENT_LEFT), 6)
	await until(["a", "start"]); tw.kill(); play("ok"); await fade(true)
func version() -> String: return FileAccess.get_file_as_string("res://game/version.txt").strip_edges() if FileAccess.file_exists("res://game/version.txt") else "dev"
func camp() -> void:
	bg("bg_camp"); song("camp")
	sprite("npc_ezra", Vector2(300, 700), 6); sprite("npc_miriam", Vector2(980, 700), 6); sprite("npc_pilpel", Vector2(810, 716), 6).scale = Vector2(3, 3); sprite("hero", Vector2(620, 712)); fade(false)
	var tot: Dictionary = core.totals(); panel(hud, Rect2(20, 20, 400, 92))
	label(hud, "Words met  %d      Mastered  %d" % [tot.met, tot.known], Rect2(40, 34, 360, 34), 22, "cream"); label(hud, "Runs  %d      Bosses beaten  %d" % [core.s.runs, core.s.wins], Rect2(40, 66, 360, 34), 20, "sand")
	var it := [{"t":"Enter the tunnels","icon":"ic_lamp"},{"t":"Root book","icon":"ic_book"},{"t":"Talk","icon":"ic_story"},{"t":"Settings","icon":"ic_star"},{"t":"Quit","icon":"ic_mystery"}]; var rs := []
	for i in it.size(): rs.append(Rect2(856, 20 + i * 80, 404, 72)); it[i].sz = 28
	await new_menu_words()
	match await menu(hud, it, rs, 0, false):
		0: await start_run()
		1: await book()
		2: await talk()
		3: await settings()
		4: core.save(); get_tree().quit()
## Tells you which menu words have just turned Hebrew.
func new_menu_words() -> void:
	var n: int = core.menu_open(); var had := int(core.s.get("menu_seen", 0))
	if core.s.menus != "grow" or n <= had: return
	core.s["menu_seen"] = n; core.save(); var ls: Array = core.menu_order.slice(had, n).slice(-4); var c := Control.new(); c.size = Vector2(1280, 800); c.mouse_filter = MOUSE_FILTER_IGNORE; over.add_child(c)
	panel(c, Rect2(240, 150, 800, 480), "ui_parch"); label(c, "These menu words are now Hebrew", Rect2(280, 176, 720, 60), 38, "orange", HORIZONTAL_ALIGNMENT_CENTER, px_f)
	for i in ls.size(): label(c, core.menu_he[ls[i]], Rect2(640, 250 + i * 66, 360, 58), 38, "ink"); label(c, ls[i] + " ", Rect2(280, 250 + i * 66, 350, 58), 26, "brown")
	prompt(c, "Hold the View button to see the English", "Hold Tab to see the English", Rect2(280, 520, 720, 34), 22, "brown"); hint_bar(c, [["a", "Got it"]], 566, 1010); hit(c, Rect2(240, 150, 800, 400), "a"); await until(["a"]); play("page"); c.queue_free()
func talk() -> void:
	wipe(hud); var who := ["ezra", "miriam", "pilpel"]; var i := await menu(hud, [{"t":"עֶזְרָא","icon":"p_ezra","isc":2.0,"sub":"The old scribe"},{"t":"מִרְיָם","icon":"p_miriam","isc":2.0,"sub":"From the market"},{"t":"פִּלְפֵּל","icon":"p_pilpel","isc":2.0,"sub":"Pepper the cat"}], [Rect2(80, 120, 350, 150), Rect2(465, 120, 350, 150), Rect2(850, 120, 350, 150)])
	if i < 0: return
	wipe(hud); var ln: Array = core.story.chat[who[i]].pick_random(); await line(who[i], ln[0], ln[1])
func scene(id: String) -> void:
	for l in core.story.scenes[id]: await line(l[0], l[1], l[2])
	wipe(over)
func line(who: String, he: String, en: String) -> void:
	wipe(over); panel(over, Rect2(40, 540, 1200, 236), "ui_panel"); var w = WHO[who]; panel(over, Rect2(60, 420, 216, 216), "ui_parch")
	var im := pic(over, w[1], Vector2(72, 432), 3)
	if w[1].begins_with("boss"): var at := AtlasTexture.new(); at.atlas = art(w[1]); at.region = Rect2(8, 8, 84, 84); im.texture = at; im.size = Vector2(192, 192)
	label(over, w[0], Rect2(60, 640, 216, 50), 34, "gold")
	var h := label(over, he, Rect2(300, 556, 910, 110), 48, "cream"); var e := label(over, en, Rect2(300, 668, 910, 50), 26, "sand"); e.visible = false
	hint_bar(over, [["l", "Hear again"], ["y", "English"], ["a", "Next"]], 722, 1216); hit(over, Rect2(300, 556, 910, 160), "a")
	if who == "pilpel": play("meow")
	else: say(who + "|" + he)
	h.visible_ratio = 0; create_tween().tween_property(h, "visible_ratio", 1.0, clampf(he.length() * 0.02, 0.2, 1.2))
	while true:
		match await until(["a", "y", "l"]):
			"y": e.visible = not e.visible
			"l": say(who + "|" + he)
			_: play("page"); break
func settings() -> void:
	var cur := 0; var nk := {"fade":"Fades as you learn","always":"Always shown","never":"Never shown"}
	while true:
		wipe(hud); dim(0.55); label(hud, "Settings", Rect2(340, 40, 600, 80), 56, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f)
		var it := [{"t":"Music:  %d%%" % roundi(core.s.music * 100)}, {"t":"Voice:  %d%%" % roundi(core.s.voice * 100)}, {"t":"Nikud:  " + nk[core.s.nikud]}, {"t":"Speed bonus timer:  " + ("On" if core.s.timer else "Off")}, {"t":"Menus:  " + {"grow":"Turn Hebrew as you learn","english":"English","hebrew":"All Hebrew"}[core.s.menus]}]; var rs := []
		for i in it.size(): rs.append(Rect2(290, 140 + i * 108, 700, 92))
		hint_bar(hud, [["a", "Change"], ["b", "Back"]]); cur = await menu(hud, it, rs, cur)
		match cur:
			-1: core.save(); return
			0: core.s.music = fmod(core.s.music + 0.2, 1.2) if core.s.music < 0.99 else 0.0; music.volume_db = linear_to_db(maxf(0.001, core.s.music * 0.6))
			1: core.s.voice = fmod(core.s.voice + 0.25, 1.25) if core.s.voice < 0.99 else 0.0; say("הִתְלַבֵּשׁ")
			2: core.s.nikud = {"fade":"always","always":"never","never":"fade"}[core.s.nikud]
			3: core.s.timer = not core.s.timer
			4: core.s.menus = {"grow":"hebrew","hebrew":"english","english":"grow"}[core.s.menus]
func book() -> void:
	var cur := 0; var rs: Array = core.roots; var page := 0
	while true:
		wipe(hud); wipe(stage); bg("bg_map"); page = cur / 9; var r = rs[cur]; var open: bool = r.tier <= core.tier()
		for i in range(page * 9, mini(rs.size(), page * 9 + 9)):
			var x = rs[i]; var ok: bool = x.tier <= core.tier(); var y := 76 + (i - page * 9) * 74; var p := panel(hud, Rect2(76, y, 270, 68), "ui_card_sel" if i == cur else "ui_card")
			label(p, x.root if ok else "?", Rect2(12, 6, 246, 54), 38, "ink"); hit(hud, Rect2(76, y, 270, 68), "#%d" % i)
		panel(hud, Rect2(362, 46, 856, 696), "ui_parch"); label(hud, r.root if open else "?", Rect2(530, 60, 520, 84), 68, "ink"); label(hud, ("Idea: " + r.idea) if open else "Beat the boss of %s to unlock this root" % (REGIONS[clampi(int(r.tier) - 2, 0, REGIONS.size() - 1)].name), Rect2(380, 138, 820, 40), 24, "brown")
		if open:
			var n: int = r.verbs.size(); var w := 820.0 / n
			for i in n:
				var v = r.verbs[i]; var x0 := 380 + i * w; pic(hud, core.icon(v.b), Vector2(x0 + 8, 184), 2); label(hud, core.bname(v.b), Rect2(x0 + 60, 184, w - 60, 28), 22, "orange", HORIZONTAL_ALIGNMENT_LEFT); label(hud, v.en, Rect2(x0 + 60, 210, w - 66, 28), 20, "brown", HORIZONTAL_ALIGNMENT_LEFT)
				var pp: Array = v.get("persons", core.PERSONS); var k := 0
				for q in ["i", "ym", "yf", "he", "she", "we", "they"]:
					if not q in pp: continue
					label(hud, core.form(v, q), Rect2(x0 + 84, 246 + k * 42, w - 96, 42), 32, "ink"); label(hud, {"i":"I","ym":"you m.","yf":"you f.","he":"he","she":"she","we":"we","they":"they"}[q], Rect2(x0 + 4, 246 + k * 42, 76, 42), 18, "brown", HORIZONTAL_ALIGNMENT_LEFT); k += 1
				for m in 5: var d := ColorRect.new(); d.color = col("orange") if m < core.box(core.vkey(r, v)) else col("sand"); d.position = Vector2(x0 + 84 + m * 24, 548); d.size = Vector2(16, 8); hud.add_child(d)
			var nw: float = 820.0 / mini(3, r.nouns.size())
			for i in r.nouns.size():
				var nn = r.nouns[i]; var got: bool = core.s.nouns.has(nn[0]); var at := Vector2(380 + (i % 3) * nw, 572 + (i / 3) * 78)
				label(hud, nn[0] if got else "???", Rect2(at.x, at.y, nw, 44), 32, "ink"); label(hud, nn[1] if got else "not found yet", Rect2(at.x, at.y + 42, nw, 28), 18, "brown")
		hint_bar(hud, [["l", "Hear"], ["b", "Back"]], 756); var k2: String = await pressed; var hk := 0
		if k2.begins_with("#"): cur = int(k2.substr(1))
		match k2:
			"b": return
			"up": cur = posmod(cur - 1, rs.size()); play("move")
			"down": cur = posmod(cur + 1, rs.size()); play("move")
			"l", "a":
				if open:
					for v in r.verbs: say(v.he); await wait(1.15)

## Full-screen cutscene: 12 hand-timed frames, letterboxed. Skippable with A.
func cinematic(id: String, title_he := "", title_en := "") -> void:
	if not ResourceLoader.exists("res://game/art/%s.png" % id): return
	var tm = JSON.parse_string(FileAccess.get_file_as_string("res://game/art/cin.json")) if FileAccess.file_exists("res://game/art/cin.json") else {}; var d: Array = tm.get(id, [])
	var c := Control.new(); c.size = Vector2(1280, 800); c.mouse_filter = MOUSE_FILTER_IGNORE; c.z_index = 50; add_child(c); var x := TextureRect.new(); var at := AtlasTexture.new(); at.atlas = art(id); at.region = Rect2(0, 0, 320, 200); x.texture = at; x.size = Vector2(1280, 800); x.stretch_mode = TextureRect.STRETCH_SCALE; x.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; x.texture_filter = TEXTURE_FILTER_NEAREST; c.add_child(x)
	for y in [0, 730]: var b := ColorRect.new(); b.color = Color("#0c0910"); b.position = Vector2(0, y); b.size = Vector2(1280, 70); c.add_child(b)
	hint_bar(c, [["a", "Skip"]], 748); var skip := [false]; var f := func(k): skip[0] = skip[0] or k == "a"
	pressed.connect(f)
	var cols := int(at.atlas.get_width() / 320.0); var total := cols * int(at.atlas.get_height() / 200.0); var clock := 0.0; var t0 := t
	for i in total:
		at.region = Rect2((i % cols) * 320, (i / cols) * 200, 320, 200); var n: float = d[i] if i < d.size() else 0.08
		if i == int(total * 0.45): play("door")
		clock += n
		while t - t0 < clock and not skip[0]: await get_tree().process_frame   # one shared clock, so timing never drifts
		if skip[0]: break
	if title_he != "" and not skip[0]:
		at.region = Rect2((cols - 1) * 320, at.atlas.get_height() - 200, 320, 200); play("door"); var a := outline(label(c, title_he, Rect2(140, 520, 1000, 110), 84, "cream"), 16); var e := outline(label(c, title_en, Rect2(140, 626, 1000, 60), 36, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f), 12); a.modulate.a = 0; e.modulate.a = 0
		var tw := create_tween(); tw.tween_property(a, "modulate:a", 1.0, 0.5); tw.parallel().tween_property(e, "modulate:a", 1.0, 0.5).set_delay(0.3); await wait(2.2)
	pressed.disconnect(f); c.queue_free()
func slowmo(d := 0.5, k := 0.25) -> void:
	slow_n += 1; Engine.time_scale = speed * k; await get_tree().create_timer(d, true, false, true).timeout; slow_n -= 1
	if slow_n == 0: Engine.time_scale = speed

# ---------- lessons ----------
func lesson(id: String) -> void:
	if core.s.seen.has("L" + id): return
	core.s.seen["L" + id] = true; var bw = core.world.binyanim[id]; var l: Array = [bw.name, bw.icon] + bw.lesson; var c := Control.new(); c.size = Vector2(1280, 800); c.mouse_filter = MOUSE_FILTER_IGNORE; over.add_child(c)
	panel(c, Rect2(240, 120, 800, 540), "ui_parch"); pic(c, l[1], Vector2(290, 160), 4); label(c, l[0], Rect2(400, 160, 480, 96), 64, "orange", HORIZONTAL_ALIGNMENT_CENTER, px_f)
	label(c, l[2], Rect2(300, 262, 680, 100), 28, "ink"); label(c, l[3], Rect2(300, 366, 680, 100), 76, "ink"); label(c, l[4], Rect2(300, 462, 680, 40), 28, "brown"); label(c, l[5], Rect2(300, 516, 680, 40), 28, "orange")
	hint_bar(c, [["l", "Hear"], ["a", "Got it"]], 592, 1010); hit(c, Rect2(240, 120, 800, 460), "a"); say(l[3])
	while await until(["a", "l"]) == "l": say(l[3])
	play("page"); c.queue_free()
func tip(txt: String, title_t := "Good to know") -> void:
	var c := Control.new(); c.size = Vector2(1280, 800); c.mouse_filter = MOUSE_FILTER_IGNORE; over.add_child(c); panel(c, Rect2(240, 230, 800, 320), "ui_parch"); label(c, title_t, Rect2(280, 256, 720, 60), 46, "orange", HORIZONTAL_ALIGNMENT_CENTER, px_f); label(c, txt, Rect2(300, 320, 680, 150), 28, "ink")
	hint_bar(c, [["a", "OK"]], 486, 1010); hit(c, Rect2(240, 230, 800, 320), "a"); await until(["a"]); play("page"); c.queue_free()

# ---------- questions ----------
## Shows a question; returns {ok, fast}. opts: time, silent
func ask(q: Dictionary, o := {}) -> Dictionary:
	wipe(over); var n: int = q.options.size(); var parch := panel(over, Rect2(300, 76, 680, 176), "ui_parch"); var lis: bool = q.get("listen", false)
	var big: String = q.he_title if q.he_title != "" else q.title
	if lis: pic(parch, "ic_sound", Vector2(294, 20), 4); label(parch, q.sub, Rect2(24, 122, 632, 36), 22, "brown")
	elif q.he_title != "" and q.title != "": label(parch, big, Rect2(24, 10, 632, 74), 44, "ink"); label(parch, q.title, Rect2(24, 84, 632, 40), 26, "ink"); label(parch, q.sub, Rect2(24, 126, 632, 32), 20, "brown")
	else: label(parch, big, Rect2(24, 12, 632, 88), 60 if big.length() < 22 else 44, "ink"); label(parch, q.sub, Rect2(24, 98, 632, 64), 22, "brown")
	panel(over, Rect2(0, 640, 1280, 160)); var cards := []; var w := (1240.0 - (n - 1) * 12) / n
	for i in n:
		var op = q.options[i]; var p := panel(over, Rect2(20 + i * (w + 12), 654, w, 100), "ui_card"); var tx: String = op.t
		if op.he and (q.get("fade", false) or o.get("nonikud", false)): tx = core.strip(tx)
		btn(p, "btn_" + FACE[i], "key_%d" % (i + 1), Vector2(10, 34)); label(p, tx, Rect2(48, 6, w - 62, 88), 46 if op.he else 26, "ink"); hit(over, Rect2(p.position, p.size), FACE[i]); cards.append(p)
		p.position.y += 170; create_tween().tween_property(p, "position:y", 654.0, 0.22 + i * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var foot := Control.new(); over.add_child(foot); var bar_items := [["l", "Hear"]] if q.kind != "verb" and not q.get("quiet", false) else []
	if o.get("hints", true) and R.has("hints") and n > 2: bar_items.append(["r", "Hint (%s)" % ("free" if B.get("freehint", false) else str(R.hints))])
	hint_bar(foot, bar_items, 758); var hidden := {}
	if q.kind != "verb" and not q.get("quiet", false): say(q.audio)
	var lim: float = 9.0 + q.get("sub", "").length() * 0.02 + (3.0 if R.get("relics", {}).has("sandal") else 0.0); if q.kind in ["sentence", "reply", "noun"] or q.he_title.length() > 24: lim += 5.0
	var tb := ColorRect.new(); tb.color = col("gold"); tb.position = Vector2(0, 632); tb.size = Vector2(1280, 8); tb.visible = core.s.timer; over.add_child(tb); var tt := create_tween(); tt.tween_property(tb, "size:x", 0.0, lim); var t0 := t
	var pickd := -1; asking = true
	if auto and not "--noanswer" in OS.get_cmdline_user_args(): _auto_answer(q)
	while pickd < 0:
		var k: String = await pressed
		if k == "l" and q.kind != "verb" and not q.get("quiet", false): say(q.audio)
		elif k == "r" and o.get("hints", true) and hidden.is_empty() and n > 2:
			if B.get("freehint", false): B.freehint = false
			elif R.get("hints", 0) > 0: R.hints -= 1
			else: play("bad"); continue
			play("fire"); var wr := range(n).filter(func(i): return i != q.answer); wr.shuffle()
			for i in wr.slice(0, n - 2): hidden[i] = true; cards[i].modulate = Color(0.35, 0.3, 0.4)
			wipe(foot); hint_bar(foot, [["r", "Hint used"]], 758)
		elif k in FACE and FACE.find(k) < n and not hidden.has(FACE.find(k)): pickd = FACE.find(k)
	asking = false; tt.kill(); var ok: bool = pickd == q.answer; var fast: bool = ok and core.s.timer and (t - t0) < lim
	core.grade(q.key, ok); cards[q.answer].add_theme_stylebox_override("panel", box("ui_card_good"))
	if q.has("noun") and ok: core.s.nouns[q.noun] = true
	wipe(parch); wipe(foot)
	if ok:
		play("crit" if fast else "good"); _answer(parch, q.explain, 14, 100); label(parch, "Quick!" if fast else "Correct", Rect2(24, 116, 632, 44), 30, "orange")
		if q.kind == "verb" or q.get("quiet", false): say(q.audio)
		elif q.has("say"): say(q.say)
		await wait(1.0 if q.explain.length() < 34 else 1.7)
	else:
		play("bad"); cards[pickd].add_theme_stylebox_override("panel", box("ui_card_bad")); core.note_miss(q); var op = q.options[pickd]
		_answer(parch, q.explain, 10, 90)
		var why: String = "You picked  " + op.t + ("  =  " + op.why if op.why != "" else ""); label(parch, why, Rect2(24, 98, 632, 62), 24, "red")
		if q.kind in ["verb", "mean"] or q.get("quiet", false): say(q.audio)
		hint_bar(foot, [["l", "Hear"], ["a", "Continue"]], 758); hit(over, Rect2(0, 0, 1280, 640), "a"); await wait(0.35)
		while await until(["a", "l"]) == "l": say(q.audio)
	if q.get("note", "") != "" and not core.s.seen.has("N" + q.key): core.s.seen["N" + q.key] = true; await tip(q.note)
	wipe(over); return {"ok":ok, "fast":fast}

## Hebrew on one line, English under it (mixed lines wrap badly).
func _answer(par: Node, ex: String, y: float, h: float) -> void:
	var a := ex.split("  =  "); label(par, a[0], Rect2(24, y, 632, h * (0.56 if a.size() > 1 else 1.0)), 40, "ink")
	if a.size() > 1: label(par, a[1], Rect2(24, y + h * 0.56, 632, h * 0.44), 27, "ink")

# ---------- run ----------
func start_run() -> void:
	var reg := mini(core.s.region, REGIONS.size() - 1)
	if core.s.cleared > 0:
		wipe(hud); dim(0.5); var it := []; var rr := []; label(hud, "Where to?", Rect2(340, 40, 600, 80), 56, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f)
		for i in mini(REGIONS.size(), core.s.cleared + 1): it.append({"t":REGIONS[i].name,"icon":"ic_check" if i < core.s.cleared else "ic_boss"}); rr.append(Rect2(340, 150 + i * 120, 600, 100))
		reg = await menu(hud, it, rr, it.size() - 1)
		if reg < 0: return
	var rs := await choose_roots()
	if rs.is_empty(): return
	core.run_stats = {"right":0,"wrong":0,"new":[],"miss":[]}; core.missed = []; var mercy := mini(30, int(core.s.get("losses", 0)) * 6)   # each loss makes the next run a little kinder
	R = {"reg":reg,"roots":rs,"hp":50 + mercy,"max":50 + mercy,"coins":30,"hints":3,"relics":{},"step":0,"path":-1,"map":make_map(),"used":{}, "log":[]}
	await fade(true); await warmup(); var alive := true
	while R.step < R.map.size():
		var i := await map_screen()
		if i < 0: alive = false; break
		R.path = i; R.log.append(i); var ty: String = R.map[R.step][i]; await fade(true)
		match ty:
			"battle": alive = await battle(REGIONS[reg].foes.pick_random() if core.s.runs > 0 or R.step > 0 else "jackal", false)
			"elite": alive = await battle(REGIONS[reg].foes[-1 if randf() < 0.5 else -2], true)
			"boss":
				song("boss"); var tn: Array = REGIONS[reg].boss_name; await cinematic("cin_%s_in" % REGIONS[reg].boss, tn[0], tn[1])
				bg(REGIONS[reg].bg); var bs := sprite("boss_" + REGIONS[reg].boss, Vector2(960, 632)); bs.set_meta("home", 960.0); sprite("hero", Vector2(300, 632)); fade(false); await scene(REGIONS[reg].boss + "_boss"); alive = await battle("boss_" + REGIONS[reg].boss, false)
			"mystery": await mystery()
			"treasure": await treasure()
			"shop": await shop()
			"rest": await rest()
			"story": await errand()
		core.save()
		if not alive: break
		R.step += 1
	if auto: print("RUN reg=%d won=%s step=%d hp=%d/%d" % [R.reg, alive and R.step >= R.map.size(), R.step, R.hp, R.max])
	await results(alive and R.step >= R.map.size())
## Words from earlier days that are about to be forgotten come back before the run starts.
func warmup() -> void:
	var d: Array = core.due_items(5)
	if d.size() < 2: return
	bg("bg_camp"); song("camp"); B = {}; sprite("npc_ezra", Vector2(300, 700), 6); sprite("hero", Vector2(620, 712)); fade(false)
	if not core.s.seen.has("warm"): core.s.seen["warm"] = true; await tip("Before you go down, words from earlier runs return. Each one you still know gives you coins.", "Do you remember?")
	for k in d:
		var res := await ask(core.review_q(k), {"hints":false})
		if res.ok: R.coins += 5; play("coin"); pop("+5", Vector2(640, 420))
	await fade(true)
func make_map() -> Array:
	var m := [["battle", "battle"], ["mystery", "story"], ["battle", "treasure", "battle"], ["shop", "rest"], ["battle", "elite", "mystery"], ["rest", "treasure", "shop"], ["boss"]]
	if core.s.runs == 0: return [["battle"], ["mystery"], ["battle"], ["shop", "rest"], ["battle", "treasure"], ["boss"]]
	for l in m: l.shuffle()
	return m
func choose_roots() -> Array:
	var open: Array = core.open_roots()
	if core.s.runs == 0: return [core.root_by("lbsh"), core.root_by("akl"), core.root_by("ktb")]
	if auto: open.shuffle(); return open.slice(0, 3)
	var sel := {}; var cur := 0
	while true:
		wipe(hud); wipe(stage); bg("bg_map"); heading(hud, "Pick three roots", 14, 42)
		var it := []; var rr := []; var cols := 5 if open.size() > 12 else 4; var w := 1120.0 / cols; var rows := ceili(open.size() / float(cols)); var h := minf(150, 580.0 / rows)
		for i in open.size(): it.append({"t":open[i].root,"sub":open[i].idea,"sz":38,"x":38.0}); rr.append(Rect2(80 + (i % cols) * w, 104 + (i / cols) * h, w - 10, h - 10))
		var mark := Control.new(); mark.mouse_filter = MOUSE_FILTER_IGNORE; hud.add_child(mark); hint_bar(hud, [["a", "Pick"], ["b", "Back"]], 752)
		var dr := func(_c): 
			wipe(mark); hud.move_child(mark, -1)
			for i in sel: pic(mark, "ic_check", rr[i].position + Vector2(rr[i].size.x - 54, 4), 2)
			for i in open.size():
				for j in open[i].verbs.size(): pic(mark, core.icon(open[i].verbs[j].b), rr[i].position + Vector2(12, 12 + j * 25), 1)
		label(hud, "%d of 3" % sel.size(), Rect2(80, 700, 300, 40), 26, "brown", HORIZONTAL_ALIGNMENT_LEFT)
		var i := await menu(hud, it, rr, cur, true, dr)
		if i < 0: return []
		cur = i
		if sel.has(i): sel.erase(i)
		else: sel[i] = true; say(open[i].verbs[0].he)
		if sel.size() == 3: await wait(0.4); return sel.keys().map(func(k): return open[k])
	return []
func map_screen() -> int:
	bg("bg_map"); song(REGIONS[R.reg].music); fade(false); heading(hud, REGIONS[R.reg].name, 14, 42)
	var pos := []; var m: Array = R.map
	for s in m.size():
		var c := []; for i in m[s].size(): c.append(Vector2(150 + s * (980.0 / (m.size() - 1)), 380 + (i - (m[s].size() - 1) / 2.0) * 150))
		pos.append(c)
	for s in m.size() - 1:
		for a in pos[s].size():
			for b in pos[s + 1].size():
				if not linked(s, a, b): continue
				var ln := Line2D.new(); ln.points = [pos[s][a], pos[s + 1][b]]; ln.width = 6; ln.default_color = col("orange") if s < R.step and R.log[s] == a and (s + 1 >= R.log.size() or R.log[s + 1] == b) else Color("#cbab82"); hud.add_child(ln)
	for s in m.size():
		for i in m[s].size():
			var x := pic(hud, "ic_" + m[s][i], pos[s][i] - Vector2(36, 36), 3)
			if s < R.step: x.modulate = Color(1, 1, 1, 1) if R.log[s] == i else Color(0.6, 0.55, 0.5, 0.35)
			elif s > R.step: x.modulate = Color(0.75, 0.7, 0.65, 0.8)
	status(); var opts := []
	for i in m[R.step].size():
		if R.step == 0 or linked(R.step - 1, R.path, i): opts.append(i)
	var from: Vector2 = pos[R.step - 1][R.path] if R.step > 0 else Vector2(60, 380); var w := sprite("hero_walk", from + Vector2(0, 26), 8); w.scale = Vector2(2, 2)
	var names := {"battle":"Battle","elite":"Tough battle: better loot","mystery":"Mystery words: guess from the root","shop":"Miriam's stall","rest":"Rest by the lamp","treasure":"Letter chest: spell the word","story":"Market errand: listen and find","boss":"The boss"}
	panel(hud, Rect2(290, 640, 700, 70)); var info := label(hud, "", Rect2(300, 648, 680, 52), 28, "cream"); var ring := panel(hud, Rect2(0, 0, 92, 92), "ui_card_sel"); hud.move_child(ring, 1); hint_bar(hud, [["a", "Go"], ["b", "End run"]], 752); var cur := 0
	for i in opts: hit(hud, Rect2(pos[R.step][i] - Vector2(50, 50), Vector2(100, 100)), "#%d" % opts.find(i))
	while true:
		var at: Vector2 = pos[R.step][opts[cur]]; ring.position = at - Vector2(46, 46); info.text = names[m[R.step][opts[cur]]]; var k: String = await pressed
		if k.begins_with("#"): cur = int(k.substr(1)); ring.position = pos[R.step][opts[cur]] - Vector2(46, 46); k = "a"
		if k in ["up", "left"]: cur = posmod(cur - 1, opts.size()); play("move")
		elif k in ["down", "right"]: cur = posmod(cur + 1, opts.size()); play("move")
		elif k == "b":
			if await confirm("End this run and go back to camp?"): return -1
		elif k == "a":
			play("ok"); var tw := create_tween(); tw.tween_property(w, "position", pos[R.step][opts[cur]] + Vector2(0, 26), 1.2); await tw.finished; return opts[cur]
	return 0
func linked(s: int, a: int, b: int) -> bool:
	var na: int = R.map[s].size(); var nb: int = R.map[s + 1].size()
	if na == 1 or nb == 1: return true
	var fa := a / float(na - 1); var fb := b / float(nb - 1); return absf(fa - fb) <= 0.55
func confirm(txt: String) -> bool:
	var c := Control.new(); c.size = Vector2(1280, 800); over.add_child(c); c.mouse_filter = MOUSE_FILTER_IGNORE; panel(c, Rect2(290, 250, 700, 300), "ui_panel"); label(c, txt, Rect2(320, 276, 640, 100), 32)
	var i := await menu(c, [{"t":"Stay"}, {"t":"Yes"}], [Rect2(330, 400, 300, 90), Rect2(650, 400, 300, 90)]); c.queue_free(); return i == 1
func status() -> void:
	for c in hud.get_children():
		if c.name.begins_with("stat"): hud.remove_child(c); c.queue_free()
	var p := panel(hud, Rect2(16, 12, 270, 58)); p.name = "stat"; pic(p, "ic_heart", Vector2(14, 6), 2); label(p, "%d/%d" % [R.hp, R.max], Rect2(62, 6, 84, 46), 24); pic(p, "ic_coin", Vector2(152, 6), 2); label(p, str(R.coins), Rect2(200, 6, 56, 46), 24)
	var i := 0
	for r in R.relics: pic(p, "r_" + r, Vector2(4 + i * 52, 62), 2); i += 1
func heal(n: int) -> void: R.hp = mini(R.max, R.hp + n)

# ---------- battle ----------
func battle(id: String, elite: bool) -> bool:
	var f = FOES[id]; var reg = REGIONS[R.reg]; var boss: bool = f.get("boss", false); bg(reg.bg); song("boss" if boss else "battle"); fade(false)
	var hp: int = int(f.hp * (1.0 + 0.12 * R.reg) * (1.35 if elite else 1.0) * (0.75 if R.step == 0 else 1.0) * (0.7 if core.s.runs == 0 else 1.0))
	B = {"id":id,"f":f,"hp":hp,"max":hp,"weak":f.weak,"burn":0,"burnd":0,"shield":0,"eshield":0,"combo":1 if R.relics.has("quill") else 0,"last":"","turn":0,"boss":boss,"elite":elite,"phase":0,"poison":0,"freehint":R.relics.has("bell"),"sealed":false}
	var hx := 300.0; var ex := 960.0; var h := sprite("hero_walk", Vector2(-60, 632), 8); var e := sprite(id, Vector2(ex + 420, 632)); B.e = e
	if elite: e.modulate = Color(1.15, 0.9, 1.1)
	var tw := create_tween(); tw.tween_property(h, "position:x", hx, 1.5); tw.parallel().tween_property(e, "position:x", ex, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); await tw.finished
	h.queue_free(); h = sprite("hero", Vector2(hx, 632)); B.h = h; h.set_meta("home", hx); e.set_meta("home", ex); hudbar()
	if f.info != "" and not core.s.seen.has("F" + id): core.s.seen["F" + id] = true; await tip(f.info + ".", f.n)
	while true:
		B.turn += 1; await player_turn()
		if B.hp <= 0: break
		if B.burn > 0:
			B.burn -= 1; B.hp -= B.burnd; play("fire"); burst(e.position + Vector2(0, -110), ["gold", "orange", "#ee8f2c"], 16, 200, 900); pop("-%d" % B.burnd, e.position + Vector2(0, -260), "#ee8f2c"); flash(e, Color(2.2, 1.2, 0.6)); hudbar(); await wait(0.6)
			if B.hp <= 0: break
		await foe_turn()
		if B.poison > 0: B.poison -= 1; R.hp -= 2; pop("-2", h.position + Vector2(0, -250), "purple"); burst(h.position + Vector2(0, -120), ["purple", "#643080"], 8, 160); hudbar(); await wait(0.4)
		if R.hp <= 0:
			if R.relics.has("cat") and not R.used.has("cat"): R.used["cat"] = true; R.hp = R.max / 2; play("meow"); pop("Pilpel saves you!", h.position + Vector2(60, -280)); hudbar(); await wait(0.8)
			else:
				act(h, [[10, 0.3], [11, -1]]); play("lose"); await wait(1.4); return false
	act(e, [[10, 0.25], [11, -1]]); await slowmo(0.45 if not boss else 0.8)
	if boss: await cinematic("cin_%s_out" % reg.boss)
	play("win"); burst(e.position + Vector2(0, -140), ["gold", "cream", "teal"], 46, 620); shake = 12
	var tf := create_tween(); tf.tween_interval(0.5); tf.tween_property(e, "modulate:a", 0.0, 0.7); await wait(1.3)
	var gain := randi_range(14, 22) + (14 if elite else 0); R.coins += gain; play("coin"); pop("+%d coins" % gain, Vector2(640, 380))
	heal(5 + (4 if R.relics.has("fig") else 0))
	hudbar(); await wait(0.9)
	if elite: await relic_pick()
	return true
func hudbar() -> void:
	wipe(hud); var f = B.f
	bar(Rect2(20, 14, 420, 52), R.hp, R.max, "red", "You", B.shield, "p_hero"); bar(Rect2(840, 14, 420, 52), B.hp, B.max, "#643080", f.n + ("  (tough)" if B.elite else ""), B.eshield, "")
	pic(hud, core.icon(B.weak), Vector2(1206, 72), 2); outline(label(hud, "Weak to " + core.bname(B.weak), Rect2(960, 74, 240, 44), 22, "gold", HORIZONTAL_ALIGNMENT_RIGHT), 8)
	if B.burn > 0: pic(hud, "ic_flame", Vector2(846, 72), 2); outline(label(hud, str(B.burn), Rect2(894, 74, 40, 44), 24, "gold", HORIZONTAL_ALIGNMENT_LEFT))
	pic(hud, "ic_hint", Vector2(24, 72), 2); outline(label(hud, "x%d" % R.hints, Rect2(74, 74, 60, 44), 24, "cream", HORIZONTAL_ALIGNMENT_LEFT))
	if B.poison > 0: pic(hud, "ic_poison", Vector2(140, 72), 2)
	if B.combo > 0: outline(label(hud, "Combo x%d" % (B.combo + 1), Rect2(20, 124, 260, 50), 36, "gold", HORIZONTAL_ALIGNMENT_LEFT, px_f), 10)
func bar(r: Rect2, v: int, mx: int, c: String, n: String, sh: int, _p: String) -> void:
	panel(hud, r, "ui_panel"); var b := ColorRect.new(); b.color = col("ink"); b.position = r.position + Vector2(14, 12); b.size = r.size - Vector2(28, 24); hud.add_child(b)
	var g := ColorRect.new(); g.color = col(c); g.position = b.position; g.size = Vector2(b.size.x * clampf(float(v) / mx, 0, 1), b.size.y); hud.add_child(g); outline(label(hud, "%s   %d/%d" % [n, maxi(0, v), mx], Rect2(b.position, b.size), 20), 6)
	if sh > 0: pic(hud, "ic_shield", r.position + Vector2(r.size.x - 52, 2), 2); outline(label(hud, str(sh), Rect2(r.position + Vector2(r.size.x - 52, 2), Vector2(48, 48)), 22), 8)
func player_turn() -> void:
	B.shield = 0 if B.turn == 1 else B.shield; var rs: Array = R.roots; var cards := []; var bs: Array = core.world.binyanim.keys().filter(func(b): return core.pick_ok(rs, b)); bs.shuffle(); bs = bs.slice(0, 3)
	if core.s.runs == 0 and R.step == 0 and B.turn < 3: bs = core.starters(B.turn)
	for b in bs:
		var rv: Array = core.pick_verb(rs, b)
		if rv.size(): cards.append(core.q_verb(rv[0], rv[1], B.boss and randf() < 0.75))
	if cards.is_empty(): var rv2: Array = core.pick_verb(rs); cards.append(core.q_verb(rv2[0], rv2[1]))
	for q in cards: await lesson(q.b)
	var it := []; var rr := []; var w := 400.0
	for i in cards.size(): it.append({"t":cards[i].title,"sub":core.world.binyanim[cards[i].b].effect_name + ("  (weak spot!)" if cards[i].b == B.weak else ""),"icon":core.icon(cards[i].b),"sz":28}); rr.append(Rect2(640 - cards.size() * (w + 12) / 2 + i * (w + 12), 650, w, 124))
	wipe(over); panel(over, Rect2(0, 636, 1280, 164)); var hd := outline(label(over, "Choose what to say", Rect2(340, 582, 600, 50), 30)); hd.name = "hd"; var c := 0
	if cards.size() > 1:
		if auto: _press_later("a")
		c = await menu(over, it, rr, 0, false)
	var q = cards[c]; B.e.set_meta("home", 960.0); var res := await ask(q)
	if not res.ok: B.combo = 1 if R.relics.has("quill") else 0; B.last = ""; act(B.h, [[6, 0.25], [9, 0.3]]); pop("The word fades...", B.h.position + Vector2(40, -270), "sand", 30); await wait(0.25); hit_foe(2, false); hudbar(); await wait(0.6); return
	if B.last != "" and B.last != q.b: B.combo = mini(4, B.combo + 1)
	B.last = q.b; var mul: float = (1 + 0.25 * B.combo) * (1.5 if res.fast else 1.0) * (1.5 if q.b == B.weak else 1.0); hudbar(); pop(core.strip(q.full), B.h.position + Vector2(30, -330), "cream", 54)
	match core.world.binyanim[q.b].effect:
		"strike":
			var d := int((8 + (3 if R.relics.has("seal") else 0)) * mul * (0.5 if B.id == "golem" else 1.0)); await attack_anim(B.h, 1, 470); hit_foe(d, res.fast)
		"burn":
			act(B.h, [[6, 0.2], [7, 0.15], [8, 0.35], [9, 0.2]]); await wait(0.25); await bolt(B.h.position + Vector2(90, -150), B.e.position + Vector2(-20, -130)); B.burn = 3; B.burnd = int((3 + (2 if R.relics.has("ring") else 0)) * (1.0 + (mul - 1) * 0.6)); play("fire"); hit_foe(int(4 * mul), res.fast)
		"shield":
			act(B.h, [[6, 0.2], [8, 0.4], [9, 0.2]]); play("shield"); B.shield += int(7 * mul); heal(2 + (3 if R.relics.has("pomegranate") else 0)); burst(B.h.position + Vector2(0, -120), ["teal", "cream", "#4f86c6"], 24, 260, 600); flash(B.h, Color(1.3, 2, 2.2)); hit_foe(int(2 * mul), false)
	hudbar(); await wait(0.75)
	if B.boss:
		var ph := 0 if B.hp > B.max * 0.66 else (1 if B.hp > B.max * 0.33 else 2)
		if ph > B.phase and B.hp > 0: B.phase = ph; var o: Array = core.world.binyanim.keys().filter(func(b): return core.pick_ok(R.roots, b)); o.erase(B.weak); B.weak = o.pick_random() if o.size() else B.weak; play("door"); shake = 18; flash(B.e, Color(2.4, 1, 2.6)); burst(B.e.position + Vector2(0, -200), ["purple", "ink"], 40, 520); pop("It changes!", Vector2(900, 240), "purple"); hudbar(); await wait(0.8)
	if B.id == "jar" and not B.sealed and B.hp > 0 and B.hp < B.max / 2: B.sealed = true; B.eshield = 10; pop("Sealed!", B.e.position + Vector2(0, -260), "sand"); hudbar(); await wait(0.5)
func bolt(a: Vector2, b: Vector2) -> void:
	var s := Sprite2D.new(); s.texture = art("ic_flame"); s.scale = Vector2(4, 4); s.texture_filter = TEXTURE_FILTER_NEAREST; s.position = a; stage.add_child(s); var tw := create_tween()
	var mv := func(q: float):
		s.position = a.lerp(b, q) + Vector2(0, -90 * sin(q * PI))
		if randf() < 0.7: burst(s.position, ["gold", "orange"], 1, 60)
	tw.tween_method(mv, 0.0, 1.0, 0.34).set_ease(Tween.EASE_IN); await tw.finished; s.queue_free()
func hit_foe(d: int, crit: bool) -> void:
	var a := mini(d, B.eshield); B.eshield -= a; d -= a; B.hp -= d; play("hit")
	if crit or B.hp <= 0: slowmo(0.09, 0.05)
	hurt_anim(B.e, 1, crit); burst(B.e.position + Vector2(-20, -130), ["cream", "gold"], 26 if crit else 12, 480); pop(("Critical! -%d" if crit else "-%d") % d, B.e.position + Vector2(0, -280), "gold" if crit else "cream", 52 if crit else 44)
func foe_turn() -> void:
	var heavy: bool = (B.id == "scorpion" and B.turn % 3 == 0) or (B.boss and B.turn % 4 == 0); var q: Dictionary = core.due()
	if q.is_empty() and randf() < 0.35: q = core.old_friend()
	if q.is_empty(): q = core.defend_q(R.roots, B.id == "wisp")
	if heavy: pop("Heavy attack!", B.e.position + Vector2(-40, -330), "red", 38)
	act(B.e, [[6, 0.35]]); outline(label(hud, "Block it: what does it mean?", Rect2(340, 586, 600, 44), 28)); var res := await ask(q, {"nonikud":B.id in ["bat", "boss_gate"]})
	var d: float = B.f.d * 0.82 * (1 + 0.06 * R.reg) * (1.5 if heavy else 1.0) * (1.2 if B.elite else 1.0) * (0.75 if R.relics.has("cloak") else 1.0) * randf_range(0.9, 1.15) * (0.75 if core.s.runs == 0 else 1.0)
	if res.ok: d *= 0.0 if res.fast else 0.35
	if B.boss: await boss_attack(B.e, B.id, -1, 400)
	else: await attack_anim(B.e, -1, 440, heavy)
	var n := int(round(d)); var a := mini(n, B.shield); B.shield -= a; n -= a
	if n <= 0: play("shield"); act(B.h, [[8, 0.3]]); burst(B.h.position + Vector2(60, -130), ["teal", "cream"], 14, 320); pop("Blocked!", B.h.position + Vector2(40, -270), "teal")
	else:
		R.hp -= n; play("hurt"); hurt_anim(B.h, -1, heavy); burst(B.h.position + Vector2(20, -130), ["red", "cream"], 14, 380); pop("-%d" % n, B.h.position + Vector2(0, -270), "#d95a4a")
		if B.id == "snake": B.poison = 2
		if B.id == "rat": R.coins = maxi(0, R.coins - 6)
	B.shield = B.shield / 2; hudbar(); await wait(0.6)

# ---------- other rooms ----------
func relic_pick() -> void:
	var pool := RELICS.keys().filter(func(k): return not R.relics.has(k)); pool.shuffle(); pool = pool.slice(0, 3)
	if pool.is_empty(): return
	wipe(over); dim(0.55); outline(label(hud, "Choose a treasure", Rect2(290, 120, 700, 80), 54, "gold", HORIZONTAL_ALIGNMENT_CENTER, px_f)); var it := []; var rr := []
	for i in pool.size(): it.append({"t":RELICS[pool[i]][0],"sub":RELICS[pool[i]][1],"icon":"r_" + pool[i],"sz":28}); rr.append(Rect2(50 + i * 400, 300, 380, 150))
	if auto: _press_later("a")
	var c := await menu(hud, it, rr, 0, false); gain(pool[c]); play("win"); await wait(0.5)
func gain(k: String) -> void:
	R.relics[k] = true
	if k == "oil": R.max += 10; R.hp += 10
func mystery() -> void:
	bg(REGIONS[R.reg].bg); dim(0.35); fade(false); B = {}; sprite("hero", Vector2(300, 632)); status()
	if not core.s.seen.has("mys"): core.s.seen["mys"] = true; await tip("You don't need to know these words. Use the root and the pattern to work them out.", "Mystery words")
	var good := 0
	for i in 3:
		outline(label(hud, "%d of 3" % (i + 1), Rect2(540, 590, 200, 40), 26)).name = "statn"; var res := await ask(core.q_noun(R.roots, i == 2)); status()
		if res.ok: good += 1; R.coins += 6; pop("+6", Vector2(640, 420)); play("coin"); status()
	if good >= 2: await relic_pick()
	else: await tip("The door stays shut, but the words are in your head now. They'll be back.", "Almost")
func spell_letters(w: String) -> Array:
	var a := []; for c in core.strip(w): a.append(c)
	return a
func treasure() -> void:
	bg(REGIONS[R.reg].bg); dim(0.45); fade(false); B = {}; status(); pic(hud, "ic_treasure", Vector2(568, 420), 6); var x: Array = core.spell_word(); var ans := spell_letters(x[0]); var pool := ans.duplicate(); var ex := "אבגדהוזחטילמנסעפצקרשת"
	while pool.size() < ans.size() + 2: pool.append(ex[randi() % ex.length()])
	pool.shuffle(); panel(hud, Rect2(290, 90, 700, 130), "ui_parch"); label(hud, "Spell:  " + x[1], Rect2(310, 100, 660, 60), 40, "ink"); label(hud, "Choose the letters from right to left", Rect2(310, 160, 660, 40), 22, "brown"); say(x[0])
	var used := []; var miss := 0; var cur := 0; var slots := Control.new(); slots.mouse_filter = MOUSE_FILTER_IGNORE; hud.add_child(slots); hint_bar(hud, [["a", "Pick"]], 756)
	while used.size() < ans.size():
		wipe(slots); var n := ans.size()
		for i in n: var p := panel(slots, Rect2(640 + n * 47 - (i + 1) * 94, 250, 86, 100), "ui_card_good" if i < used.size() else "ui_card"); label(p, ans[i] if i < used.size() else "", Rect2(0, 0, 86, 94), 56, "ink")
		var it := []; var rr := []
		for i in pool.size(): it.append({"t":pool[i],"sz":54,"off":i in used}); rr.append(Rect2(640 - pool.size() * 54 + i * 108, 610, 100, 110))
		if auto: _spell_auto(pool, used, ans[used.size()], rr)
		cur = await menu(hud, it, rr, cur, false)
		if pool[cur] == ans[used.size()]: used.append(cur); play("good")
		else: miss += 1; play("bad"); shake = 6
	wipe(slots); label(slots, x[0] + "  =  " + x[1], Rect2(290, 240, 700, 110), 60, "gold"); say(x[0]); core.grade("sp:" + x[0], miss < 2); await wait(1.4)
	if miss < 3: play("door"); burst(Vector2(640, 500), ["gold", "cream"], 40, 500); await relic_pick()
	else: R.coins += 10; play("coin"); pop("+10 coins", Vector2(640, 400)); await wait(0.8)
func shop() -> void:
	bg("bg_shop"); song("shop"); fade(false); B = {}; sprite("npc_miriam", Vector2(640, 560), 6).scale = Vector2(6, 6); status()
	var res := await ask(core.q_reply()); var off: float = (0.7 if res.ok else 1.0) * (0.75 if R.relics.has("scale") else 1.0)
	if res.ok: pop("30% off!", Vector2(640, 300)); play("coin")
	var pool := RELICS.keys().filter(func(k): return not R.relics.has(k)); pool.shuffle(); var st := [["relic", pool[0], 45], ["relic", pool[1], 45], ["heal", "", 20], ["hint", "", 15]]; var sold := {}; var cur := 0
	while true:
		wipe(over); status(); var it := []; var rr := []
		for i in 4:
			var c := int(st[i][2] * off); var nm: String = RELICS[st[i][1]][0] if st[i][0] == "relic" else {"heal":"Warm bread","hint":"Spare candle"}[st[i][0]]; var ds: String = RELICS[st[i][1]][1] if st[i][0] == "relic" else {"heal":"Heal 20","hint":"+1 hint"}[st[i][0]]
			it.append({"t":"%s  (%d)" % [nm, c],"sub":"Sold" if sold.has(i) else ds,"icon":("r_" + st[i][1]) if st[i][0] == "relic" else {"heal":"w_bread","hint":"ic_hint"}[st[i][0]],"isc":2.5 if st[i][0] != "heal" else 2.0,"sz":26,"off":sold.has(i) or R.coins < c}); rr.append(Rect2(230 + (i % 2) * 415, 580 + (i / 2) * 84, 405, 78))
		hint_bar(over, [["a", "Buy"], ["b", "Leave"]], 752)
		if auto: _press_later("b")
		cur = await menu(over, it, rr, maxi(cur, 0))
		if cur < 0: wipe(over); return
		R.coins -= int(st[cur][2] * off); sold[cur] = true; play("coin")
		match st[cur][0]:
			"relic": gain(st[cur][1])
			"heal": heal(20)
			"hint": R.hints += 1
func rest() -> void:
	bg("bg_camp"); song("camp"); fade(false); B = {}; sprite("hero", Vector2(620, 712)); sprite("npc_pilpel", Vector2(810, 716), 6).scale = Vector2(3, 3); status()
	if auto: _press_later("a")
	var n: int = R.max if R.relics.has("honey") else int(R.max * 0.4); var i := await menu(hud, [{"t":"Rest","sub":"Heal %d" % n,"icon":"ic_heart"}, {"t":"Study by the lamp","sub":"Review this run: +4 max health per right answer","icon":"ic_book","sz":28}], [Rect2(120, 200, 420, 150), Rect2(620, 200, 540, 150)], 0, false)
	if i == 0: heal(n); play("heal"); burst(Vector2(620, 590), ["teal", "cream"], 24, 220, 700); R.hints += 1; status(); pop("+1 hint", Vector2(640, 420)); await wait(1.0)
	else:
		wipe(hud)
		for k in 3:
			status(); var qq: Dictionary = core.due(true)
			if qq.is_empty(): var rv: Array = core.pick_verb(R.roots); qq = core.q_verb(rv[0], rv[1], true)
			var res := await ask(qq, {"hints":false})
			if res.ok: R.max += 4; R.hp += 4; pop("+4 max health", Vector2(640, 420)); play("heal"); status()
func errand() -> void:
	bg("bg_market"); song("market"); dim(0.25); fade(false); B = {}; status(); var pool: Array = core.words.filter(func(w): return w.size() > 3); var good := 0
	if not core.s.seen.has("err"): core.s.seen["err"] = true; await tip("Someone asks for something. Listen, then hand over the right thing.", "Market errand")
	for r in 3:
		wipe(over); pool.shuffle(); var six := pool.slice(0, 6); var ti = core.pick(six, func(a): return "w:" + a[0]); var sent: String = "תֵּן לִי בְּבַקָּשָׁה " + ti[0]; var p := panel(over, Rect2(290, 90, 700, 130), "ui_parch"); pic(p, "ic_sound", Vector2(302, 14), 4); say(sent); hint_bar(over, [["l", "Hear again"], ["y", "Show the words"], ["a", "Give"]], 752)
		var it := []; var rr := []
		for i in 6: it.append({"t":""}); rr.append(Rect2(260 + (i % 3) * 260, 290 + (i / 3) * 210, 240, 190))
		var deco := Control.new(); deco.mouse_filter = MOUSE_FILTER_IGNORE; over.add_child(deco); var mv := func(_c):
			over.move_child(deco, -1)
			if deco.get_child_count() == 0:
				for i in 6: pic(deco, "w_" + six[i][3], rr[i].position + Vector2(56, 31), 4)
		var lis := func(k): 
			if k == "l": say(sent)
			elif k == "y" and p.get_child_count() == 1: wipe(p); label(p, sent, Rect2(20, 14, 660, 100), 50, "ink")
		pressed.connect(lis)
		if auto: _press_later("a")
		var c := await menu(over, it, rr, 0, false, mv); pressed.disconnect(lis); var ok: bool = six[c] == ti; core.grade("w:" + ti[0], ok); wipe(p); label(p, ti[0] + "  =  " + ti[1], Rect2(20, 14, 660, 100), 52, "ink" if ok else "red")
		if ok: good += 1; play("good"); R.coins += 8; pop("+8 coins", rr[c].get_center())
		else: play("bad"); say(ti[0])
		status(); await wait(1.5)
	wipe(over)
	if good == 3: heal(15); play("heal"); pop("Perfect!  +15 health", Vector2(640, 400)); status(); await wait(1.0)
func results(won: bool) -> void:
	core.s.runs += 1; core.s["losses"] = 0 if won else int(core.s.get("losses", 0)) + 1; var unlocked := false; B = {}
	if won:
		core.s.wins += 1; bg(REGIONS[R.reg].bg); song("camp"); sprite("hero", Vector2(300, 632)); fade(false); await scene(REGIONS[R.reg].boss + "_win")
		if R.reg >= core.s.cleared: core.s.cleared = R.reg + 1; core.s.region = mini(REGIONS.size() - 1, R.reg + 1); unlocked = R.reg < REGIONS.size() - 1
	core.save(); await fade(true); bg("bg_map"); song("camp"); fade(false); var st: Dictionary = core.run_stats; var tot: int = st.right + st.wrong
	panel(hud, Rect2(90, 70, 1100, 660), "ui_parch"); heading(hud, "Boss beaten!" if won else "Back to camp", 22, 50)
	label(hud, "%d of %d right      %d new words" % [st.right, tot, st.new.size()], Rect2(240, 124, 800, 50), 32, "ink")
	if unlocked: label(hud, "New roots and a new area are open!", Rect2(240, 172, 800, 44), 28, "red")
	label(hud, "Worth another look" if st.miss.size() else "No mistakes. Wow.", Rect2(240, 220, 800, 44), 28, "brown"); var u := {}
	for m in st.miss: u[m] = true
	var k := 0
	for m in u.keys().slice(0, 8):
		var ab: PackedStringArray = m.split("  =  "); var ax := 120 + (k % 2) * 530; var ay := 272 + (k / 2) * 104; label(hud, ab[0], Rect2(ax, ay, 510, 54), 36, "ink"); k += 1
		if ab.size() > 1: label(hud, ab[1], Rect2(ax, ay + 52, 510, 32), 22, "brown")
	hint_bar(hud, [["a", "Continue"]], 752); hit(hud, Rect2(0, 0, 1280, 740), "a"); await until(["a"]); await fade(true)
	if not won:
		bg("bg_camp"); fade(false); await scene("lose")
		if core.s.losses <= 5 and not auto: await tip("Ezra pours more oil into your lamp: +6 max health until you beat the boss.", "A brighter lamp")
	R = {}

# ---------- automatic play for testing ----------
func _press_later(k: String, d := 0.05) -> void: get_tree().create_timer(d).timeout.connect(func(): pressed.emit(k))
func _auto_answer(q: Dictionary) -> void:
	await wait(0.35); var i: int = q.answer if randf() < auto_acc else randi() % q.options.size(); if OS.get_cmdline_user_args().has("--holdq"): await wait(1.6)
	pressed.emit(FACE[i])
func _spell_auto(pool: Array, used: Array, want: String, _rr: Array) -> void:
	await wait(0.05)
	for i in pool.size():
		if pool[i] == want and not i in used: pressed.emit("#%d" % i); return
func _autoplay() -> void:
	var tm := Timer.new(); tm.wait_time = 0.5; add_child(tm); tm.timeout.connect(func(): if not asking: pressed.emit("a")); tm.start(); core.s.timer = not "--slowplayer" in OS.get_cmdline_user_args()
func _shots(dir: String) -> void:
	var i := 0; var last := ""
	while true:
		await get_tree().create_timer(0.5, true, false, true).timeout
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, i], 0.7); i += 1
## Records a chosen moment for previews: --demo=battle:golem or --demo=cin:cin_gate_in
func demo(what: String) -> void:
	var a := what.split(":"); auto = true; auto_acc = 1.0; core.s.runs = 5; core.s.cleared = 2; core.s.timer = true
	for k in LESSON_KEYS(): core.s.seen[k] = true
	R = {"reg":int(a[2]) if a.size() > 2 else 0,"roots":[core.root_by("lbsh"), core.root_by("ktb"), core.root_by("str")],"hp":50,"max":50,"coins":30,"hints":3,"relics":{},"step":2,"path":0,"map":[["battle"]],"used":{},"log":[]}
	match a[0]:
		"adv": await adventure(int(a[1]) if a.size() > 1 else 0, true, float(a[2]) if a.size() > 2 else 0.0)
		"cin": await cinematic(a[1])
		"battle": await battle(a[1], false)
		"camp":
			auto = false
			if a.size() > 1:
				core.s.menus = a[1] if a[1] != "grow" else "grow"
				for i in 30: core.s.m["w:" + core.words[i][0]] = [5, 9, 0, Time.get_unix_time_from_system()]
			await camp()
		"room":
			match a[1]:
				"mystery": await mystery()
				"treasure": await treasure()
				"shop": await shop()
				"rest": await rest()
				"errand": await errand()
				"book": auto = false; core.s.nouns = {"מִכְתָּב":true, "כַּתָּב":true}; core.s.m["ktb:paal"] = [3, 4, 0, 0]; _press_later("down"); _press_later("down", 0.2); await book()
				"warmup":
					for w in ["w:לֶחֶם", "w:נֵר", "n:מִכְתָּב", "ktb:paal", "w:שׁוּק"]: core.s.m[w] = [2, 3, 0, 1000]
					core.s.m["w:נֵר"][0] = 3; await warmup()
				"results": core.run_stats.miss = ["כָּתַבְנוּ  =  We wrote", "הִתְלַבֵּשׁ  =  He got dressed", "הָאֲבָנִים הָאֵלֶּה עַתִּיקוֹת מְאוֹד  =  These stones are very ancient"]; auto = false; await results(false)
				"end": R.reg = 2; auto = false; await results(true)
				"map": R.map = make_map(); R.step = 2; R.log = [0, 0]; auto = false; await map_screen()
				"roots": auto = false; await choose_roots()
				"lesson": auto = false; core.s.seen.erase("Lhifil"); await lesson("hifil")
				"scene": auto = false; bg("bg_gate"); await scene("gate_boss")
	get_tree().quit()
func LESSON_KEYS() -> Array:
	var k := FOES.keys().map(func(x): return "F" + x)
	for r in core.roots:
		for v in r.verbs: k.append("N" + core.vkey(r, v))
	for b in core.world.binyanim: k.append("L" + b)
	return k
