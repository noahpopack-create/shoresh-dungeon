#!/bin/bash
# Packs the game for the launcher. Usage: tools/build.sh "What's new"   (needs Godot 4.5.1 as $GODOT)
set -e
cd "$(dirname "$0")/.."; G="${GODOT:-godot}"; mkdir -p release
"$G" --headless --path . --import >/tmp/import.log 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error" /tmp/import.log; then exit 1; fi
"$G" --headless --path . --export-pack game release/new.pck >/tmp/pack.log 2>&1
test -s release/new.pck
python3 - "$1" <<'P'
import json,hashlib,os,sys
v=open("game/version.txt").read().strip(); f="release/version.json"
old=json.load(open(f)) if os.path.exists(f) else {"build":0}
os.replace("release/new.pck","release/game.pck"); d=open("release/game.pck","rb").read()
json.dump({"build":old["build"]+1,"version":v,"notes":sys.argv[1] if len(sys.argv)>1 else "","size":len(d),"sha256":hashlib.sha256(d).hexdigest()},open(f,"w"),indent=1,ensure_ascii=False)
print(open(f).read())
P
