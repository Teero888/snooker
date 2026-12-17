# Snooker scoreboard

A scoreboard for a screen on the wall of a snooker room, worked entirely with the mouse. Written in C3, with SDL3 for
the window and OpenGL for the graphics.

## Build and run

Needs the C3 compiler (made with 0.8.6), a C compiler for the bundled stb_truetype, SDL3 and OpenGL 3.3 (or
OpenGL ES 3.0).

    c3c build                      # makes build/snooker
    ./build/snooker                # full screen
    ./build/snooker --windowed     # in a window
    c3c test                       # tests of the rules and the saved match

The fonts are inside the program, so `build/snooker` can be copied anywhere on its own.

To start it with the computer, add it to the autostart of the desktop, for example in i3:

    exec --no-startup-id /path/to/snooker

## Use

1. **New match**: click a name to change it (there is a keyboard on the screen, and names are remembered), choose who
   breaks off, 15, 10 or 6 reds, and the number of frames. "Open end", below 1 frame, plays on without a winner.
2. **The table** is shown with every ball on its spot, as a guide for setting it up. Click *Break off* to begin.
3. **Scoring**: click each ball that is potted. Only balls that may be potted are lit. *End of turn* is for a miss or a
   safety. If a stroke pots more than one red, click *+1 red* for each further one.
4. **Foul**: choose the points and any reds that were pocketed, then click what happens next: the opponent plays, has a
   free ball, or the offender plays again, from where the balls lie or with the balls put back (a miss).
5. **Undo** takes back one entry after another, back to the start of the match. *Redo* appears beside it.

*Menu* has conceding, restarting a stalemate, a new match, full screen and closing the program.

Every entry is saved at once in `~/.local/share/snooker/match.txt`, so the match goes on after a restart or a power cut.

## Rules

Follows the [WPBSA rulebook 2024-25](https://www.wpbsa.com/wp-content/uploads/2198_WPBSA-Rulebook-2024-25.pdf). Among
the less obvious cases:

- A free ball scores as the ball on and is spotted again. Reds potted along with it count too.
- A foul costs at least 4, or the value of the ball on if that is higher.
- After a miss with the balls put back, the ball on is the same as before the stroke, and pocketed reds return.
- After two misses in a row the striker is warned, and a third can be entered as the loss of the frame.
- With only the black left, the first pot or foul ends the frame. At level scores the black is spotted again and lots
  are drawn. Being more than seven ahead lets the striker claim the frame; being more than seven behind loses it.

What only the players can see is left to them: whether a miss is called, and whether a player is snookered.

The spots, lines and the D are drawn to scale. The balls are drawn half as large again so that they can be seen from
across the room.

## Layout of the source

| | |
|---|---|
| `src/rules.c3` | the rules, without any graphics |
| `src/match.c3` | the list of entries, undo, the saved match |
| `src/app/` | screens, dialogs, buttons |
| `src/gfx/` | window, renderer, shaders, text |

Third-party parts: [stb_truetype](lib/stb/LICENSE), [OpenGL bindings for C3](lib/opengl.c3l/README.md) and the font
[Barlow](resources/fonts/Barlow-OFL.txt) (SIL Open Font License).
