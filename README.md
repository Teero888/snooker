# Snooker scoreboard

A scoreboard for a screen on the wall of a snooker room, worked entirely with the mouse, in English and German. Written
in C3, with SDL3 for the window and OpenGL for the graphics.

## Build and run

Needs the C3 compiler (made with 0.8.6), a C compiler for the bundled stb_truetype, SDL3 and OpenGL 3.3 (or
OpenGL ES 3.0).

    c3c build                      # makes build/snooker
    ./build/snooker                # full screen
    ./build/snooker --windowed     # in a window
    c3c test                       # tests of the rules, the files, the statistics and the translation

The fonts are inside the program, so `build/snooker` can be copied anywhere on its own.

To start it with the computer, add it to the autostart of the desktop, for example in i3:

    exec --no-startup-id /path/to/snooker

## Use

The **main menu** is the first screen: continue the match, start a new one, players and statistics, language, full
screen, and closing the program. While playing, the **game menu** has conceding, restarting a stalemate and the way back
to the main menu; the match is kept.

1. **New match**: choose the two players (or guests, who get no statistics), who breaks off, 15, 10 or 6 reds, and the
   number of frames. "Open end", below 1 frame, plays on without a winner.
2. **The table** is shown with every ball on its spot, as a guide for setting it up. Click *Break off* to begin.
3. **Scoring**: click each ball that is potted. Only balls that may be potted are lit. The turn ends with *Missed* after
   an attempt to pot, or with *Safety*. If a stroke pots more than one red, click *+1 red* for each further one.
4. **Foul**: choose the points and any reds that were pocketed, then click what happens next. Only what the rules allow
   can be clicked.
5. **Undo** takes back one entry after another, back to the start of the match, and says which one is next. *Redo* appears
   at the top of the screen.

The language is that of the system at first (German for `de_...`, otherwise English).

Green is always the player at the table, the winner or the chosen option; the light button is the usual next step. The
marks under a name are the frames needed to win the match.

### Keys

Everything works with the mouse alone. With a keyboard connected, the buttons also have keys: rest the mouse on one for a
second to see its key.

| | |
|---|---|
| Anywhere | `Enter` the light button, `Esc` back or menu, `F11` full screen |
| Main menu | `N` new match, `C` last result, `P` players, `L` language, `Q` quit |
| New match | `1` `2` choose a player, `←` `→` who breaks off, `D` draw lots, `R` reds, `−` `+` frames |
| Choosing a player | `1`–`9` the first ones, `N` new player, `G` guest, `←` `→` pages |
| Playing | `1`–`7` pot a ball, `+` one more red, `Enter` missed, `S` safety, `F` foul, `C` claim, `Z` undo, `Y` redo |
| Foul | `Tab` by whom, `4`–`7` points, `−` `+` reds, then `Enter` opponent, `F` free ball, `A` again, `M` miss, `B` balls back, `L` frame lost |
| Game menu | `C` concede, `R` restart, `M` main menu |
| Conceding, lots | `1` `2` the player, `D` draw again |
| Players | `↑` `↓` select, `N` new, `R` rename, `D` delete |

## Data

Everything is in `~/.config/snooker/` (or `$XDG_CONFIG_HOME/snooker/`), saved after every click:

- `players.csv`: a row per player, with the day the profile was made and former names. A deleted player is only marked;
  the matches stay, and a new player with the same name gets them back.
- `matches/2026-12-17_19-04-31_Ann_Ben.csv`: a file per match, finished or not, named after its start and the players.
- `settings.txt`: the language.

A match file has three parts with an empty line between them:

1. The match: date, time, duration, players, reds, best of, frames won, highest break of each player, winner.
2. A row per frame: start, duration, winner, points of both players, what decided it.
3. A row per turn: start, duration, player, balls potted in order, break, seconds for every stroke, how the turn ended;
   for a foul its points, the reds that went down and how it went on; and the score after it.

```
frame,turn,date,time,duration,player,balls,break,seconds per stroke,ended by,penalty,reds down,then,Ann,Ben
1,1,2026-12-17,19:05:10,0:00:39,Ben,,0,39,foul,5,,free ball,5,0
1,2,2026-12-17,19:05:49,0:02:00,Ann,red green red+red black,13,30 14 36 21 19,missed,,,,18,0
```

`red+red` are two reds in one stroke, `free-green` is green as a free ball, and `penalty-4` are points for a foul of the
player who was not at the table. Times are those of the clicks. Durations leave out pauses of more than half an hour.

The statistics are worked out from the turns of all these files whenever they are shown, so nothing can get out of step.
Files can be copied, deleted or corrected by hand while the program is closed. Only the settings of the match and the
turns are read, the rest is for people. The latest match is the one that can be continued; a file with a mistake in it is
never written over.

## Rules

Follows the [WPBSA rulebook 2024-25](https://www.wpbsa.com/wp-content/uploads/2198_WPBSA-Rulebook-2024-25.pdf). Among
the less obvious cases:

- A free ball scores as the ball on and is spotted again. Reds potted along with it count too.
- A foul costs at least 4, or the value of the ball on if that is higher.
- After a miss with the balls put back, the ball on is the same as before the stroke, and pocketed reds return.
- After two misses in a row the striker is warned, and a third can be entered as the loss of the frame. With six reds the
  fifth miss in a row lets the opponent place the white anywhere instead.
- Balls put back because one was touched before the stroke are a foul, but no miss.
- A frame can only be conceded once a player needs penalty points. From then on only an intentional miss is one.
- Lots have to be drawn before somebody can start on a re-spotted black.
- With only the black left, the first pot or foul ends the frame. At level scores the black is spotted again and lots
  are drawn. Being more than seven ahead lets the striker claim the frame; being more than seven behind loses it.

The German terms are those of the
[official translation](https://www.austriansnooker.at/wp-content/uploads/2026/02/Snooker-Regeln_deutsch_2024-08_v3.5.pdf)
by the federations of Austria, Germany and Switzerland.

What only the players can see is left to them: whether a miss is called, and whether a player is snookered.

The spots, lines and the D are drawn to scale. The balls are drawn half as large again so that they can be seen from
across the room.

## Layout of the source

| | |
|---|---|
| `src/rules.c3` | the rules, without any graphics |
| `src/match.c3` | the list of entries, undo |
| `src/store.c3` | players, match files, settings |
| `src/stats.c3` | the statistics of a player |
| `src/app/` | screens, buttons, colours (`theme.c3`), all texts in both languages (`text.c3`) |
| `src/gfx/` | window, mouse and keys, renderer, shaders, text |

Third-party parts: [stb_truetype](lib/stb/LICENSE), [OpenGL bindings for C3](lib/opengl.c3l/README.md) and the font
[Fira Sans](resources/fonts/FiraSans-OFL.txt) (SIL Open Font License).
