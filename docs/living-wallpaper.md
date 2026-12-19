# The living wallpaper

The pictures redrawn live as coloured ASCII on the desktop: effects, the random mix, saved configurations and test mode.

[← back to the README](../README.md)

## Drawn live

`liv live on` (*drawn: live* in the sidebar) swaps the still pictures for **Living ASCII**, a Plasma wallpaper that
draws the same pictures live, character by character, from their photos: the same
characters, colours and place on the screen as the PNG, but they can move. Every
`liv` command keeps working; changing picture plays a transition. `liv live off` goes
back to the still pictures.

Transitions: *morph* (characters climb down and up the ramp), *focus* (zooms out and
back in), *typein* (a cursor types the new picture over the old one, line by line, so
the shape never jumps), *fade*, *cut*. A new mix or configuration fades the wallpaper
down and back up instead of switching at once.

| Family | Settings (`liv set NAME VALUE`) |
|---|---|
| Transitions | `transition` morph, focus, typein, fade, cut · `transition-colour` on/off · `speed` 0.3-3 |
| Reactions | `columns` (0 = as the PNG, by format; same space, bigger or smaller characters) · the effects below, each `on`/`off` with its own settings · `night-dim` on/off |
| Colours | `colour-mode` original, palette, mono, duo, white, boosted · `palette` main (the most used colours) or spread (the 3 farthest apart) · `colour-by-hour` on/off · `cycle` on/off, `cycle-source` picture, synthwave, sunset, ocean, forest, fire, ice, neon, gold, tour (every palette in turn, gliding from one to the next), custom, `cycle-period`, `custom1`-`custom3` #rrggbb · `colour-sweep` on/off |
| Performance | `fps` 5-60 (only while something moves; a still picture costs nothing) · `pause-covered` on/off (stops while a maximized or fullscreen window hides the desktop; on at first) · `battery-fps` 0-60 (at most this many on battery, 10 at first; 0: as on mains) |

```sh
liv set                          # every setting, its value and what it accepts
liv set cycle-source             # the value of one
liv set cycle-source sunset      # change it (Tab completes names and values)
liv set transition fo            # the first letters are enough: focus
liv set speed 9                  # out of range: kept at the limit (3)
```

Colours stay smooth: in a transition each picture keeps its own colours (the one
leaving in its colours, the one coming in its colours from its first character), and
changing a colour setting (mode, cycled palette, your colours, or the hour with
`colour-by-hour`) glides from the old colours to the new ones in under a second.

Only `boosted` and the cycle palettes other than `picture` use colours that are not in
the picture. The same settings are in the desktop's wallpaper settings (right-click the
desktop, **Desktop and Wallpaper**) and in the sidebar.

### Effects

All off at first; turn them on with `liv set NAME on`, in the sidebar (under
*reactions*) or in the desktop's wallpaper settings. They mix freely.

| Effect | What you see | Settings (default) |
|---|---|---|
| `breathe` | The number of columns slowly grows and shrinks: the characters get finer and coarser in the same space | `breathe-min` (110), `breathe-max` (190), `breathe-period` (12 s) |
| `shimmer` | Now and then a character steps a little along the ramp and glints | `shimmer-amount` (0.03) |
| `sweep` | A band of light crosses the screen, lighting the picture as it passes (and on through a change of picture) | `sweep-every` (8 s) |
| `colour-sweep` | A band crosses the screen, showing the picture in its original colours as it passes (with another colour mode) | `sweep-every` |
| `drift` | The photo slides and zooms slowly under the characters while the frame stays put, so the art keeps being made again | `drift-amount` (0.08: up to 8 %), `drift-period` (90 s) |
| `cursor` | A prompt line `❯ █` under the art, the cursor blinking in the picture's colour; now and then it types the picture's name, holds it and erases it | |
| `ripple` | Now and then a slow ring spreads from a point of the picture; the characters it passes step along the ramp and settle back | `ripple-every` (45 s) |
| `decay` | Now and then a few patches of characters crumble into lighter ones, nearly empty out, and build up again | `decay-every` (40 s) |
| `crt` | An old screen: a soft band rolling down, fine scanlines, a slight flicker | `crt-strength` (0.5) |
| `sunlight` | A light crosses the picture with the hours: from the left at `light-from`, highest at midday, gone to the right at `light-to`, off at night. Characters get denser and brighter on the lit side, lighter away from it; the colours stay the picture's | `light-strength` (0.5), `light-from` (7), `light-to` (19) |
| `pulse` | The picture beats with the music playing: denser, brighter characters on loud parts, a slight breathing with the bass | `pulse-strength` (0.6) |
| `lens` | Characters twice as fine around the mouse pointer, over the empty desktop | `lens-size` (160 px) |
| `dark-edges` | The dark parts of the picture that reach its border (a dark frame, a dark background) melt into the black around it, so the picture has no visible edge; dark parts inside the subject stay, and so does anything textured or shaded (hair, a hood in shadow): only flat dark melts. Worked out once per picture (an *edge map*, `live/NAME.edge.png`), so changing the level costs nothing | keep, black, dark, deep |
| `dust` | A few faint characters (`.` `'` `*`) drift up through the black around the art, twinkling in its colours | `dust-through` off, black (also through the picture's near-black parts, so a black frame inside the image is background), dark (its dark parts too) |
| `fireflies` | A few points of light wander slowly through the black, blinking now and then; the picture's characters light up softly as one passes | `fireflies-count` 1-12 |
| `trail` | Moving the pointer over the desktop leaves characters that scatter up and apart like stirred dust, then fade (over the picture too) | `trail-length` 0.4-3 s |

The music pulse needs the sound level, which a wallpaper cannot read itself: it starts
`wall audio`, a small helper that measures how loud the speakers are (nothing else,
nothing recorded) and answers on `127.0.0.1` only. It stops by itself 15 seconds after
the pulse is turned off. The mouse lens follows the pointer from the desktop window
itself, so the icons' layer lying over the wallpaper does not hide it.

After updating the plugin's own files (not its settings), Plasma loads them again with
`systemctl --user restart plasma-plasmashell` (the desktop and panels blink; windows
stay).

## Extended pictures

A narrow picture (one that takes less than half the screen's width) can be shown
extended: its own background continued on both sides, fading into the black, so the
characters fill the screen. The photo itself stays untouched in the middle.

```sh
liv extend setup     # once: a Python environment and the models (about 1.1 GB)
liv set extend on    # show them extended; the ones not done yet are made in the background
liv extend list      # the narrow pictures, and which are done
liv extend NAME      # one picture now (again, if done)
liv extend off NAME  # never extend this one (without NAME: the picture on screen)
liv extend on NAME   # allow it again
```

When an extension looks wrong, `liv extend off` (or *no extension* in the sidebar's
actions, on the picture on screen) deletes it and its puddle, and the picture is never
extended again: it shows in its own look at once, keeps its own puddle, and unfold
skips it. The list is kept in `~/.local/state/logo-wall/no-extend`; `liv extend list`
shows the ones turned off.

It is done once per picture, before the ASCII conversion (about 20 seconds each, on the
processor, nothing leaves the computer), by `extend-pictures`:

1. **The subject**: two cut-out models (U²-Net, and one trained on anime art) say what
   must never be copied.
2. **The background band** of each row: from the edge to the subject; a long straight
   line (a window, a frame) ends it.
3. **Pattern**: small patches of that band, from about the same height, laid like a
   quilt, then taken from the full-size photo.
4. **Halo**, where the subject touches the edge: a mirror of the last columns blurring
   into the glow of the edge colours, with grain (a smooth gradient becomes contour
   lines in ASCII).
5. **LaMa**, a small inpainting model, next to the picture where the halo would be: it
   carries lines and shapes across the edge.
6. Pattern, LaMa and halo **blended by row**, over many rows, and **faded** to black.

What it needs takes about 1.1 GB: the Python environment (600 MB) and LaMa (200 MB) in
`~/.local/share/living-ascii`, the cut-out models (340 MB) in `~/.rembg`. The wider
photos take about 0.3 MB each. Without the environment and the models, the pictures
already extended still show extended; only new ones are not made.

The wider photo and its data are kept beside the picture (`live/NAME.ext.jpg`,
`NAME.ext.json`) and put back after every sync while the picture is the same. The
wallpaper multiplies the columns by how much wider the picture got, so the characters
stay the size they were. Switching the setting changes the picture on screen at once,
with a transition, as from one picture to another. While it is on (or unfold), every sync extends the new narrow pictures in the background, at
the lowest priority. The first time, for a whole collection, that takes a few hours.


## Puddle of colour

Each picture can have a puddle around it: its edge colours run a little way into the
black (about a tenth of the screen's height at most), blurring and fading, with an
irregular outline like spilled paint, so the picture does not end on a hard border.

```sh
liv set puddle on    # the puddles not made yet are made in the background (a few minutes)
```

The picture itself stays exactly as it is without the puddle: same place, size and
shape on screen. Like the edge maps, it needs nothing installed: `logo-wallpapers
--puddles` makes it, about half a second a picture, at a point per character: the
picture mirrored out into the black, blurred more and more with distance, faded, with
grain all along (a smooth gradient becomes stripes of one character in ASCII), and
bright edges reach less far (a white background must not light the whole screen). A
picture with no room around it gets none.

There is no seam between the two: next to the picture the puddle is its edge itself,
and only a few characters out does it start fading (enlarged with the picture's own
colours under it, not black). Where it starts fading varies from row to row: a fade at
the same distance all along would line up the ramp's thin characters ( | [ { ) into a
ring, a thin dark line between the picture and its puddle that breathing (or anything
that changes the columns) makes move.

Some photos have such a line of their own: 1 to 3 pixels of near black along a side, a
crop's leftover. On the black of the screen it does not show; between a picture and its
puddle or extension it does, and an extension made from it starts dark (the picture
seems to stop there, in a straight line). `edge-lines` finds them, and the puddle and
the extension are made from the photo without them: each of their pixels becomes the
first one inside it, on its row. It leaves clean pictures alone (they come out the same,
byte for byte): a side counts only when its line is much darker than just inside it on
nearly every row, not on average, and the picture is normal right after it. A wider dark
band is a frame, part of the picture: kept. To see which pictures have one:
`~/.local/lib/living-ascii/edge-lines ~/.local/share/fastfetch-ascii-art-terminal-theme/live/NAME.jpg`.

That misses lines that are not quite at the edge, not on nearly every row, or not as
dark as that (a scan's shadow, a border a few pixels in), and the sides made for a
picture can start with a dark hairline of their own. So once an extension is made, its
two seams are mended: a column within a few pixels of a seam (up to 18 across) is part
of a line when, on at least 4 rows in 10 with something around them, it is darker than
60 % of what most of the 12 columns on each side reach (a busy pattern is no line). It
is filled with the columns beside it, mirrored, so their texture goes on; only its
pixels darker than the fill change. Extensions made before were mended once in place
(their halo and edge map made again): `extend-pictures --mend` does it by hand.

A puddle gets the same mending where its picture meets it, on all four sides (`mend` in
edge-lines, in plain Python: the puddles are made without numpy). It matters there more
than it seems: at a character per 4 or 5 pixels, a line of 2 pixels makes the picture's
last column of characters dark enough to be spaces, while the puddle beyond goes on bright:
an empty column down the picture's side, the black line. Puddles made before were mended
once in place (`logo-wallpapers --puddles` does it first).

Only a coloured border goes on into a puddle. A dim or dark border only dissolves into
the black, over about ten characters, at a distance that varies along it: no puddle there
(it would draw a ring around it), but no straight cut either, which is what a dim but
textured border (rock, foliage in shadow) would leave if it simply stopped. Between a
dark stretch and a coloured one, the puddle comes in gradually.
Dark edges work as without the puddle: the picture keeps its own edge map, and so does
its border as it dissolves (as visible as the picture beside it, giving way to the
puddle's own brightness further out). A flat dark frame melts away with its dissolve;
a textured dim border stays as long as the picture next to it, then thins out.

It is kept beside the picture (`live/NAME.puddle.jpg`, its edge map for dark edges, and
`NAME.puddle.json`), about 0.15 MB a picture, and put back after every sync while the
picture is the same. Switching the setting changes the picture on screen at once, with
a transition. An extended picture (`liv set extend on`) gets its own puddle, made around
the extension (`NAME.ext.puddle.*`): its sides already fade into the black, so it shows
above and below. It is made on the extension as if its sides were not faded, then faded
the same way: as wide as the extension and going out with its sides, in one soft shape
(made on the faded sides, it was a band over the picture alone, a step where the
extension began).


## Unfold now and then

```sh
liv set unfold on          # now and then the picture switches to its extended look, and later back
liv set unfold-every 90    # seconds between two switches (20 to 600)
```

For the pictures that have an extension (it makes them, like extend): every so often
the picture opens out to its extended look, with the transition, and later folds back.
With extend on, it is the other way round: the extended picture folds to its own look
for a while. A new picture always comes in its own look first.
## Smooth, always

Nothing on the wallpaper is meant to pop. Every change follows the same rules, whatever
brings it (a setting, the random mix, a configuration, a test sample):

1. **Nothing switches at once.** Every effect has a level that eases in and out
   (1-4 s), and a change of its strength eases too.
2. **The leaving picture leaves as it was.** What shapes a picture (its colours, its
   columns, dark edges, dust through it) is its own *look*, taken when it arrives: the
   settings that come with the next picture do not touch it.
3. **What comes, comes after; what goes, goes with it.** An effect that comes with a
   picture starts once that picture is on screen; one that goes fades with the
   leaving picture, over what is left of its transition.
4. **What goes on, goes on.** An effect on before and after a change keeps going: dust,
   fireflies and the trail have their own grid on the screen (not the picture's), the
   sweeps are bands across the screen, and their colours blend into the next picture's.
5. **Rhythms run on.** Changing a period (sweep, drift, ripple, decay, colour cycling,
   breathing) changes the speed, not where the effect is in its cycle.
6. **A change made alone glides.** Colours, columns, dark edges and dust through changed
   from the settings glide on the picture on screen.

The transitions themselves are the exception; so are the effects that are abrupt by
nature: a terminal cursor blinks and types, an old screen flickers, breathing changes
the columns one at a time.

`tests/smooth.py` checks this (it runs with `tests/test.sh`, or alone:
`tests/smooth.py dust fireflies`). It plays the wallpaper on an invisible screen (KWin's
virtual one), with slow transitions, for every effect through five moments (it comes
with a picture, stays across a change, goes with a picture, is turned on alone, off
alone), changes the periods of the rhythms while they run, and plays your
`~/Pictures/wall-effects-test` samples in order. Every frame is compared with the one
before: a change much bigger than the ones around it is a pop, and the two frames are
kept in `/tmp/liv-smooth-pops` to look at.

## Random mix

`liv mix on` (or *each picture: random mix* in the sidebar's *look*) gives every new picture its own mix.
While a configuration is checked (below) it waits: the sidebar says *paused*.
Don't like the mix on screen? `liv r` (or *another mix* under it in the sidebar) draws
a new one at once; the next picture still gets its own.
It picks by family, with 3 or 4 effects every time (`MIX_EFFECTS`), and breathing stays
rare:

| Family | Chances |
|---|---|
| Transition (never the same twice in a row) | morph 31 % · type-in 29 % · fade 28 % · focus 12 % |
| Motion (none after focus, which zooms already) | drift 26 % · breathing 9 % · nothing the rest |
| Characters (often two) | shimmer 44 % · ripple 46 % · decay 44 % |
| Light (one at most) | sweep 27 % · sunlight 24 % · old screen 19 % · colour sweep 13 % |
| Colour mode | original 35 % · palette 20 % · duotone 18 % · mono 15 % · boosted 12 % |
| Extras | cycling 40 % (the picture's own colours 60 % of the time) · dust 51 % · cursor 39 % · fireflies 24 % (vivid and night more, focus almost never; the pointer trail never: it is yours) · main or spread palette, colour version of the transition: even |

**Modes** (`liv mix mode MODE`, or *mode* under *each picture* in the sidebar):
how much the mix changes.

| Mode | The mix |
|---|---|
| auto (at first) | follows the hour: balanced from 7h, evening from 19h, night from 22h (below) |
| vivid | to look at, when you are not working: 4 or 5 effects, every transition (zoom-out often), drift and breathing often, two character effects often, a light almost always, boosted colours, cycling often; 115 % of your speed |
| balanced | the table above: 3 or 4 effects |
| focus | for working, small visible changes: 1 or 2 quiet effects (shimmer, sunlight, a slow drift, dust); fade or morph; mostly the picture's own colours; no cursor; 60 % of your speed |
| night | as at night below, at any hour |

**Black and white** (`liv mix bw on|off`, or *black & white* in the sidebar), with any
mode: white characters on black, the picture only in their shapes. The mode's movement
and light stay; colour cycling and the colour version of transitions go, and a colour
sweep becomes a light sweep.

In *auto*, the hours:

| | From | The mix |
|---|---|---|
| Day | 7h | balanced: 3 or 4 effects, all of them possible |
| Evening | 19h | 2 or 3 effects; no zoom-out transition, no old screen, no breathing, no boosted colours; transitions at 80 % of your speed |
| Night | 22h | 1 or 2 slow effects (dust, drift, shimmer); fade or morph; mono, duotone or palette colours mostly; dimmed; transitions at 65 % of your speed |

The hours are `CALM_HOURS` in `bin/wall`, the moods `MOODS`. Your speed and dimming come
back as they were with `liv mix off`. Saved configurations you checked still come
as they are, at any hour.

The music pulse and the mouse lens are not in it: they answer to you. Two mixes in a
row differ in at least 3 settings. The chances are the `MIX_*` lists in `bin/wall`.
`liv mix` (`r` in the sidebar) picks a new mix without changing the picture;
`liv mix off` puts your own settings back exactly.

**Bans**: what you do not like never comes in a mix again, in any mode:

```sh
liv mix bans                 # what can be banned, [x] on the banned ones
liv mix ban breathe          # an effect (part of the name is enough: "breath")
liv mix ban transition typein
liv mix ban colours mono     # a colour mode; "cycling", or one cycle's colours: "cycle fire"
liv mix allow breathe        # back in the mix
```

With so much banned that a mood cannot have its number of effects, a mix has as many as
are left. In the sidebar: *banned*, under *each picture*, opens the list.

Palette cycling holds each colour, then glides into the next, so a palette with two
close colours and a far one changes smoothly instead of flashing.

## Saved configurations

When a look is worth keeping, save it, then check it to put it on:

```sh
liv config save "Calm night"   # the living wallpaper's look as it is now
liv config                     # the list: [x] on the one that is on now
liv config on calm          # [x]: on now, and kept (part of the name is enough)
liv config off             # [ ]: your settings from before are back
liv config random              # keep a saved one, picked by chance
liv config keep                # keep the mix on now for every picture
liv config random all          # or a random mix, kept for every picture
liv config delete calm
liv config rename calm to "Calm sea"
```

**In turn**: your saved configurations one per picture, instead of the mix:

```sh
liv config turns on            # one per picture: each once (shuffled), then again
liv config in calm             # only the marked ones take turns (none marked: all of them)
liv config out calm
liv config turns next          # the next one now
liv config turns off           # your own settings back
```

The mix and the turns are one or the other: turning one on stops the other, and your own
settings, kept aside by the first, come back when the last one stops. A configuration
checked (kept for every picture) pauses both.

A configuration is the look: transitions, effects and colours, not the frames per
second. Checking one puts it on with a transition (the wallpaper fades down, changes,
and comes back), and it stays at the next pictures: while one is checked, the mix at
each picture is paused. One is checked at a time; checking another switches to
it, and unchecking always goes back to the settings you had before the first. A mix kept this
way has no saved name: it shows as `(kept mix)` (`liv config keep`, the mix on now)
or `(random mix)` (`liv config random all`), and unchecks the same way: then every
picture gets its own mix again. The sidebar's bottom line names the configuration
each command put on or took off.
`liv config use NAME` puts one on without keeping your settings aside.

In the sidebar they are in the **look** section: *each picture* chooses the mix, the saved
ones in turn or the same look; *saved* opens them in a list to search (made for hundreds,
like the pictures'): `Enter` puts one on now, `Space` puts it in or out of the turns,
`ctrl+k` keeps it, `ctrl+r` renames it, `Del` deletes it (after `y`). *keep this one* is
`liv config keep`, *save as* asks for a name. They are kept in
`~/.config/logo-wall-presets.json`.

## Test mode

To try pictures or effects on the real desktop without touching the slideshow, put
them in a folder, `~/Pictures/wall-NAME-test` (the folder used last is used again; at
first, the first such folder that has something in it), and:

```sh
liv test on [FOLDER]     # the timer stops, the desktop shows the first picture
liv test next            # or prev, or: liv test set 3, liv test set 250
liv test off             # exactly what was there before, the timer goes on
```

A test folder can also hold **live samples**: small `.json` files naming a picture and
the living wallpaper settings to show it with, for example
`{"picture": "LookSignalis", "settings": {"Drift": true, "DriftAmount": 0.12}}`. A
sample turns off every effect it does not name, so it shows only its own; test mode
off puts your own settings back. `liv test folder FOLDER` (or *folder* in the
sidebar, when there are several `~/Pictures/wall-*-test` folders) chooses the folder.
For instance a `~/Pictures/wall-effects-test` with one sample per effect lets you see
each one on its own, step by step, then go back.

While it is on, the commands that change the desktop (`next`, `set`, `live`...) wait
until it is off. In the sidebar it is the **tests** section: *test mode* turns it on and
off, *test picture* (or `n` `p`) goes through the pictures.
