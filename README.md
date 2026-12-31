# Shoresh Dungeon

A Hebrew-learning dungeon game for the Steam Deck and Windows laptops. Three-letter roots are your weapons and binyanim are your moves, in tunnels under an ancient Jerusalem.

## Download

- **Windows:** [ShoreshDungeon-Windows.zip](https://github.com/noahpopack-create/shoresh-dungeon/raw/main/release/ShoreshDungeon-Windows.zip) ([how to install](#install-on-a-windows-laptop))
- **Steam Deck:** [use the one-line installer](#install-on-a-steam-deck)

## Install on a Steam Deck

1. Press **Steam > Power > Switch to Desktop**.
2. Open **Konsole** and paste this line, then press Enter:

   ```
   curl -fsSL https://raw.githubusercontent.com/noahpopack-create/shoresh-dungeon/main/install.sh | bash
   ```
3. Return to Gaming Mode. **Shoresh Dungeon** is in your library under Non-Steam.

If it isn't in your library, open Steam in Desktop Mode and choose **Games > Add a Non-Steam Game > Shoresh Dungeon**.

The first start downloads the game. After that it works offline. When a new version is on GitHub, the launcher asks before updating. Saves are kept.

## Install on a Windows laptop

1. Download [ShoreshDungeon-Windows.zip](https://github.com/noahpopack-create/shoresh-dungeon/raw/main/release/ShoreshDungeon-Windows.zip).
2. Right-click it and choose **Extract All**.
3. Open **ShoreshDungeon**. Windows may warn that it doesn't recognize the app, because it isn't signed. Choose **More info > Run anyway**.

It downloads the game on the first start and asks about updates the same way. Progress is saved separately on each device.

## Cover art

If you add the game to Steam, it fills in its own cover art the next time it starts. Restart Steam to see it. The pictures are in `game/steam/`, and `tools/covers.py` makes them.

## The Cold Night

The first walkable area. You learn each word by seeing it happen, then use it on people, animals and monsters. A verb is a **root** (left and right) in a **binyan** (up and down), and whatever you pick is acted out. Its words are in `game/data/adventure.json`, and the story is in `game/adventure.gd`.

- Walk: left stick or arrows (or A and D). Use or speak: A or Enter. Hear a word, or replay how you learned it: left shoulder button or H.

## Controls

| Button | Action |
|---|---|
| X, Y, A, B | Pick that answer |
| D-pad or stick, then A | Menus |
| L1 | Hear it |
| R1 | Use a hint |

Keyboard: 1 to 4 for answers, arrows and Enter for menus, Esc to go back, H to hear, J for a hint, E for English in conversations, F11 for window or full screen. A mouse works everywhere too. The button pictures change to match what you're using.

## Hebrew takes over

Menu words, subjects (he, she, we) and words you know well slowly switch from English to Hebrew. Hold **View** (Tab on a keyboard) to see the English. You can change this in Settings.

## How words come back

- A missed word returns twice in the same run, first soon and then later.
- Learned words return after about 1, 3, 7 and 16 days. Each run opens with the ones that are due.
- The same word gets harder as you learn it: read it, then hear it, then find it in Hebrew.
- Mystery words you solve return later without their clues.
- Nikud fades from verbs you've mastered. You can change this in Settings.

## Making changes

See [EXPANDING.md](EXPANDING.md). Any push that changes `game/` rebuilds the game on GitHub, and the Deck then offers the update.

## Credits

- Engine: [Godot](https://godotengine.org) (MIT license)
- Fonts: Rubik, Frank Ruhl Libre, Noto Sans Hebrew, Pixelify Sans (SIL Open Font License, in `game/fonts/OFL.txt`)
- Hebrew voices: Piper with the SASPEECH voice, and israwave, with pronunciation by Phonikud. Check the voices' licenses before selling the game.
- Music was written for this game and is played with the FluidR3 instrument sounds by Frank Wen (MIT license). `tools/score.py` makes it.
- Sound effects, art and code were made for this game.
