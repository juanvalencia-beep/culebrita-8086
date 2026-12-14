# Culebrita 8086

A snake game (QBasic Nibbles variant) written in 8086 assembly for the Computer Architecture final exam (Yachay Tech, 2026-2).
It runs in CGA mode 04h (320x200, 4 colors) and uses the PC speaker for sound. The structure follows the techniques of the "8086 Assembly - Pong" tutorial series by Programming Dimension: pixel drawing with BIOS, a clock-driven game loop, keyboard polling, text output, a main menu and a game over screen.

## Requirements

- [DOSBox 0.74-3](https://www.dosbox.com/download.php?main=1)
- MASM 5.x (`MASM.EXE`) and `LINK.EXE`, the same tools used in the tutorial series

## How to assemble and run

1. Put `CULEBRA.ASM`, `MASM.EXE` and `LINK.EXE` in the same folder, for example `C:\8086`.
2. Open DOSBox and type:

```
mount c c:\8086
c:
masm culebra;
link culebra;
culebra
```

The default DOSBox settings work (`cycles=auto`). Sound comes through DOSBox's PC speaker emulation, which is enabled by default.

## Controls

| Key | Action |
|-----|--------|
| Arrows or W A S D | Move |
| P | Pause / resume |
| ESC | Back to the menu |
| S | Start (menu) |
| R | Retry (game over screen) |
| E | Exit (menu) / back to menu (game over screen) |

## Modifications from Pong

Pong's paddle and ball become a snake that moves continuously on a grid. Collision detection is still the core of the game, but now it is against walls, obstacles, food and the snake's own body.

Required by the assignment:
- The snake grows when it eats food.
- Four-direction control. Pressing the opposite direction is ignored, so you can't turn back into your own neck.
- Game over when the snake hits a wall or its own body.
- Score display on the top row.
- Speed increase: the game gets faster with every level.
- Title screen and game over screen showing the final score.
- Six different PC speaker sounds: intro tune, eat, golden food, level up, crash and menu click.

Extra features:
- **Intro screen**: the YACHAY TECH logo is drawn row by row from a bitmap table, followed by a short tune played from a table of notes.
- **Background logo**: the same bitmap is drawn behind the playfield as a faint dotted pattern. When the snake's tail passes over it, the dots are painted back.
- **Golden food**: appears after every 3 normal foods, blinks (faster when it is about to disappear), vanishes after 40 steps, and gives +5 points and 3 extra segments.
- **Levels**: every 5 foods the player moves to the next level. A "LEVEL nn" screen plays a short jingle, the CGA palette switches between cyan/magenta/white and green/red/yellow, and the snake goes back to the start position (the score is kept).
- **Obstacles**: levels 2 to 5 each have a different layout of blocks that are deadly to touch. After level 5 the layout and speed stay the same.
- Pause, best score of the session, "NEW RECORD!" message and retry without going back to the menu.

## How it works (short version)

- The screen is a 40x25 grid of 8x8 pixel cells, which matches the 8x8 text characters. Row 0 holds the score and level, and the walls surround the playable area.
- `DRAW_CELL` paints one cell pixel by pixel with `INT 10h, AH=0Ch`. Everything on the board is drawn through it.
- The snake is stored in two arrays, `SNAKE_X` and `SNAKE_Y`, with index 0 as the head. On each step the body is shifted one position, the new head is drawn and the old tail is erased. Only the cells that change are redrawn, so the screen doesn't flicker.
- Collisions are coordinate comparisons: the next head position is checked against the playable area limits, the obstacle rectangles of the level and every body segment.
- Timing uses `INT 21h, AH=2Ch`, as in the tutorial. A frame runs every time the clock ticks (about 18 times per second), and the snake moves every `SPEED` frames.
- The logo is a bitmap table with one bit per cell (5 bytes per row). To know if a cell belongs to it, the code reads byte `y*5 + x/8` and checks bit `x mod 8`.
- Food positions come from a linear congruential random generator seeded with the clock. A position is tried again if it lands on the snake, an obstacle or the other food.
- Sound programs PIT channel 2 (ports 43h and 42h) with the divisor `1193180 / frequency` and turns the speaker on through port 61h.
