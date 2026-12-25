-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The Pac-Man board: the Z80 at 3.072 MHz, its memory map, the interrupt,
-- the watchdog, and the video and sound parts.
--
--   0000 to 3FFF  program ROM
--   4000 to 43FF  tile codes, 4400 to 47FF tile colours
--   4800 to 4BFF  nothing: reads as BF, as in MAME's pacman driver
--   4C00 to 4FFF  RAM; 4FF0 to 4FFF has the sprites' pictures and colours
--   5000, 5001    write: interrupt on and sound on, one bit each. The board's
--                 flip, lamps, coin lock and coin counter at 5003 to 5007 are
--                 not in this core.
--   5040 to 505F  write: sound registers
--   5060 to 506F  write: sprite positions
--   50C0          write: the watchdog
--   5000, 5040, 5080, 50C0  read: IN0, IN1, the DIP switches, nothing
--   port 0        write: the interrupt vector
--
-- The CPU's address line 15 goes nowhere, and line 13 counts below 4000 only.
--
-- The end of the picture raises the interrupt, which stays until the program
-- turns it off at 5000. Sixteen pictures without a write to the watchdog
-- reset the board.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_board is
   generic (
      -- the CPU has CPU_NUM of its clocks in CPU_DEN of i_clk
      CPU_NUM       : positive;
      CPU_DEN       : positive;
      SAMPLE_CLOCKS : positive
   );
   port (
      i_clk       : in  std_logic;
      i_reset     : in  std_logic;
      i_show      : in  std_logic;

      i_in0       : in  std_logic_vector(7 downto 0);
      i_in1       : in  std_logic_vector(7 downto 0);
      i_dip       : in  std_logic_vector(7 downto 0);

      i_load_addr : in  std_logic_vector(13 downto 0);
      i_load_data : in  std_logic_vector(7 downto 0);
      i_prog_we   : in  std_logic;
      i_gfx_we    : in  std_logic;
      i_lut_we    : in  std_logic;
      i_wave_we   : in  std_logic;
      i_pal_we    : in  std_logic;

      o_ce_pix    : out std_logic;
      o_r         : out std_logic_vector(7 downto 0);
      o_g         : out std_logic_vector(7 downto 0);
      o_b         : out std_logic_vector(7 downto 0);
      o_hsync     : out std_logic;
      o_vsync     : out std_logic;
      o_hblank    : out std_logic;
      o_vblank    : out std_logic;

      o_audio     : out std_logic_vector(15 downto 0)
   );
end entity;

architecture rtl of pacman_board is

   signal ce_acc       : natural range 0 to CPU_DEN - 1 := 0;
   signal ce_cpu       : std_logic := '0';

   signal watchdog     : unsigned(3 downto 0) := (others => '0');
   signal bite         : std_logic := '0';
   signal reset        : std_logic := '1';
   signal reset_n      : std_logic := '0';

   -- the CPU's bus
   signal m1_n         : std_logic;
   signal mreq_n       : std_logic;
   signal iorq_n       : std_logic;
   signal wr_n         : std_logic;
   signal cpu_a        : std_logic_vector(15 downto 0);
   signal cpu_do       : std_logic_vector(7 downto 0);
   signal a            : std_logic_vector(14 downto 0) := (others => '0');
   signal di           : std_logic_vector(7 downto 0) := (others => '0');
   signal at_mem       : std_logic_vector(3 downto 0) := (others => '0');   -- a 14, 12, 11, 10
   signal at_io        : std_logic_vector(1 downto 0) := (others => '0');   -- a 7, 6
   signal do           : std_logic_vector(7 downto 0) := (others => '0');
   signal int_n        : std_logic := '1';

   signal mem_wr       : std_logic := '0';
   signal io_wr        : std_logic := '0';
   signal vram_we      : std_logic;
   signal ram_we       : std_logic;
   signal attr_we      : std_logic;
   signal pos_we       : std_logic;
   signal sound_we     : std_logic;

   signal prog_addr    : std_logic_vector(13 downto 0);
   signal prog_q       : std_logic_vector(7 downto 0);
   signal vram_q       : std_logic_vector(7 downto 0);
   signal ram_q        : std_logic_vector(7 downto 0);
   signal vector       : std_logic_vector(7 downto 0) := (others => '0');

   -- 5000 and 5001
   signal irq_on       : std_logic := '0';
   signal sound_on     : std_logic := '0';

   signal ce_pix       : std_logic;
   signal draw         : std_logic;
   signal draw_y       : unsigned(8 downto 0);
   signal vblank_start : std_logic;
   signal game         : std_logic;
   signal game_x       : unsigned(7 downto 0);
   signal game_y0      : std_logic;
   signal hsync        : std_logic;
   signal vsync        : std_logic;
   signal hblank       : std_logic;
   signal vblank       : std_logic;

   signal map_addr     : std_logic_vector(10 downto 0);
   signal map_q        : std_logic_vector(7 downto 0);
   signal spr_addr     : std_logic_vector(3 downto 0);
   signal spr_free     : std_logic;
   signal attr_at      : std_logic_vector(3 downto 0);
   signal pos_at       : std_logic_vector(3 downto 0);
   signal spr_attr     : std_logic_vector(7 downto 0);
   signal spr_pos      : std_logic_vector(7 downto 0);

begin

   ------------------------------------------------------------------
   -- clock, reset and watchdog
   ------------------------------------------------------------------

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if ce_acc >= CPU_DEN - CPU_NUM then
            ce_acc <= ce_acc - (CPU_DEN - CPU_NUM);
            ce_cpu <= '1';
         else
            ce_acc <= ce_acc + CPU_NUM;
            ce_cpu <= '0';
         end if;
      end if;
   end process;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         bite <= '0';
         if i_reset = '1' then
            watchdog <= (others => '0');
         elsif mem_wr = '1' and a(14) = '1' and a(12) = '1' and a(7 downto 6) = "11" then
            watchdog <= (others => '0');
         elsif vblank_start = '1' then
            watchdog <= watchdog + 1;
            if watchdog = 15 then
               bite <= '1';
            end if;
         end if;
         reset   <= i_reset or bite;
         reset_n <= not (i_reset or bite);
      end if;
   end process;

   ------------------------------------------------------------------
   -- CPU
   ------------------------------------------------------------------

   cpu : entity work.T80sed
   port map (
      RESET_n => reset_n,
      CLK_n   => i_clk,
      CLKEN   => ce_cpu,
      WAIT_n  => '1',
      INT_n   => int_n,
      NMI_n   => '1',
      BUSRQ_n => '1',
      M1_n    => m1_n,
      MREQ_n  => mreq_n,
      IORQ_n  => iorq_n,
      RD_n    => open,
      WR_n    => wr_n,
      RFSH_n  => open,
      HALT_n  => open,
      BUSAK_n => open,
      A       => cpu_a,
      DI      => di,
      DO      => cpu_do
   );

   -- The T80 has an asynchronous reset, which must not reach the block RAMs, so
   -- its bus goes through registers without one.
   process (i_clk)
   begin
      if rising_edge(i_clk) then
         a      <= cpu_a(14 downto 0);
         do     <= cpu_do;
         mem_wr <= not mreq_n and not wr_n;
         io_wr  <= not iorq_n and not wr_n;
      end if;
   end process;

   vram_we  <= mem_wr and a(14) and not a(12) and not a(11);
   ram_we   <= mem_wr and a(14) and not a(12) and a(11) and a(10);
   attr_we  <= ram_we and spr_free when a(9 downto 4) = "111111" else '0';
   sound_we <= mem_wr and a(14) and a(12) and not a(7) and a(6) and not a(5);
   pos_we   <= mem_wr and a(14) and a(12) and not a(7) and a(6) and a(5) and not a(4)
               and spr_free;

   -- what the CPU reads: three clocks after the address, and one of the CPU's
   -- own clocks has 17 or 18. at_mem and at_io are for the address that the
   -- memories' data belongs to. With a in their place, Vivado drives the
   -- memories' enables from the T80's own address register, ahead of the
   -- registers above.
   process (i_clk)
   begin
      if rising_edge(i_clk) then
         at_mem <= a(14) & a(12 downto 10);
         at_io  <= a(7 downto 6);
         if m1_n = '0' and iorq_n = '0' then
            di <= vector;
         elsif at_mem(3) = '0' then
            di <= prog_q;
         elsif at_mem(2) = '0' then
            case at_mem(1 downto 0) is
               when "11"   => di <= ram_q;
               when "10"   => di <= x"BF";
               when others => di <= vram_q;
            end case;
         else
            case at_io is
               when "00"   => di <= i_in0;
               when "01"   => di <= i_in1;
               when "10"   => di <= i_dip;
               when others => di <= x"00";
            end case;
         end if;
      end if;
   end process;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if reset = '1' then
            irq_on   <= '0';
            sound_on <= '0';
            int_n    <= '1';
         else
            if mem_wr = '1' and a(14) = '1' and a(12) = '1' and a(7 downto 6) = "00" then
               case a(2 downto 0) is
                  when "000"  => irq_on   <= do(0);
                  when "001"  => sound_on <= do(0);
                  when others => null;
               end case;
            end if;
            if io_wr = '1' then
               vector <= do;
            end if;
            if irq_on = '0' then
               int_n <= '1';
            elsif vblank_start = '1' then
               int_n <= '0';
            end if;
         end if;
      end if;
   end process;

   ------------------------------------------------------------------
   -- memories
   ------------------------------------------------------------------

   -- the CPU is in reset while a program loads
   prog_addr <= i_load_addr when i_reset = '1' else a(13 downto 0);

   prog : entity work.pacman_ram
   generic map (ADDR_BITS => 14)
   port map (
      i_clk    => i_clk,
      i_we     => i_prog_we,
      i_addr_a => prog_addr,
      i_data_a => i_load_data,
      o_data_a => prog_q,
      i_addr_b => (others => '0'),
      o_data_b => open
   );

   vram : entity work.pacman_ram
   generic map (ADDR_BITS => 11)
   port map (
      i_clk    => i_clk,
      i_we     => vram_we,
      i_addr_a => a(10 downto 0),
      i_data_a => do,
      o_data_a => vram_q,
      i_addr_b => map_addr,
      o_data_b => map_q
   );

   -- 2 KB, of which the board has the upper half
   ram : entity work.pacman_ram
   generic map (ADDR_BITS => 11)
   port map (
      i_clk    => i_clk,
      i_we     => ram_we,
      i_addr_a => a(10 downto 0),
      i_data_a => do,
      o_data_a => ram_q,
      i_addr_b => (others => '0'),
      o_data_b => open
   );

   -- the sprites' bytes. A write of the CPU lasts long enough to wait for a
   -- clock in which the video part does not read them.
   attr_at <= a(3 downto 0) when attr_we = '1' else spr_addr;
   pos_at  <= a(3 downto 0) when pos_we = '1' else spr_addr;

   attrs : entity work.pacman_table
   generic map (ADDR_BITS => 4, DATA_BITS => 8)
   port map (
      i_clk   => i_clk,
      i_we    => attr_we,
      i_addr  => attr_at,
      i_data  => do,
      o_data  => spr_attr
   );

   positions : entity work.pacman_table
   generic map (ADDR_BITS => 4, DATA_BITS => 8)
   port map (
      i_clk   => i_clk,
      i_we    => pos_we,
      i_addr  => pos_at,
      i_data  => do,
      o_data  => spr_pos
   );

   ------------------------------------------------------------------
   -- video and sound
   ------------------------------------------------------------------

   raster : entity work.pacman_raster
   port map (
      i_clk          => i_clk,
      o_ce_pix       => ce_pix,
      o_draw         => draw,
      o_draw_y       => draw_y,
      o_vblank_start => vblank_start,
      o_game         => game,
      o_game_x       => game_x,
      o_game_y0      => game_y0,
      o_hsync        => hsync,
      o_vsync        => vsync,
      o_hblank       => hblank,
      o_vblank       => vblank
   );

   o_ce_pix <= ce_pix;

   video : entity work.pacman_video
   port map (
      i_clk       => i_clk,
      i_ce_pix    => ce_pix,
      i_show      => i_show,
      i_draw      => draw,
      i_draw_y    => draw_y,
      i_game      => game,
      i_game_x    => game_x,
      i_game_y0   => game_y0,
      i_hsync     => hsync,
      i_vsync     => vsync,
      i_hblank    => hblank,
      i_vblank    => vblank,
      o_vram_addr => map_addr,
      i_vram_data => map_q,
      o_spr_addr  => spr_addr,
      o_spr_free  => spr_free,
      i_spr_attr  => spr_attr,
      i_spr_pos   => spr_pos,
      i_load_addr => i_load_addr(12 downto 0),
      i_load_data => i_load_data,
      i_gfx_we    => i_gfx_we,
      i_lut_we    => i_lut_we,
      i_pal_we    => i_pal_we,
      o_r         => o_r,
      o_g         => o_g,
      o_b         => o_b,
      o_hsync     => o_hsync,
      o_vsync     => o_vsync,
      o_hblank    => o_hblank,
      o_vblank    => o_vblank
   );

   sound : entity work.pacman_sound
   generic map (SAMPLE_CLOCKS => SAMPLE_CLOCKS)
   port map (
      i_clk       => i_clk,
      i_reset     => reset,
      i_ce_cpu    => ce_cpu,
      i_enable    => sound_on,
      i_we        => sound_we,
      i_addr      => a(4 downto 0),
      i_data      => do(3 downto 0),
      i_wave_we   => i_wave_we,
      i_load_addr => i_load_addr(7 downto 0),
      i_load_data => i_load_data(3 downto 0),
      o_audio     => o_audio
   );

end architecture;
