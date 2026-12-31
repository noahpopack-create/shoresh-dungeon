#!/bin/bash
# Installs the Shoresh Dungeon launcher on a Steam Deck (or any Linux PC). Safe to run again.
set -e
REPO="${1:-noahpopack-create/shoresh-dungeon}"
RAW="https://raw.githubusercontent.com/$REPO/main"
DIR="$HOME/ShoreshDungeon"; APP="$HOME/.local/share/applications/shoresh-dungeon.desktop"
mkdir -p "$DIR" "$HOME/.local/share/applications"
echo "Downloading the launcher..."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
curl -fL --progress-bar "$RAW/release/launcher.tar.gz" -o "$T/l.tgz"
curl -fsL "$RAW/release/launcher.sha256" -o "$T/sum"
echo "$(cut -d' ' -f1 "$T/sum")  $T/l.tgz" | sha256sum -c --quiet
tar -xzf "$T/l.tgz" -C "$DIR"; chmod +x "$DIR/ShoreshDungeon"; echo "$REPO" > "$DIR/repo.txt"
cat > "$APP" <<D
[Desktop Entry]
Type=Application
Name=Shoresh Dungeon
Comment=Learn Hebrew by roots and binyanim
Exec="$DIR/ShoreshDungeon"
Icon=$DIR/icon.png
Terminal=false
Categories=Game;
D
chmod +x "$APP"
if [ -d "$HOME/Desktop" ]; then cp "$APP" "$HOME/Desktop/" && chmod +x "$HOME/Desktop/shoresh-dungeon.desktop"; fi
if command -v steamos-add-to-steam >/dev/null 2>&1; then steamos-add-to-steam "$APP" && echo "Added to Steam."; else echo "In Steam: Games > Add a Non-Steam Game > Shoresh Dungeon."; fi
echo "Done. Start Shoresh Dungeon from Steam or the desktop."
