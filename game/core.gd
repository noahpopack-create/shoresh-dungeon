extends RefCounted
## Data, saves, spaced repetition and question building.
const SAVE := "user://save.json"
const PERSONS := ["he","she","i","ym","we","they","yf"]
const SUBJ := {"he":"He","she":"She","i":"I","ym":"You (to a man)","yf":"You (to a woman)","we":"We","they":"They"}
const DAYS := [0.0, 0.02, 1.0, 3.0, 7.0, 16.0]   # how long each mastery level lasts before a word is due again
var roots := []
var patterns := {}
var extra := []
var words := []
var sentences := []
var replies := []
var story := {}
var world := {}
var menu_he := {}; var menu_order := []; var subj_he := {}; var gloss := {}
var s := {}
var missed := []        # questions to bring back this run: [turns_left, kind, args]
var recent := []
var run_stats := {"right":0,"wrong":0,"new":[],"miss":[]}

func _init() -> void:
	roots = _json("verbs.json")["roots"]
	var p = _json("patterns.json"); patterns = p["patterns"]; extra = p["extra"]
	var g = _json("general.json"); words = g["words"]; sentences = g["sentences"]; replies = g["replies"]
	story = _json("story.json")
	world = _json("world.json"); _packs()
	s = {"v":1,"m":{},"region":0,"cleared":0,"runs":0,"wins":0,"seen":{},"nouns":{},"music":0.6,"voice":1.0,"nikud":"fade","timer":true,"menus":"grow"}
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary: s.merge(d, true)
	var ui = _json("ui_he.json")
	for x in ui.menu: menu_he[x[0]] = x[1]; menu_order.append(x[0])
	for x in ui.subject: subj_he[x[0]] = x[1]
	for x in words: gloss[x[1].to_lower()] = x[0]
	s.region = int(s.region); s.cleared = int(s.cleared); s.runs = int(s.runs); s.wins = int(s.wins)

## Expansion packs: any JSON in game/data/packs/ is merged in. See EXPANDING.md.
func _packs() -> void:
	var dir := "res://game/data/packs"
	if not DirAccess.dir_exists_absolute(dir): return
	var fs := Array(DirAccess.get_files_at(dir)); fs.sort()
	for f in fs:
		if not f.ends_with(".json"): continue
		var p = _json("packs/" + f)
		if not p is Dictionary: push_warning("Skipped broken pack " + f); continue
		for r in p.get("roots", []):
			var old := roots.filter(func(x): return x.id == r.id)
			if old.size(): old[0].verbs.append_array(r.get("verbs", [])); old[0].nouns.append_array(r.get("nouns", []))   # adds to a root that exists
			else: roots.append(r)
		words.append_array(p.get("words", [])); sentences.append_array(p.get("sentences", [])); replies.append_array(p.get("replies", [])); extra.append_array(p.get("extra", []))
		patterns.merge(p.get("patterns", {}), true); story.scenes.merge(p.get("scenes", {}), true)
		for k in ["foes", "relics", "who", "binyanim"]: world[k].merge(p.get(k, {}), true)
		world.regions.append_array(p.get("regions", []))
func icon(b: String) -> String: return world.binyanim[b].icon
func bname(b: String) -> String: return world.binyanim[b].name
func pick_ok(rs: Array, b: String) -> bool: return rs.any(func(r): return r.verbs.any(func(v): return v.b == b))
func starters(turn: int) -> Array: return world.binyanim.keys().filter(func(b): return int(world.binyanim[b].get("starter", 9)) <= turn)
func _json(n: String): return JSON.parse_string(FileAccess.get_file_as_string("res://game/data/" + n))
func save() -> void:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(s)); f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE))

func strip(t: String) -> String:
	var o := ""
	for c in t:
		var u := c.unicode_at(0)
		if u >= 0x0591 and u <= 0x05C7 and u != 0x05BE: continue
		o += c
	return o
func box(key: String) -> int: return int(s.m.get(key, [0])[0])
func grade(key: String, ok: bool) -> void:
	var e = s.m.get(key, [0, 0, 0])
	if e[1] == 0 and ok: run_stats.new.append(key)
	e = [clampi(int(e[0]) + (1 if ok else -2), 0, 5), int(e[1]) + 1, int(e[2]) + (0 if ok else 1), int(Time.get_unix_time_from_system())]
	s.m[key] = e
	run_stats["right" if ok else "wrong"] += 1
func show_he(t: String, key: String) -> String:
	if s.nikud == "never" or (s.nikud == "fade" and box(key) >= 4): return strip(t)
	return t

## English that turns into Hebrew as you learn. Strength = words you hold well (level 3 and up).
func strength() -> int:
	var n := 0
	for k in s.m:
		if int(s.m[k][0]) >= 3: n += 1
	return n
func menu_open() -> int:
	if s.menus == "english": return 0
	return menu_order.size() if s.menus == "hebrew" else mini(menu_order.size(), maxi(0, (strength() - 4) / 2))
func tl(en: String) -> String:
	if en == "Press Enter to begin": return tl("Press A to begin").replace(" A ", " Enter ")
	if not menu_he.has(en) or menu_order.find(en) >= menu_open(): return en
	return menu_he[en]
## Prompts: "He lit the candle" becomes "הוּא lit the נֵר" once you know those words.
func mix(en: String) -> String:
	if s.menus == "english": return en
	var n := 7 if s.menus == "hebrew" else (strength() - 8) / 4; var i := 0
	for k in subj_he:
		if i < n and (en.begins_with(k + " ")): en = subj_he[k] + en.substr(k.length()); break
		i += 1
	var out := []
	for w in en.split(" "):
		var bare: String = w.to_lower().trim_suffix(".").trim_suffix(",")
		out.append(w.to_lower().replace(bare, gloss[bare]) if gloss.has(bare) and box("w:" + gloss[bare]) >= 4 else w)
	return " ".join(out)

func form(v: Dictionary, p: String) -> String:
	if v.has("forms") and v.forms.has(p): return v.forms[p]
	match p:
		"he": return v.he
		"she": return v.sh + "ָה"
		"they": return v.sh + "וּ"
		"i": return v.ps + "תִּי"
		"ym": return v.ps + "תָּ"
		"yf": return v.ps + "תְּ"
	return v.ps + "נוּ"
func persons(v: Dictionary) -> Array:
	var lvl := 3 if s.runs < 1 else (6 if s.runs < 4 else 7)
	var a := PERSONS.slice(0, lvl)
	if v.has("persons"): a = a.filter(func(p): return p in v.persons)
	return a if a.size() else [v.persons[0]]
func english(v: Dictionary, p: String) -> String: return SUBJ[p] + " " + v.en
func tier() -> int: return 1 + s.cleared
func open_roots() -> Array: return roots.filter(func(r): return r.tier <= tier())
func root_by(id: String) -> Dictionary:
	for r in roots:
		if r.id == id: return r
	return roots[0]
func vkey(r: Dictionary, v: Dictionary) -> String: return r.id + ":" + v.b
func pick(arr: Array, keyf: Callable):
	# weak and unseen items come up more often; avoids immediate repeats
	var w := []; var t := 0.0
	for x in arr:
		var k: String = keyf.call(x); var q: float = [4.0, 5.0, 3.5, 2.2, 1.3, 0.7][box(k)]
		if overdue(k) > 1.0: q *= 3.0
		if k in recent: q *= 0.08
		w.append(q); t += q
	var r := randf() * t
	for i in arr.size():
		r -= w[i]
		if r <= 0: 
			_remember(keyf.call(arr[i])); return arr[i]
	return arr[-1]
func _remember(k: String) -> void:
	recent.append(k)
	if recent.size() > 5: recent.pop_front()

func _finish(q: Dictionary, right: Dictionary, wrongs: Array, n := 3) -> Dictionary:
	var seen := {strip(right.t) if right.he else right.t: true}; var opts := [right]
	for o in wrongs:
		var k: String = strip(o.t) if o.he else o.t
		if seen.has(k): continue
		seen[k] = true; opts.append(o)
		if opts.size() > n: break
	opts.shuffle(); q.options = opts; q.answer = opts.find(right); return q

## "He got dressed" -> pick the Hebrew verb
func q_verb(r: Dictionary, v: Dictionary, sentence := false) -> Dictionary:
	var ps := persons(v); var p: String = v.s[0] if sentence else ps.pick_random()
	var key := vkey(r, v); var f := form(v, p); var w := []
	var near := []
	for o in r.verbs:
		if o.b != v.b:
			near.append({"t":form(o, p),"he":true,"why":english(o, p),"b":o.b})
	var pers := []
	for q2 in ps:
		if q2 != p: pers.append({"t":form(v, q2),"he":true,"why":english(v, q2),"b":v.b})
	pers.shuffle(); w = near + pers
	var other := []
	for r2 in open_roots():
		if r2.id == r.id: continue
		for o in r2.verbs: other.append({"t":form(o, p),"he":true,"why":english(o, p),"b":o.b})
	other.shuffle()
	if near.size() + pers.size() > 3: w = near + pers.slice(0, 3 - near.size())
	w += other
	var fade := show_he("אָ", key) == "א"
	var q := {"kind":"verb","key":key,"root":r.root,"b":v.b,"audio":f,"full":f,"fade":fade,"title":mix(english(v, p)),"sub":"Root " + r.root + "   " + r.idea,"he_title":"",
		"explain":f + "  =  " + english(v, p),"note":v.get("note", ""),"back":["verb", r, v]}
	if sentence:
		q.he_title = v.s[1].replace("{v}", "_____"); q.title = mix(v.s[2]); q.sub = "Fill the gap"
		q.audio = v.s[1].replace("{v}", f); q.explain = q.audio
	return _finish(q, {"t":f,"he":true,"why":english(v, p),"b":v.b}, w)
## Hebrew verb -> meaning
func q_verb_meaning(r: Dictionary, v: Dictionary) -> Dictionary:
	var ps := persons(v); var p: String = ps.pick_random(); var f := form(v, p); var w := []
	for o in r.verbs:
		if o.b != v.b: w.append({"t":english(o, p),"he":false,"why":form(o, p)})
	for q2 in ps:
		if q2 != p: w.append({"t":english(v, q2),"he":false,"why":form(v, q2)})
	w.shuffle()
	var o2 := open_roots().filter(func(x): return x.id != r.id); o2.shuffle()
	for x in o2: w.append({"t":english(x.verbs[0], p),"he":false,"why":form(x.verbs[0], p)})
	var q := {"kind":"mean","key":vkey(r, v),"b":v.b,"audio":f,"title":"","he_title":show_he(f, vkey(r, v)),"full":f,"sub":"What does it mean?","explain":f + "  =  " + english(v, p),"back":["mean", r, v]}
	return _finish(q, {"t":english(v, p),"he":false,"why":f}, w)
func q_word(given = null) -> Dictionary:
	var x = given if given != null else pick(words, func(a): return "w:" + a[0]); var same := words.filter(func(a): return a[2] == x[2] and a != x); same.shuffle()
	return _two_way(x, "w:" + x[0], same, "word")
func q_sentence(listen := false) -> Dictionary:
	var x = pick(sentences, func(a): return "s:" + a[0])
	var q := {"kind":"sentence","key":"s:" + x[0],"audio":x[0],"he_title":x[0],"full":x[0],"title":"","sub":"Listen: what did it say?" if listen else "What does it say?","listen":listen,"explain":x[0] + "  =  " + x[1],"back":["sentence", x]}
	return _finish(q, {"t":x[1],"he":false,"why":""}, x[2].map(func(a): return {"t":a,"he":false,"why":""}))
func q_reply() -> Dictionary:
	var x = pick(replies, func(a): return "r:" + a[0]); var w := []
	for i in x[4].size(): w.append({"t":x[4][i],"he":true,"why":x[5][i]})
	var q := {"kind":"reply","key":"r:" + x[0],"audio":"miriam|" + x[0],"he_title":x[0],"full":x[0],"title":"","sub":"Pick the reply that fits","explain":x[2] + "  =  " + x[3],"extra_en":x[1],"say":x[2],"back":["reply", x]}
	return _finish(q, {"t":x[2],"he":true,"why":x[3]}, w, 2)
func nouns_for(rs: Array) -> Array:
	var a := []
	for r in rs:
		for n in r.nouns: a.append([n[0], n[1], n[2], r.root, r.idea])
	return a
func q_noun(rs: Array, pattern_only := false) -> Dictionary:
	var pool := extra.duplicate() if pattern_only else nouns_for(rs)
	var x = pick(pool, func(a): return "n:" + a[0]); var pat: String = x[2]
	var others := (nouns_for(open_roots()) + extra).filter(func(a): return a[1] != x[1] and (a[3] != x[3] or pat == "")); others.shuffle()
	var sib := pool.filter(func(a): return a[3] == x[3] and a != x); if pat == "": sib = sib.slice(0, 1)
	var w := (sib + others).map(func(a): return {"t":a[1],"he":false,"why":a[0]})
	var clue: String = "Root " + x[3] + " : " + x[4]
	if pat != "": clue += "\nPattern " + patterns[pat].show + " : " + patterns[pat].clue
	var q := {"kind":"noun","key":"n:" + x[0],"audio":x[0],"he_title":x[0],"full":x[0],"title":"","sub":clue,"explain":x[0] + "  =  " + x[1],"noun":x[0],"back":["noun", x]}
	return _finish(q, {"t":x[1],"he":false,"why":x[0]}, w)
func pick_verb(rs: Array, b := "") -> Array:
	var a := []
	for r in rs:
		for v in r.verbs:
			if b == "" or v.b == b: a.append([r, v])
	if a.is_empty(): return []
	return pick(a, func(x): return vkey(x[0], x[1]))
func defend_q(rs: Array, listen := false) -> Dictionary:
	var d := randf()
	if d < 0.40: var rv := pick_verb(rs); return q_verb_meaning(rv[0], rv[1])
	if d < 0.72 and not listen: return q_word()
	return q_sentence(listen)
func note_miss(q: Dictionary) -> void:
	run_stats.miss.append(q.explain); missed.append([2, q.back]); missed.append([6, q.back])   # soon, then once more later in the run
func build(b: Array) -> Dictionary:
	match b[0]:
		"verb": return q_verb(b[1], b[2], randf() < 0.4)
		"mean": return q_verb_meaning(b[1], b[2])
		"word": return q_word(b[1])
		"noun": return q_recall(b[1])
	return {}
## A question missed earlier in this run, when its turn comes. force: for the lamp-side review.
func due(force := false) -> Dictionary:
	if not force:
		for m in missed: m[0] -= 1
	for m in missed:
		if (m[0] <= 0 or force) and m[1][0] in ["mean", "word", "noun", "verb"]: missed.erase(m); return build(m[1])
	return {}
## How overdue a word is: above 1 means its memory interval has passed.
func overdue(k: String) -> float:
	var e = s.m.get(k, null)
	if e == null or e.size() < 4 or int(e[1]) == 0: return 0.0
	return (Time.get_unix_time_from_system() - float(e[3])) / 86400.0 / maxf(0.02, DAYS[clampi(int(e[0]), 0, 5)])
func due_items(n: int) -> Array:
	var a := []
	for k in s.m:
		if overdue(k) > 1.0 and k.get_slice(":", 0) in ["w", "n"] or (overdue(k) > 1.0 and _verb_of(k).size()): a.append(k)
	a.sort_custom(func(x, y): return overdue(x) > overdue(y)); a = a.slice(0, n); a.shuffle(); return a
func _verb_of(k: String) -> Array:
	for r in open_roots():
		if k.begins_with(r.id + ":"):
			for v in r.verbs:
				if vkey(r, v) == k: return [r, v]
	return []
func _find(arr: Array, he: String):
	for x in arr:
		if x[0] == he: return x
	return null
func review_q(k: String) -> Dictionary:
	var he := k.substr(2)
	if k.begins_with("w:"): var x = _find(words, he); return q_word(x)
	if k.begins_with("n:"): var y = _find(nouns_for(roots) + extra, he); return q_recall(y) if y != null else q_word()
	var rv := _verb_of(k); return q_verb(rv[0], rv[1], true) if randf() < 0.5 else q_verb_meaning(rv[0], rv[1])
## Mystery words you solved before come back without the clues.
func old_friend() -> Dictionary:
	var known := (nouns_for(roots) + extra).filter(func(a): return s.nouns.has(a[0]))
	if known.size() < 3: return {}
	return q_recall(pick(known, func(a): return "n:" + a[0]))
func q_recall(x: Array) -> Dictionary:
	var pool := (nouns_for(open_roots()) + extra).filter(func(a): return a[1] != x[1]); pool.shuffle()
	return _two_way(x, "n:" + x[0], pool, "noun")
## The same word is asked in a harder way as you learn it: read it, then hear it, then find it in Hebrew.
func _two_way(x: Array, key: String, pool: Array, kind: String) -> Dictionary:
	var lvl := box(key); var q := {"kind":kind,"key":key,"audio":x[0],"full":x[0],"title":"","explain":x[0] + "  =  " + x[1],"back":[kind, x]}
	if lvl >= 3 and randf() < 0.6:
		q.merge({"he_title":"","title":x[1],"sub":"Which word is it?","quiet":true}); return _finish(q, {"t":x[0],"he":true,"why":x[1]}, pool.map(func(a): return {"t":a[0],"he":true,"why":a[1]}))
	q.merge({"he_title":show_he(x[0], key),"sub":"Listen: which word was that?" if lvl == 2 else "What does it mean?","listen":lvl == 2})
	return _finish(q, {"t":x[1],"he":false,"why":x[0]}, pool.map(func(a): return {"t":a[1],"he":false,"why":a[0]}))
func spell_word() -> Array:
	var pool := words.filter(func(a): var n := strip(a[0]).length(); return n >= 3 and n <= 5 and not " " in a[0])
	return pick(pool, func(a): return "sp:" + a[0])
func totals() -> Dictionary:
	var k := 0; var l := 0
	for x in s.m.values():
		if int(x[1]) > 0: l += 1
		if int(x[0]) >= 4: k += 1
	return {"met":l,"known":k}
