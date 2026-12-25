-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The game file, from the shell's download port.
--
-- A game file has its ROMs in one block, ioctl_index 0, in this order:
--   0x0000 to 0x3FFF  program: 6e, 6f, 6h, 6j
--   0x4000 to 0x5FFF  graphics: 5e (tiles), 5f (sprites)
--   0x6000 to 0x60FF  colour lookup PROM: 4a
--   0x6100 to 0x61FF  sound PROM: 1m
--   0x6200 to 0x621F  palette PROM: 7f
-- games/ has the templates. The shell then sends the DIP switches, two bytes
-- with ioctl_index 254: byte 0 is the board's switch block as the program
-- reads it, and byte 1 the switches in pacman_controls.
--
-- o_ready says that a whole game is there: every byte once and in order, no
-- more and no fewer, and then the DIP switches. The shell sends those only
-- when the file is good, so a load that stops half way, or is for another
-- core, leaves o_ready at 0, also after a reset of the core.
--
-- The program reads its switches when it starts, so o_restart asks for a
-- reset when a new setting differs from the old one.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_loader is
   port (
      i_clk          : in  std_logic;

      ioctl_download : in  std_logic;
      ioctl_index    : in  std_logic_vector(7 downto 0);
      ioctl_addr     : in  std_logic_vector(26 downto 0);
      ioctl_dout     : in  std_logic_vector(7 downto 0);
      ioctl_wr       : in  std_logic;

      o_addr         : out std_logic_vector(13 downto 0) := (others => '0');
      o_data         : out std_logic_vector(7 downto 0) := (others => '0');
      o_prog_we      : out std_logic := '0';
      o_gfx_we       : out std_logic := '0';
      o_lut_we       : out std_logic := '0';
      o_wave_we      : out std_logic := '0';
      o_pal_we       : out std_logic := '0';

      o_dip_0        : out std_logic_vector(7 downto 0);
      o_dip_1        : out std_logic_vector(7 downto 0);
      o_ready        : out std_logic;
      o_restart      : out std_logic
   );
end entity;

architecture rtl of pacman_loader is

   constant LAST      : natural := 16#621F#;
   constant INDEX_ROM : std_logic_vector(7 downto 0) := x"00";
   constant INDEX_DIP : std_logic_vector(7 downto 0) := x"FE";

   signal addr     : unsigned(26 downto 0);
   signal expected : unsigned(14 downto 0) := (others => '0');
   signal whole    : std_logic := '0';
   signal ready    : std_logic := '0';
   signal restart  : std_logic := '0';
   signal dip_0    : std_logic_vector(7 downto 0) := x"C9";
   signal dip_1    : std_logic_vector(7 downto 0) := x"00";

begin

   addr      <= unsigned(ioctl_addr);
   o_dip_0   <= dip_0;
   o_dip_1   <= dip_1;
   o_ready   <= ready;
   o_restart <= restart;

   process (i_clk)
      variable here : std_logic;
   begin
      if rising_edge(i_clk) then
         o_prog_we <= '0';
         o_gfx_we  <= '0';
         o_lut_we  <= '0';
         o_wave_we <= '0';
         o_pal_we  <= '0';
         o_addr    <= ioctl_addr(13 downto 0);
         o_data    <= ioctl_dout;

         if ioctl_download = '0' then
            restart <= '0';
         end if;

         if ioctl_wr = '1' and ioctl_index = INDEX_ROM then
            ready <= '0';
            whole <= '0';
            here  := '0';
            if addr = 0 or (addr = expected and expected /= 0) then
               here := '1';
            end if;
            if here = '1' and addr <= LAST then
               expected <= addr(14 downto 0) + 1;
               if addr = LAST then
                  whole <= '1';
               end if;
               case to_integer(addr(14 downto 13)) is
                  when 0 | 1  => o_prog_we <= '1';
                  when 2      => o_gfx_we  <= '1';
                  when others =>
                     case addr(9 downto 8) is
                        when "00"   => o_lut_we  <= not addr(7);
                        when "01"   => o_wave_we <= '1';
                        when others => o_pal_we  <= not addr(4);
                     end case;
               end case;
            else
               -- not this core's file: nothing counts until address 0 again
               expected <= (others => '0');
            end if;
         end if;

         if ioctl_wr = '1' and ioctl_index = INDEX_DIP then
            if addr = 0 then
               dip_0 <= ioctl_dout;
               if ioctl_dout /= dip_0 then
                  restart <= '1';
               end if;
            elsif addr = 1 then
               dip_1 <= ioctl_dout;
               ready <= whole;
               if ioctl_dout /= dip_1 then
                  restart <= '1';
               end if;
            end if;
         end if;
      end if;
   end process;

end architecture;
