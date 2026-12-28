# Pac-Man for SpecNext

A Pac-Man arcade core for the ZX Spectrum Next. One source tree builds it for all three boards.

| Board | FPGA | Toolchain | Bitstream |
|---|---|---|---|
| KS1 (Issue 2) | `xc6slx16` | Xilinx ISE 14.7 | `core.bit` |
| KS2 (Issue 4) | `xc7a15tcsg324-1` | Vivado 2022.2 | `core2.bit` |
| KS3 (Issue 5) | `xc7a35tcsg324-2` | Vivado 2022.2 | `core3.bit` |

The core is the Pac-Man board: a Z80 at 3.072 MHz, the tile map and eight sprites, the three-voice Namco sound and the DIP switches. It runs at the game's own 60.6 Hz.

**[The core's page](https://www.stalepixels.com/fpga/pacman/)** has the controls and how to set it up. On a Next with [SPUN](https://spun.nextbestnetwork.com/catalogue/viqcl7):

```
.spun get viqcl7
```

There are no games in the core. You make a game file from your own ROMs, with the [NCR Maker](https://www.stalepixels.com/fpga/ncrmaker/) in your browser, and the core loads it when it starts. The core has templates for two games:

- Pac-Man, the Midway release
- Pac-Miner, Jim Bagley's Manic Miner for the Pac-Man board

The core runs on the shell of the StalePixels FPGA Framework, which gives it VGA, HDMI with sound, the pads, the keyboards and the menu.

## Picture

The cabinet's monitor lies on its side. The core draws the game upright, 224 pixels wide and 288 high, for a normal landscape monitor. The picture is in the middle of the screen with black around it, one screen pixel for each game pixel.

On HDMI it is in a 720 x 480 picture at 60.6 Hz. That mode's pixels are a little narrower than Pac-Man's, so the game is 8% narrower than on the cabinet.

On VGA its line rate is 31.8 kHz, which any VGA monitor takes. A 15 kHz monitor or television cannot show this core.

## Install

1. Make the folder `/machines/pacman/` on the Next's SD card.
2. Copy the contents of `core/build/out/` into it: `core.bit`, `core2.bit` and `core3.bit`, `core.cfg`, `shell.cfg` and `NOTICES.TXT`.
3. Make the game files and copy them into the same folder.
4. Start the core from the Next's core menu. It loads `PACMAN.NCR`, which the line `game=` in `core.cfg` names. Edit that line to start with another file.
5. To play Pac-Miner, or any other game file, press DRIVE for the menu, and choose Games.

If the menu shows `CRC error` for a game file, run `.defrag` on that file.

## Make the game files

Use the [NCR Maker](https://www.stalepixels.com/fpga/ncrmaker/): choose Pac-Man, then the game, open your ROM files or a zip of them, and save `PACMAN.NCR` or `PACMINER.NCR`. It runs in your browser, uploads nothing, and checks each ROM. The [file format](https://www.stalepixels.com/fpga/ncr/) is documented too.

The framework's own tool makes the same files. `games/` has a template for each game. It lists the ROM files with their sizes and CRC-32s.

1. Copy the template into a folder with your ROM files.
2. From the top of the repository, run the framework's tool on it:

```
python3 framework/tools/shelltool.py ncr <folder>/pacman.ini PACMAN.NCR
python3 framework/tools/shelltool.py ncr <folder>/pacminer.ini PACMINER.NCR
```

Both games have ROM files with the same names, so give each a folder of its own. The tool does not check the CRC-32s.

Neither game needs `82s126.3m`: it is a timing PROM, and the core does its own timing.

## Controls

| | Left pad | Keyboard |
|---|---|---|
| Move | directions | arrow keys |
| Insert a coin | A on either pad | `5` |
| 1 player start | Start | `1` |
| 2 players start | Start on the right pad | `2` |
| Jump, in Pac-Miner | B or C on either pad | Space |
| Music on or off, in Pac-Miner | up on the right pad | `R` |
| Effects on or off, in Pac-Miner | down on the right pad | `F` |

A joystick with one button moves and jumps. Use the keyboard for coins and start.

Both keyboards work, the Next's own and PS/2. In a two-player game the players take turns with the left pad or the arrow keys, as on an upright cabinet.

The right pad and the keys `R`, `F`, `D` and `G` are the second player's joystick: up, down, left and right. Pac-Miner uses it for the switches in the table, and its right for jumping.

- DRIVE opens and closes the menu, with Games, DIP switches, Reset core and Exit to Next.
- A short press of RESET restarts the game. Hold RESET for a second and release it to go back to the Next.

## DIP switches

Pac-Man has these in the menu. A changed setting restarts the game.

| Switch | Choices |
|---|---|
| Coins | Free play; 1 coin a game; 1 coin for 2 games; 2 coins a game |
| Lives | 1, 2, 3, 5 |
| Bonus life | 10000, 15000 or 20000 points, or none |
| Difficulty | Hard, Normal |
| Ghost names | Alternate, Normal. In this release of Pac-Man the alternate names are placeholders, such as AAAAAAAA |
| Service | The board's test screen |
| Rack test | Goes to the next maze |

### Switches that do nothing, by design

| Switch | Game | Why |
|---|---|---|
| Cabinet, upright or cocktail table | Pac-Man | The core is always an upright cabinet. A cocktail table turns the picture upside down for player 2, who sits on the other side, and a landscape monitor on a desk has one side. The switch is not in the menu. |
| Freeze, number 8 on the board | Pac-Man | It stops the picture for a repair. The core leaves it out, and it is not in the menu. |
| All of them | Pac-Miner | The program never reads them. A game is always one coin and starts with five lives. Its menu has no DIP switches. |

## Build

Get the source with its submodules:

```
git clone --recurse-submodules https://github.com/StalePixels/PacMan-for-SpecNext.git
```

Run these from the top of the repository, the ones for a board with its vendor tool's environment loaded:

```
python3 framework/tools/shelltool.py prepare core
python3 tools/notices.py
xtclsh framework/shell/boards/issue2/build.tcl core
vivado -mode batch -source framework/shell/boards/issue4/build.tcl -tclargs core
vivado -mode batch -source framework/shell/boards/issue5/build.tcl -tclargs core
```

`core/build/out/` then has everything for the SD card but the game files. A build that misses timing ends with an error.

The tools give warnings for these and they stay:

- inputs of `core_top` that the shell gives every core and this one does not read: `keyb_col`, `nmi_press`, `settings` and the upper joystick bits
- in the T80: the flag inputs of `T80_MCode` that it does not read, the bus signals that this core does not use (address line 15, `RD_n` and `RFSH_n`), and the second output of the register RAM in ISE
- in the shell's HDMI line buffer: the counters for a picture that it repeats or stretches

The framework's README has the shell's own.

### Simulation

`sim/run.py` runs `core_top` with a game file and writes frames as PNG and the sound as WAV. It needs GHDL and Verilator. The OSS CAD Suite has both.

```
sim/run.py PACMAN.NCR out 760 420:key2e=1 428:key2e=0 450:key16=1 458:key16=0 shot:400 shot:759
```

That puts in a coin at frame 420, starts a game at frame 450 and writes two frames. `sim/tb.cpp` lists the options.

## Source

| Folder | Contents |
|---|---|
| `core/` | `core.ini`, the build description with the video timing and the source list |
| `rtl/` | The core. `core_top.vhd` is its top, and `pacman_board.vhd` the arcade board with its memory map |
| `games/` | The templates for the game files |
| `sim/` | The simulation |
| `third_party/Arcade-Pacman_MiSTer/` | Submodule with the T80, the Z80, never edited here |
| `art/` | The core's picture in the Next's core menu, and the script that draws it (it needs Pillow) |
| `spun/` | The script that makes the package for SPUN, the Next's package manager, and its README |
| `tools/` | The script that adds the Z80's notice to `NOTICES.TXT` |
| `framework/` | Submodule with the shell, never edited here |

`pacman_raster.vhd` has the timing of the picture, and `pacman_video.vhd` draws the game one upright line at a time. There is no frame store. The core uses no SRAM.

`pacman_loader.vhd` says how a game file is laid out. It starts a game only when the whole file came in order, so the core stays black after a file that is broken or for another core.

## Licence

MPL-2.0, as the shell. See `LICENSE`.

The T80, the Z80 of this core, is by Daniel Wallner, with fixes by MikeJ. It comes from `rtl/cpu/` of [Arcade-Pacman_MiSTer](https://github.com/MiSTer-devel/Arcade-Pacman_MiSTer), a submodule in `third_party/Arcade-Pacman_MiSTer/`. The core compiles no other file of that repository. Each T80 file has the licence at its top: BSD 3-clause, in the wording of the OpenCores T80 project. A release of a bitstream carries the notice too, and `tools/notices.py` adds it to `NOTICES.TXT`.

The hardware facts come from MAME's `pacman` driver, by Nicola Salmoria and others. No code from it is here.
