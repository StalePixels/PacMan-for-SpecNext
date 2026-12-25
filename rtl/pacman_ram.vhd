-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- Block RAM with a read and write port and a second port that reads. Both
-- reads take a clock. It holds zeros until something writes it.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_ram is
   generic (
      ADDR_BITS : positive
   );
   port (
      i_clk    : in  std_logic;

      i_we     : in  std_logic;
      i_addr_a : in  std_logic_vector(ADDR_BITS - 1 downto 0);
      i_data_a : in  std_logic_vector(7 downto 0);
      o_data_a : out std_logic_vector(7 downto 0) := (others => '0');

      i_addr_b : in  std_logic_vector(ADDR_BITS - 1 downto 0);
      o_data_b : out std_logic_vector(7 downto 0) := (others => '0')
   );
end entity;

architecture rtl of pacman_ram is

   type mem_t is array (0 to 2 ** ADDR_BITS - 1) of std_logic_vector(7 downto 0);

   signal mem : mem_t := (others => (others => '0'));

   attribute ram_style : string;
   attribute ram_style of mem : signal is "block";

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_we = '1' then
            mem(to_integer(unsigned(i_addr_a))) <= i_data_a;
         end if;
         o_data_a <= mem(to_integer(unsigned(i_addr_a)));
      end if;
   end process;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         o_data_b <= mem(to_integer(unsigned(i_addr_b)));
      end if;
   end process;

end architecture;
