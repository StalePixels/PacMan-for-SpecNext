-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The timing of the upright picture, and nothing of the game.
--
-- A frame is 525 lines of 825 pixels, with a pixel every second clock. The
-- visible part is 720 x 288, with the game's 224 x 288 pixels in the middle
-- and black at both sides. core/core.ini has the same numbers for the shell.
--
-- The game is drawn a line ahead: o_draw starts line o_draw_y, and that line
-- shows during the next line of the raster. o_vblank_start is the end of the
-- game's picture.
--
-- The syncs put the game in the middle of a VGA monitor's 640 x 480 picture,
-- as far as the horizontal blanking allows.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_raster is
   port (
      i_clk          : in  std_logic;
      o_ce_pix       : out std_logic;

      -- one clock at the start of a raster line
      o_draw         : out std_logic := '0';
      o_draw_y       : out unsigned(8 downto 0) := (others => '0');
      o_vblank_start : out std_logic := '0';

      -- the pixel that shows, changing with o_ce_pix
      o_game         : out std_logic;               -- inside the game's picture
      o_game_x       : out unsigned(7 downto 0);    -- 0 to 223
      o_game_y0      : out std_logic;               -- bit 0 of its line
      o_hsync        : out std_logic;
      o_vsync        : out std_logic;
      o_hblank       : out std_logic;
      o_vblank       : out std_logic
   );
end entity;

architecture rtl of pacman_raster is

   constant H_TOTAL   : natural := 825;
   constant H_VISIBLE : natural := 720;
   constant H_SYNC    : natural := 724;
   constant H_SYNC_TO : natural := 785;
   constant V_TOTAL   : natural := 525;
   constant V_VISIBLE : natural := 288;
   constant V_SYNC    : natural := 394;
   constant V_SYNC_TO : natural := 396;
   constant GAME_W    : natural := 224;
   constant GAME_X    : natural := (H_VISIBLE - GAME_W) / 2;

   signal ce : std_logic := '0';
   signal h  : natural range 0 to H_TOTAL - 1 := 0;
   signal v  : natural range 0 to V_TOTAL - 1 := V_VISIBLE;

begin

   o_ce_pix <= ce;

   process (i_clk)
      variable next_v : natural range 0 to V_TOTAL - 1;
   begin
      if rising_edge(i_clk) then
         ce             <= not ce;
         o_draw         <= '0';
         o_vblank_start <= '0';
         if ce = '1' then
            if h /= H_TOTAL - 1 then
               h <= h + 1;
            else
               h <= 0;
               if v = V_TOTAL - 1 then
                  v <= 0;
               else
                  v <= v + 1;
               end if;
            end if;
            if h = 0 then
               if v = V_TOTAL - 1 then
                  next_v := 0;
               else
                  next_v := v + 1;
               end if;
               if next_v < V_VISIBLE then
                  o_draw   <= '1';
                  o_draw_y <= to_unsigned(next_v, 9);
               end if;
               if v = V_VISIBLE then
                  o_vblank_start <= '1';
               end if;
            end if;
         end if;
      end if;
   end process;

   o_game    <= '1' when h >= GAME_X and h < GAME_X + GAME_W and v < V_VISIBLE else '0';
   o_game_x  <= to_unsigned((h + 1024 - GAME_X) mod 256, 8);
   o_game_y0 <= '1' when v mod 2 = 1 else '0';
   o_hsync   <= '1' when h >= H_SYNC and h < H_SYNC_TO else '0';
   o_vsync   <= '1' when v >= V_SYNC and v < V_SYNC_TO else '0';
   o_hblank  <= '1' when h >= H_VISIBLE else '0';
   o_vblank  <= '1' when v >= V_VISIBLE else '0';

end architecture;
