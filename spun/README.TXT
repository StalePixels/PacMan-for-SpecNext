PAC-MAN FOR THE ZX SPECTRUM NEXT

The Pac-Man arcade board, for KS1, KS2 and KS3. It plays Pac-Man, and Pac-Miner, Jim Bagley's Manic Miner for the same board. There is no game in it. You make a game file from your own ROMs.

1. MAKE THE GAME FILE

On a computer, open www.stalepixels.com/fpga/ncrmaker and choose Pac-Man, then the game. Open your ROMs and save the game file. For Pac-Man they are MAME's "pacman" set, and the file is PACMAN.NCR. For Pac-Miner it is PACMINER.NCR. Copy the files to /machines/pacman on the SD card.

2. START THE CORE

SPUN puts the core in /machines/pacman. Hold C during a hard reset. Choose a free slot, press SPACE, choose Pac-Man and press ENTER. Then press ENTER on the slot to start it.

Pac-Man loads by itself. To play Pac-Miner, press DRIVE and choose Games.

If the menu shows CRC error, run .defrag on the game file.

3. CONTROLS

Left pad, or the arrow keys: move
A on either pad, or 5: coin
Start, or 1: 1 player start
Start on the right pad, or 2: 2 players start

Pac-Miner has more:
B or C, or SPACE: jump
Up on the right pad, or R: music on or off
Down on the right pad, or F: effects on or off

DRIVE opens the menu, and DRIVE again closes it. Games loads a game file. DIP switches has the coins, lives, bonus life and difficulty of Pac-Man. A changed setting restarts the game. Pac-Miner has none.
RESET: a short press restarts the game. Hold it for a second and release it to go back to the Next.

A 15 kHz monitor or television cannot show this core.

MORE

www.stalepixels.com/fpga/pacman

SOURCE AND LICENCES

https://github.com/StalePixels/PacMan-for-SpecNext

The core is MPL version 2.0. NOTICES.TXT in /machines/pacman names everyone.
