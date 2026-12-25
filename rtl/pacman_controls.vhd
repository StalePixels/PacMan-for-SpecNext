-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The board's two input ports, from the pads, the keyboard and the switches.
--
-- The board has a joystick for each player and no fire button. Pac-Miner
-- jumps with the second player's joystick to the right, so the fire buttons
-- of both pads do that too. Pac-Man reads that joystick for a cocktail
-- table only, and this core is always an upright cabinet.
--
-- Both ports read 0 for what is pressed.

library ieee;
use ieee.std_logic_1164.all;

entity pacman_controls is
   port (
      i_clk      : in  std_logic;

      -- the shell's pads, with the arrow keys and Space in joystick_0, and
      -- its key events
      joystick_0 : in  std_logic_vector(7 downto 0);
      joystick_1 : in  std_logic_vector(7 downto 0);
      ps2_key    : in  std_logic_vector(10 downto 0);

      -- bit 0 service mode, bit 1 rack test
      i_switches : in  std_logic_vector(1 downto 0);

      o_in0      : out std_logic_vector(7 downto 0);
      o_in1      : out std_logic_vector(7 downto 0)
   );
end entity;

architecture rtl of pacman_controls is

   -- bits of joystick_0 and joystick_1
   constant RIGHT  : natural := 0;
   constant LEFT   : natural := 1;
   constant DOWN   : natural := 2;
   constant UP     : natural := 3;
   constant FIRE_B : natural := 4;
   constant FIRE_C : natural := 5;
   constant PAD_A  : natural := 6;
   constant START  : natural := 7;

   signal event_d : std_logic := '0';
   signal key_1   : std_logic := '0';   -- 1 player start
   signal key_2   : std_logic := '0';   -- 2 players start
   signal key_5   : std_logic := '0';   -- coin
   signal key_r   : std_logic := '0';   -- player 2's joystick: up,
   signal key_f   : std_logic := '0';   -- down,
   signal key_d   : std_logic := '0';   -- left
   signal key_g   : std_logic := '0';   -- and right

   signal jump    : std_logic;
   signal in0     : std_logic_vector(5 downto 0) := (others => '1');
   signal in1     : std_logic_vector(6 downto 0) := (others => '1');

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         event_d <= ps2_key(10);
         if ps2_key(10) /= event_d then
            case ps2_key(8 downto 0) is
               when '0' & x"16" => key_1 <= ps2_key(9);
               when '0' & x"1E" => key_2 <= ps2_key(9);
               when '0' & x"2E" => key_5 <= ps2_key(9);
               when '0' & x"2D" => key_r <= ps2_key(9);
               when '0' & x"2B" => key_f <= ps2_key(9);
               when '0' & x"23" => key_d <= ps2_key(9);
               when '0' & x"34" => key_g <= ps2_key(9);
               when others      => null;
            end case;
         end if;
      end if;
   end process;

   -- nothing presses the second coin slot and the service credit, and bit 7 of
   -- the second port says that this is an upright cabinet
   o_in0 <= "11" & in0;
   o_in1 <= '1' & in1;

   jump <= joystick_0(FIRE_B) or joystick_0(FIRE_C) or
           joystick_1(FIRE_B) or joystick_1(FIRE_C);

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         in0(0)   <= not joystick_0(UP);
         in0(1)   <= not joystick_0(LEFT);
         in0(2)   <= not joystick_0(RIGHT);
         in0(3)   <= not joystick_0(DOWN);
         in0(4)   <= not i_switches(1);
         in0(5)   <= not (key_5 or joystick_0(PAD_A) or joystick_1(PAD_A));

         in1(0)   <= not (joystick_1(UP) or key_r);
         in1(1)   <= not (joystick_1(LEFT) or key_d);
         in1(2)   <= not (joystick_1(RIGHT) or key_g or jump);
         in1(3)   <= not (joystick_1(DOWN) or key_f);
         in1(4)   <= not i_switches(0);
         in1(5)   <= not (key_1 or joystick_0(START));
         in1(6)   <= not (key_2 or joystick_1(START));
      end if;
   end process;

end architecture;
