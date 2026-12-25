-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- Pac-Man's picture, drawn upright.
--
-- The board scans its screen 288 pixels across and 224 down, for a tube that
-- lies on its side. This core draws the same picture a quarter turn round,
-- one line of 224 pixels at a time, so the player sees it upright without a
-- frame store. With (bx, by) a pixel of the board's scan, from its top left,
-- the upright picture has it at x = 223 - by, y = bx.
--
-- i_draw starts a line: first its 224 tile pixels, then 16 pixels of each of
-- the 8 sprites, from sprite 7 to sprite 0, so sprite 0 is on top. Each pixel
-- takes 4 clocks, 1408 in all. The line goes into one of two line buffers as
-- 4-bit colour numbers while the display reads the other. Colour number 0 of
-- a sprite is transparent, as on the board, where the sprites' line buffer
-- holds colour numbers too.
--
-- The board can turn its picture half round for the second player of a
-- cocktail table. This core is always an upright cabinet and leaves that out.
--
-- The tile map, the graphics format and the sprite positions, with sprites 0
-- to 2 a pixel off the others, are as in MAME's pacman driver.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_video is
   port (
      i_clk        : in  std_logic;
      i_ce_pix     : in  std_logic;
      i_show       : in  std_logic;   -- 0 gives a black picture

      -- the raster (pacman_raster)
      i_draw       : in  std_logic;
      i_draw_y     : in  unsigned(8 downto 0);
      i_game       : in  std_logic;
      i_game_x     : in  unsigned(7 downto 0);
      i_game_y0    : in  std_logic;
      i_hsync      : in  std_logic;
      i_vsync      : in  std_logic;
      i_hblank     : in  std_logic;
      i_vblank     : in  std_logic;

      -- tile codes at 0 to 0x3FF, their colours at 0x400 to 0x7FF; the data
      -- comes a clock after the address
      o_vram_addr  : out std_logic_vector(10 downto 0);
      i_vram_data  : in  std_logic_vector(7 downto 0);

      -- the sprites' picture and colour bytes, and their positions, two bytes
      -- a sprite; the data comes at once
      o_spr_addr   : out std_logic_vector(3 downto 0);
      o_spr_free   : out std_logic;   -- 1 while nothing here reads them
      i_spr_attr   : in  std_logic_vector(7 downto 0);
      i_spr_pos    : in  std_logic_vector(7 downto 0);

      -- the ROMs, from the loader
      i_load_addr  : in  std_logic_vector(12 downto 0);
      i_load_data  : in  std_logic_vector(7 downto 0);
      i_gfx_we     : in  std_logic;   -- tiles, then sprites
      i_lut_we     : in  std_logic;   -- colour lookup PROM
      i_pal_we     : in  std_logic;   -- palette PROM

      -- the picture, changing with i_ce_pix
      o_r          : out std_logic_vector(7 downto 0) := (others => '0');
      o_g          : out std_logic_vector(7 downto 0) := (others => '0');
      o_b          : out std_logic_vector(7 downto 0) := (others => '0');
      o_hsync      : out std_logic := '0';
      o_vsync      : out std_logic := '0';
      o_hblank     : out std_logic := '1';
      o_vblank     : out std_logic := '1'
   );
end entity;

architecture rtl of pacman_video is

   -- drawing: the pixel, 0 to 223 of the tiles or 0 to 127 of the sprites,
   -- and the clock within it
   signal busy      : std_logic := '0';
   signal sprites   : std_logic := '0';
   signal count     : unsigned(7 downto 0) := (others => '0');
   signal step      : unsigned(1 downto 0) := (others => '0');
   signal y         : unsigned(8 downto 0) := (others => '0');

   -- the place in the tile map, or the sprite's bytes
   signal map_addr  : std_logic_vector(9 downto 0) := (others => '0');
   signal vram_col  : std_logic;
   signal spr_n     : unsigned(2 downto 0);
   signal spr_odd   : std_logic;
   signal spr_x     : std_logic_vector(7 downto 0) := (others => '0');
   signal spr_col   : unsigned(7 downto 0);
   signal spr_code  : std_logic_vector(5 downto 0) := (others => '0');
   signal colour    : std_logic_vector(4 downto 0) := (others => '0');
   signal px        : unsigned(3 downto 0) := (others => '0');   -- across the board's scan
   signal py        : unsigned(3 downto 0) := (others => '0');   -- down it
   signal dest      : unsigned(7 downto 0) := (others => '0');
   signal inside    : std_logic := '0';

   -- the graphics byte
   signal gfx_addr  : std_logic_vector(12 downto 0) := (others => '0');
   signal gfx_data  : std_logic_vector(7 downto 0);

   -- the pixel on its way into the line buffer
   signal lut_addr  : std_logic_vector(6 downto 0) := (others => '0');
   signal lut_at    : std_logic_vector(6 downto 0);
   signal lut_data  : std_logic_vector(3 downto 0);
   signal put_dest  : unsigned(7 downto 0) := (others => '0');
   signal put_spr   : std_logic := '0';
   signal put_on    : std_logic := '0';
   signal line_we   : std_logic := '0';
   signal line_put  : std_logic_vector(8 downto 0) := (others => '0');
   signal line_addr : std_logic_vector(8 downto 0);
   signal line_in   : std_logic_vector(3 downto 0) := (others => '0');

   -- display
   signal show_addr : std_logic_vector(8 downto 0);
   signal line_out  : std_logic_vector(3 downto 0);
   signal show_1    : std_logic := '0';
   signal colour_1  : std_logic_vector(3 downto 0) := (others => '0');
   signal sync_1    : std_logic_vector(3 downto 0) := "0011";
   signal pal_at    : std_logic_vector(3 downto 0);
   signal rgb       : std_logic_vector(7 downto 0);

   -- the levels of the palette PROM's resistors: 1000, 470 and 220 ohm for red
   -- and green, 470 and 220 ohm for blue
   function level3(bits : std_logic_vector(2 downto 0)) return std_logic_vector is
   begin
      case bits is
         when "000"  => return x"00";
         when "001"  => return x"21";
         when "010"  => return x"47";
         when "011"  => return x"68";
         when "100"  => return x"97";
         when "101"  => return x"B8";
         when "110"  => return x"DE";
         when others => return x"FF";
      end case;
   end function;

   function level2(bits : std_logic_vector(1 downto 0)) return std_logic_vector is
   begin
      case bits is
         when "00"   => return x"00";
         when "01"   => return x"51";
         when "10"   => return x"AE";
         when others => return x"FF";
      end case;
   end function;

begin

   ------------------------------------------------------------------
   -- drawing
   ------------------------------------------------------------------

   vram_col    <= '1' when step = 2 else '0';
   o_vram_addr <= vram_col & map_addr;

   -- Sprite 7 comes first. Step 0 reads its position across the board's scan.
   -- Step 1 reads its position down it and its picture, and step 2 its colour.
   spr_n      <= not count(6 downto 4);
   spr_odd    <= '1' when step = 0 or step = 2 else '0';
   o_spr_addr <= std_logic_vector(spr_n) & spr_odd;
   o_spr_free <= '1' when step = 3 or busy = '0' else '0';
   -- the column of the sprite that this line shows: 0 to 15 when it does
   spr_col    <= y(7 downto 0) + unsigned(spr_x) - 16;

   process (i_clk)
      variable bx   : unsigned(8 downto 0);
      variable by   : unsigned(7 downto 0);
      variable col  : unsigned(5 downto 0);
      variable row  : unsigned(4 downto 0);
      variable at   : unsigned(9 downto 0);
      variable bits : std_logic_vector(1 downto 0);
   begin
      if rising_edge(i_clk) then
         line_we <= '0';

         if i_draw = '1' then
            busy    <= '1';
            sprites <= '0';
            count   <= (others => '0');
            step    <= (others => '0');
            y       <= i_draw_y;
         elsif busy = '1' then
            step <= step + 1;
            if step = 3 then
               count <= count + 1;
               if sprites = '0' and count = 223 then
                  sprites <= '1';
                  count   <= (others => '0');
               elsif sprites = '1' and count = 128 then
                  -- one pixel more, for the last one to reach the line buffer
                  busy <= '0';
               end if;
            end if;
         end if;

         case to_integer(step) is
            when 0 =>
               -- the tile pixel's place on the board, and its tile
               by := 223 - count;
               bx := y;
               row := by(7 downto 3) + 2;
               col := bx(8 downto 3) - 2;
               if col(5) = '1' then
                  map_addr <= std_logic_vector(col(4 downto 0) & row);
               else
                  map_addr <= std_logic_vector(row & col(4 downto 0));
               end if;
               spr_x <= i_spr_pos;

               -- the pixel before this one: its two bits, and where it goes
               if px(1 downto 0) = 0 then
                  bits := gfx_data(7) & gfx_data(3);
               elsif px(1 downto 0) = 1 then
                  bits := gfx_data(6) & gfx_data(2);
               elsif px(1 downto 0) = 2 then
                  bits := gfx_data(5) & gfx_data(1);
               else
                  bits := gfx_data(4) & gfx_data(0);
               end if;
               lut_addr <= colour & bits;
               put_dest <= dest;
               put_on   <= inside and busy;

               if sprites = '0' then
                  px     <= '0' & bx(2 downto 0);
                  py     <= '0' & by(2 downto 0);
                  dest   <= count;
                  inside <= '1';
               end if;

            when 1 =>
               -- the sprite's row of this pixel, and where it goes. Its place
               -- can be past either edge of the picture.
               if sprites = '1' then
                  at := to_unsigned(254, 10) - unsigned(i_spr_pos) - count(3 downto 0);
                  if spr_n < 3 then
                     at := at - 1;
                  end if;
                  dest <= at(7 downto 0);
                  if at < 224 and spr_col(7 downto 4) = 0 and y >= 16 and y < 272
                     and count(7) = '0' then
                     inside <= '1';
                  else
                     inside <= '0';
                  end if;
                  px <= spr_col(3 downto 0) xor (3 downto 0 => i_spr_attr(0));
                  py <= count(3 downto 0) xor (3 downto 0 => i_spr_attr(1));
                  spr_code <= i_spr_attr(7 downto 2);
               end if;

            when 2 =>
               -- the line buffer: every tile pixel, and the sprite pixels
               -- that have a colour. Its write is in step 3.
               line_we   <= put_on and (not put_spr or lut_data(3) or lut_data(2)
                                        or lut_data(1) or lut_data(0));
               line_put  <= y(0) & std_logic_vector(put_dest);
               line_in   <= lut_data;

               -- both formats have the pixels of a row in bytes 8 apart, four
               -- to a byte, and start with the second byte
               if sprites = '1' then
                  gfx_addr <= '1' & spr_code & py(3) &
                              std_logic_vector(px(3 downto 2) + 1) &
                              std_logic_vector(py(2 downto 0));
                  colour   <= i_spr_attr(4 downto 0);
               else
                  gfx_addr <= '0' & i_vram_data & not px(2) & std_logic_vector(py(2 downto 0));
               end if;

            when others =>
               if sprites = '0' then
                  colour <= i_vram_data(4 downto 0);
               end if;
               put_spr <= sprites;
         end case;
      end if;
   end process;

   gfx : entity work.pacman_ram
   generic map (ADDR_BITS => 13)
   port map (
      i_clk    => i_clk,
      i_we     => i_gfx_we,
      i_addr_a => i_load_addr,
      i_data_a => i_load_data,
      o_data_a => open,
      i_addr_b => gfx_addr,
      o_data_b => gfx_data
   );

   lut_at <= i_load_addr(6 downto 0) when i_lut_we = '1' else lut_addr;

   -- the board has the lookup PROM's highest address line tied low
   lut : entity work.pacman_table
   generic map (ADDR_BITS => 7, DATA_BITS => 4)
   port map (
      i_clk   => i_clk,
      i_we    => i_lut_we,
      i_addr  => lut_at,
      i_data  => i_load_data(3 downto 0),
      o_data  => lut_data
   );

   -- The raster starts a line in a clock without i_ce_pix, so step 3 has none
   -- either: the display reads this memory in the clocks with i_ce_pix.
   line_addr <= line_put when line_we = '1' else show_addr;

   lines : entity work.pacman_table
   generic map (ADDR_BITS => 9, DATA_BITS => 4)
   port map (
      i_clk   => i_clk,
      i_we    => line_we,
      i_addr  => line_addr,
      i_data  => line_in,
      o_data  => line_out
   );

   ------------------------------------------------------------------
   -- display: line buffer, palette, colour levels
   ------------------------------------------------------------------

   show_addr <= i_game_y0 & std_logic_vector(i_game_x);

   pal_at <= i_load_addr(3 downto 0) when i_pal_we = '1' else colour_1;

   palette : entity work.pacman_table
   generic map (ADDR_BITS => 4, DATA_BITS => 8)
   port map (
      i_clk   => i_clk,
      i_we    => i_pal_we,
      i_addr  => pal_at,
      i_data  => i_load_data,
      o_data  => rgb
   );

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_ce_pix = '1' then
            show_1   <= i_game and i_show;
            colour_1 <= line_out;
            sync_1   <= i_hsync & i_vsync & i_hblank & i_vblank;

            if show_1 = '1' then
               o_r <= level3(rgb(2 downto 0));
               o_g <= level3(rgb(5 downto 3));
               o_b <= level2(rgb(7 downto 6));
            else
               o_r <= (others => '0');
               o_g <= (others => '0');
               o_b <= (others => '0');
            end if;
            o_hsync  <= sync_1(3);
            o_vsync  <= sync_1(2);
            o_hblank <= sync_1(1);
            o_vblank <= sync_1(0);
         end if;
      end if;
   end process;

end architecture;
