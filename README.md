# Souls of Azeroth

A Dark Souls / Elden Ring touch for WoW: Forever (interface 16001).
The addon is available in English and French (`/souls lang`).

## Installation

1. Close the game.
2. Copy the `SoulsOfAzeroth` folder into
   `World of Warcraft\_forever_\Interface\AddOns\`
   (`SoulsOfAzeroth.toc` must sit directly in `AddOns\SoulsOfAzeroth\`).
3. Start the game and make sure the addon is ticked in the addon list.

## What it does

| Moment | What you see |
|---|---|
| Death | YOU DIED (red, darkened screen) |
| Coming back to life | SOULS RETRIEVED / RUNES RECOVERED |
| Dungeon or raid boss killed | VICTORY ACHIEVED / GREAT ENEMY FELLED + boss name |
| Elite, rare or world boss killed outdoors | ENEMY DEFEATED / GREAT ENEMY FELLED |
| Resting (inn, city) | BONFIRE LIT / SITE OF GRACE DISCOVERED |
| Level up | LEVEL X |
| Zone change | Zone name, with "New region discovered" the first time (zones already revealed on your world map, and hearthstone destinations, never count as new) |
| Low health (below 25%) | Heartbeat (no visual: WoW already shows its own red warning) |
| Dungeon / boss fight | Custom music (optional) |

Sounds only, no banner: summoning sound when you arrive after a hearthstone, teleport or
accepted summon; "Hellooo" and "Praise the Sun!" on `/hi` and `/praise`, and voice lines on
`/thank`, `/bye`, `/cheer` and `/bow` (yours or a nearby player's; WoW's own voice lines for
these emotes are muted while the option is on); parry sound; Estus sound
on healing potions and healthstones.

Banners appear in the upper part of the screen. During the big moments (boss killed, great
enemy felled, death), the game's own sounds (combat, ambience, voices, music) are lowered for
a few seconds so the Souls sound is heard even in a noisy fight; the master volume is not
touched. Turn it off with "Lower game sounds during big moments" on the options page.

## Commands

- `/souls`: enable / disable
- `/souls config`: options page (also in Options > AddOns > Souls of Azeroth):
  turn each feature on or off, pick the style and language, test each effect
- `/souls test all`: plays every effect in a row (or `/souls test death`, `boss`, `rest`…)
- `/souls style ds|er|mix`: Dark Souls texts, Elden Ring texts, or a random mix
- `/souls lang fr|en|auto`: "VOUS ÊTES MORT" or "YOU DIED"
- `/souls music on|off`, `/souls sfx on|off`
- `/souls debug`: prints internal errors in the chat

## Ground messages

As in Dark Souls, you can leave messages where you stand:

- `/souls write` opens the writing window: pick a template ("%s ahead", "Be wary of %s"...) and a word from a list.
- When you pass near a message (about twelve meters), an orange glyph appears at the bottom of the screen: click it to read the message, **appraise** it or, if it is yours, delete it.
- Messages also show up on the world map.
- When someone appraises your message, a "MESSAGE APPRAISED" banner appears.
- `/souls messages`: number of messages known on the realm.

Messages are shared with every player on the realm who has the addon, through a hidden channel (`SoulsOfAzeroth`). Only numbers (template, word) travel: no free text, and everyone reads messages in their own language. Players who were offline receive them gradually, as each player relays a few every 3 to 5 minutes. Limits: 10 messages per player, 400 kept per realm, outdoors only (the position is not available in instances).

## Sounds and music

Put `.ogg` files in `sounds\` with these exact names (all optional):

| File | When |
|---|---|
| `you_died.ogg` | death |
| `victory.ogg` | boss killed (Dark Souls style) |
| `felled.ogg` | boss or elite killed (Elden Ring style) |
| `bonfire.ogg` | resting (Dark Souls style) |
| `grace.ogg` | resting (Elden Ring style) |
| `retrieved.ogg` | coming back to life |
| `levelup.ogg` | level up |
| `new_area.ogg` | new zone discovered |
| `activate.ogg` | enabling with `/souls` |
| `summon.ogg` | arrival after a hearthstone, teleport or accepted summon |
| `hello.ogg` | `/hi` by you or a nearby player (WoW's own hello voice is muted while this is on) |
| `praise.ogg` | `/praise` by you or a nearby player |
| `thank.ogg` | `/thank` by you or a nearby player |
| `bye.ogg` | `/bye` by you or a nearby player |
| `cheer.ogg` | `/cheer` by you or a nearby player |
| `bow.ogg` | `/bow` by you or a nearby player |
| `parry.ogg` | you parry an attack |
| `estus.ogg` | healing potion or healthstone |
| `heartbeat.ogg` | health below 25% (repeated) |
| `music\dungeon.ogg` | music in dungeons |
| `music\boss.ogg` | music during a boss fight |

- If a sound effect is missing, the addon plays a built-in WoW sound instead, except for the
  emote voice lines: put `thank.ogg`, `bye.ogg` and `cheer.ogg` in place, or turn "Other
  emotes" off, otherwise those emotes stay silent (WoW's own voice is muted).
- Music is off by default: once both files are in place, type `/souls music on`. Game music must be enabled in the sound options.
- **WoW only detects new files at startup**: after adding some, quit and restart the game (`/reload` is not enough).
- Converting to `.ogg`: `ffmpeg -i sound.wav -c:a libvorbis -q:a 5 sound.ogg`

## Font (optional)

By default the addon uses Morpheus, the gothic font shipped with WoW. For a font closer to
the Souls games, put Optimus Princeps **SemiBold** (Manfred Klein, free for personal use) in
`fonts\title.ttf`. The Regular weight lacks the accented capitals. SemiBold lacks a few
accented lowercase letters (é, ê, è…): text containing them automatically falls back to
Morpheus. Do not redistribute the font without checking its licence.

Visual styles (`/souls style`): `ds` = narrow black band and muted colors;
`er` = wider, softer band and warmer gold.

## Troubleshooting

- `/console scriptErrors 1` shows Lua errors, or install BugSack: each addon error is
  reported there once.
- `/souls debug` also prints every internal addon error in the chat.

## Tests (development)

The tests run outside the game by simulating the WoW API (requires [uv](https://docs.astral.sh/uv/)):

```
uv run tests/run.py
```

They load the files in `.toc` order, fire events (death, boss, loading screens, received
messages...) and check the sounds played. There is no need to copy `tests/` into the game;
`.pkgmeta` also leaves it out of CurseForge packages.

## Publishing on CurseForge

The addon is acceptable as is (readable code, free). For a public release, do not include
sounds or music taken from Dark Souls or Elden Ring: ship the code only, and rely on the
built-in WoW sounds or royalty-free sounds.
