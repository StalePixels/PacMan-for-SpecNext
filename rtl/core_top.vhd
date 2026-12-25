-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The core, as the shell sees it: the loader, the controls and the board.
--
-- Until a whole game is there the board stays in reset and the picture is
-- black. The raster never stops, so the menu shows and HDMI keeps its signal
-- while a game loads.
--
-- keyb_col, nmi_press, settings and the upper joystick bits are the shell's
-- to give and not read here, so the tools warn about them.

library ieee;
use ieee.std_logic_1164.all;

use work.core_build_pkg.all;

entity core_top is
   port (
      clk            : in  std_logic_vector(CORE_CLOCKS - 1 downto 0);
      reset          : in  std_logic;

      ce_pix         : out std_logic;
      R              : out std_logic_vector(7 downto 0);
      G              : out std_logic_vector(7 downto 0);
      B              : out std_logic_vector(7 downto 0);
      HSync          : out std_logic;
      VSync          : out std_logic;
      HBlank         : out std_logic;
      VBlank         : out std_logic;

      AUDIO_L        : out std_logic_vector(15 downto 0);
      AUDIO_R        : out std_logic_vector(15 downto 0);
      AUDIO_S        : out std_logic;

      joystick_0     : in  std_logic_vector(31 downto 0);
      joystick_1     : in  std_logic_vector(31 downto 0);
      ps2_key        : in  std_logic_vector(10 downto 0);
      keyb_row       : out std_logic_vector(7 downto 0);
      keyb_col       : in  std_logic_vector(6 downto 0);
      nmi_press      : in  std_logic;
      settings       : in  std_logic_vector(4 downto 0);

      ioctl_download : in  std_logic;
      ioctl_index    : in  std_logic_vector(7 downto 0);
      ioctl_addr     : in  std_logic_vector(26 downto 0);
      ioctl_dout     : in  std_logic_vector(7 downto 0);
      ioctl_wr       : in  std_logic;
      ioctl_wait     : out std_logic
   );
end entity;

architecture rtl of core_top is

   signal load_addr   : std_logic_vector(13 downto 0);
   signal load_data   : std_logic_vector(7 downto 0);
   signal prog_we     : std_logic;
   signal gfx_we      : std_logic;
   signal lut_we      : std_logic;
   signal wave_we     : std_logic;
   signal pal_we      : std_logic;
   signal dip_0       : std_logic_vector(7 downto 0);
   signal dip_1       : std_logic_vector(7 downto 0);
   signal ready       : std_logic;
   signal restart     : std_logic;

   signal in0         : std_logic_vector(7 downto 0);
   signal in1         : std_logic_vector(7 downto 0);
   signal board_reset : std_logic := '1';
   signal audio       : std_logic_vector(15 downto 0);

begin

   loader : entity work.pacman_loader
   port map (
      i_clk          => clk(0),
      ioctl_download => ioctl_download,
      ioctl_index    => ioctl_index,
      ioctl_addr     => ioctl_addr,
      ioctl_dout     => ioctl_dout,
      ioctl_wr       => ioctl_wr,
      o_addr         => load_addr,
      o_data         => load_data,
      o_prog_we      => prog_we,
      o_gfx_we       => gfx_we,
      o_lut_we       => lut_we,
      o_wave_we      => wave_we,
      o_pal_we       => pal_we,
      o_dip_0        => dip_0,
      o_dip_1        => dip_1,
      o_ready        => ready,
      o_restart      => restart
   );

   controls : entity work.pacman_controls
   port map (
      i_clk      => clk(0),
      joystick_0 => joystick_0(7 downto 0),
      joystick_1 => joystick_1(7 downto 0),
      ps2_key    => ps2_key,
      i_switches => dip_1(1 downto 0),
      o_in0      => in0,
      o_in1      => in1
   );

   process (clk(0))
   begin
      if rising_edge(clk(0)) then
         board_reset <= reset or restart or not ready;
      end if;
   end process;

   -- 52.5 MHz x 256 / 4375 = 3.072 MHz
   board : entity work.pacman_board
   generic map (
      CPU_NUM       => 256,
      CPU_DEN       => 4375,
      SAMPLE_CLOCKS => CORE_CLOCK_HZ(0) / AUDIO_SAMPLE_RATE
   )
   port map (
      i_clk       => clk(0),
      i_reset     => board_reset,
      i_show      => ready,
      i_in0       => in0,
      i_in1       => in1,
      i_dip       => dip_0,
      i_load_addr => load_addr,
      i_load_data => load_data,
      i_prog_we   => prog_we,
      i_gfx_we    => gfx_we,
      i_lut_we    => lut_we,
      i_wave_we   => wave_we,
      i_pal_we    => pal_we,
      o_ce_pix    => ce_pix,
      o_r         => R,
      o_g         => G,
      o_b         => B,
      o_hsync     => HSync,
      o_vsync     => VSync,
      o_hblank    => HBlank,
      o_vblank    => VBlank,
      o_audio     => audio
   );

   AUDIO_L    <= audio;
   AUDIO_R    <= audio;
   AUDIO_S    <= '1';
   keyb_row   <= (others => '1');
   ioctl_wait <= '0';

end architecture;
