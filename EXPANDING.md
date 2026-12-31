# Adding to the game

Most new content is a text file. Put a `.json` file in `game/data/packs/`, push, and the game loads it. `example-kitchen.json` is a small working example.

## What a pack can hold

```json
{
 "words": [["כּוֹס", "cup, glass", "home"]],
 "sentences": [["הַכּוֹס עַל הַשֻּׁלְחָן", "The cup is on the table", ["wrong 1", "wrong 2", "wrong 3"]]],
 "replies": [["question", "its English", "right reply", "its English", ["wrong", "wrong"], ["English", "English"]]],
 "extra": [["מַבְרֵג", "screwdriver", "maqtel", "ב־ר־ג", "screwing"]],
 "roots": [], "binyanim": {}, "patterns": {}, "foes": {}, "relics": {}, "regions": [], "who": {}, "scenes": {}
}
```

Use at least four words per category, because wrong answers come from the same category.

## A new root

```json
{"id": "shmr", "root": "שׁ־מ־ר", "idea": "guarding", "tier": 1,
 "verbs": [{"b": "paal", "he": "שָׁמַר", "sh": "שָׁמְר", "ps": "שָׁמַרְ", "en": "guarded",
            "s": ["he", "הוּא {v} עַל הַשַּׁעַר", "He guarded the gate"]}],
 "nouns": [["שׁוֹמֵר", "guard", ""]]}
```

- `he` is the "he" form.
- `sh` is the base for she and they (the game adds ָה and וּ).
- `ps` is the base for I, you and we (the game adds תִּי, תָּ, תְּ and נוּ).
- `forms` overrides any irregular form: `"forms": {"we": "הֶאֱמַנּוּ"}`.
- `persons` limits which subjects are used.
- `tier` is when it unlocks: 1 at the start, 2 after the first boss, and so on.
- To add verbs to a root that already exists, reuse its `id`.

## A new binyan

Add it under `binyanim`, then use its key as `b` in verbs:

```json
{"piel": {"name": "Pi'el", "icon": "ic_star", "effect": "strike", "effect_name": "Strike",
          "lesson": ["What it usually does.", "לִמֵּד", "he taught", "What it does in battle."]}}
```

`effect` can be `strike`, `burn` or `shield`. A new kind of effect needs a few lines in `player_turn()` in `game/main.gd`.

## Enemies, areas and bosses

Copy an entry from `game/data/world.json` and change it.

- Enemy art: `game/art/<id>.png`, 12 frames in a row (6 idle, wind-up, strike, hit, recover, hurt, defeated).
- Area art: `bg_<name>.png` (320x200) and `bg_<name>_anim.png` (8 frames).
- A boss also needs `<id>_boss` and `<id>_win` scenes. Its cutscenes, `cin_<id>_in.png` and `cin_<id>_out.png`, are optional.

## Voices

New text works without a voice clip. To record clips, run `python3 tools/voice.py`, which needs the voices listed in the README. It only makes the missing ones.

## Building it yourself

`GODOT=/path/to/godot tools/build.sh "What changed"` writes `release/`. Change the version in `game/version.txt`.
