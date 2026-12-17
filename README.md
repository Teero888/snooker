# Snooker

A snooker scoreboard. For Linux, in English and German.

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/table.png" alt="The table with every ball on its spot" width="100%" />
      <br />
      <sub>Setting up a frame</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/score.png" alt="The score, the break and the balls that are on" width="100%" />
      <br />
      <sub>Keeping score</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/foul.png" alt="Choosing the points of a foul and how it goes on" width="100%" />
      <br />
      <sub>Foul</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/players.png" alt="The statistics of a player" width="100%" />
      <br />
      <sub>Players and statistics</sub>
    </td>
  </tr>
</table>

- Follows the [official rules](https://www.wpbsa.com/wp-content/uploads/2198_WPBSA-Rulebook-2024-25.pdf).
- History is saved, each match is a readable `.csv` file in `~/.config/snooker/matches/`.

## Licence

[AGPL-3.0-only](LICENSE). Bundled libraries and fonts keep their own licences.

## Build

You need the [C3](https://c3-lang.org/) compiler (0.8.6), a C compiler, SDL3 and OpenGL 3.3 or OpenGL ES 3.0.

```sh
c3c build
./build/snooker              # full screen
./build/snooker --windowed   # in a window
```
