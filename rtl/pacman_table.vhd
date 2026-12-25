-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- A small memory in LUTs with one address: written on the clock, read without
-- one. It holds the board's PROMs and small RAMs, and zeros until something
-- writes it.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_table is
   generic (
      ADDR_BITS : positive;
      DATA_BITS : positive
   );
   port (
      i_clk  : in  std_logic;
      i_we   : in  std_logic;
      i_addr : in  std_logic_vector(ADDR_BITS - 1 downto 0);
      i_data : in  std_logic_vector(DATA_BITS - 1 downto 0);
      o_data : out std_logic_vector(DATA_BITS - 1 downto 0)
   );
end entity;

architecture rtl of pacman_table is

   type mem_t is array (0 to 2 ** ADDR_BITS - 1) of std_logic_vector(DATA_BITS - 1 downto 0);

   signal mem : mem_t := (others => (others => '0'));

   attribute ram_style : string;
   attribute ram_style of mem : signal is "distributed";

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_we = '1' then
            mem(to_integer(unsigned(i_addr))) <= i_data;
         end if;
      end if;
   end process;

   o_data <= mem(to_integer(unsigned(i_addr)));

end architecture;
