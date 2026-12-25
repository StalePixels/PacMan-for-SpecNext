-- Pac-Man for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- Pac-Man's sound: the three voices of the Namco WSG.
--
-- 96000 times a second (the CPU's clock / 32) each voice adds its frequency
-- to a 20-bit counter. The top 5 bits pick one of the 32 levels of its
-- waveform in the sound PROM, and the level times the volume goes into the
-- mix.
--
-- The registers are 4 bits wide, at 0x5040 to 0x505F of the CPU:
--   05, 0A, 0F  the waveform of voice 0, 1 and 2
--   10 to 14    voice 0's frequency, the low 4 bits first, and 15 its volume
--   16 to 19    voice 1's frequency from bit 4 up, and 1A its volume
--   1B to 1E    voice 2's frequency from bit 4 up, and 1F its volume
--
-- The output is a sample every SAMPLE_CLOCKS clocks. Each is the sum of the
-- mix over all of them, which filters the 96 kHz steps.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pacman_sound is
   generic (
      SAMPLE_CLOCKS : positive
   );
   port (
      i_clk       : in  std_logic;
      i_reset     : in  std_logic;
      i_ce_cpu    : in  std_logic;
      i_enable    : in  std_logic;

      i_we        : in  std_logic;
      i_addr      : in  std_logic_vector(4 downto 0);
      i_data      : in  std_logic_vector(3 downto 0);

      -- the sound PROM, from the loader
      i_wave_we   : in  std_logic;
      i_load_addr : in  std_logic_vector(7 downto 0);
      i_load_data : in  std_logic_vector(3 downto 0);

      o_audio     : out std_logic_vector(15 downto 0) := (others => '0')   -- signed
   );
end entity;

architecture rtl of pacman_sound is

   type top_t     is array (0 to 2) of unsigned(19 downto 4);
   type nibble_t  is array (0 to 2) of unsigned(3 downto 0);
   type wave_t    is array (0 to 2) of std_logic_vector(2 downto 0);

   -- bits 19 to 4 of each frequency and counter; only voice 0 has the others
   signal freq       : top_t := (others => (others => '0'));
   signal freq_low   : unsigned(3 downto 0) := (others => '0');
   signal counter    : top_t := (others => (others => '0'));
   signal count_low  : unsigned(3 downto 0) := (others => '0');
   signal low_sum    : unsigned(4 downto 0);
   signal carry      : unsigned(0 downto 0);
   signal volume     : nibble_t := (others => (others => '0'));
   signal wave       : wave_t := (others => (others => '0'));

   signal divide     : unsigned(4 downto 0) := (others => '0');
   signal voice      : natural range 0 to 2 := 0;
   signal phase      : natural range 0 to 3 := 0;
   signal running    : std_logic := '0';
   signal wave_addr  : std_logic_vector(7 downto 0) := (others => '0');
   signal wave_data  : std_logic_vector(3 downto 0);
   signal prom_addr  : std_logic_vector(7 downto 0);
   signal level      : signed(4 downto 0) := (others => '0');
   signal product    : signed(9 downto 0) := (others => '0');
   signal sum        : signed(9 downto 0) := (others => '0');
   signal mix        : signed(9 downto 0) := (others => '0');

   signal sample_cnt : natural range 0 to SAMPLE_CLOCKS - 1 := 0;
   signal total      : signed(19 downto 0) := (others => '0');

begin

   -- registers

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_reset = '1' then
            freq     <= (others => (others => '0'));
            freq_low <= (others => '0');
            volume   <= (others => (others => '0'));
            wave     <= (others => (others => '0'));
         elsif i_we = '1' then
            case to_integer(unsigned(i_addr)) is
               when 16#05# => wave(0)                <= i_data(2 downto 0);
               when 16#0A# => wave(1)                <= i_data(2 downto 0);
               when 16#0F# => wave(2)                <= i_data(2 downto 0);
               when 16#10# => freq_low               <= unsigned(i_data);
               when 16#11# => freq(0)(7 downto 4)    <= unsigned(i_data);
               when 16#12# => freq(0)(11 downto 8)   <= unsigned(i_data);
               when 16#13# => freq(0)(15 downto 12)  <= unsigned(i_data);
               when 16#14# => freq(0)(19 downto 16)  <= unsigned(i_data);
               when 16#15# => volume(0)              <= unsigned(i_data);
               when 16#16# => freq(1)(7 downto 4)    <= unsigned(i_data);
               when 16#17# => freq(1)(11 downto 8)   <= unsigned(i_data);
               when 16#18# => freq(1)(15 downto 12)  <= unsigned(i_data);
               when 16#19# => freq(1)(19 downto 16)  <= unsigned(i_data);
               when 16#1A# => volume(1)              <= unsigned(i_data);
               when 16#1B# => freq(2)(7 downto 4)    <= unsigned(i_data);
               when 16#1C# => freq(2)(11 downto 8)   <= unsigned(i_data);
               when 16#1D# => freq(2)(15 downto 12)  <= unsigned(i_data);
               when 16#1E# => freq(2)(19 downto 16)  <= unsigned(i_data);
               when 16#1F# => volume(2)              <= unsigned(i_data);
               when others => null;
            end case;
         end if;
      end if;
   end process;

   low_sum <= ('0' & count_low) + ('0' & freq_low);
   carry   <= low_sum(4 downto 4) when voice = 0 else "0";

   -- voices: one after the other, four clocks each

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_ce_cpu = '1' then
            divide <= divide + 1;
            if divide = 31 then
               running <= '1';
               voice   <= 0;
               phase   <= 0;
               sum     <= (others => '0');
            end if;
         end if;

         if running = '1' then
            case phase is
               when 0 =>
                  wave_addr <= wave(voice) & std_logic_vector(counter(voice)(19 downto 15));
                  if i_enable = '1' then
                     counter(voice) <= counter(voice) + freq(voice) + carry;
                     if voice = 0 then
                        count_low <= low_sum(3 downto 0);
                     end if;
                  end if;
                  phase <= 1;
               when 1 =>
                  level <= signed('0' & wave_data) - 8;
                  phase <= 2;
               when 2 =>
                  product <= level * signed('0' & volume(voice));
                  phase   <= 3;
               when 3 =>
                  if voice = 2 then
                     running <= '0';
                     mix     <= sum + product;
                  else
                     sum   <= sum + product;
                     voice <= voice + 1;
                     phase <= 0;
                  end if;
            end case;
         end if;

         if i_reset = '1' or i_enable = '0' then
            mix <= (others => '0');
         end if;
         if i_reset = '1' then
            counter   <= (others => (others => '0'));
            count_low <= (others => '0');
         end if;
      end if;
   end process;

   prom_addr <= i_load_addr when i_wave_we = '1' else wave_addr;

   prom : entity work.pacman_table
   generic map (ADDR_BITS => 8, DATA_BITS => 4)
   port map (
      i_clk   => i_clk,
      i_we    => i_wave_we,
      i_addr  => prom_addr,
      i_data  => i_load_data,
      o_data  => wave_data
   );

   -- samples: the mix is within +-360, so a sum of 1050 of them is within
   -- 19 bits and a sign

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if sample_cnt = SAMPLE_CLOCKS - 1 then
            sample_cnt <= 0;
            total      <= resize(mix, total'length);
            o_audio    <= std_logic_vector(total(19 downto 4));
         else
            sample_cnt <= sample_cnt + 1;
            total      <= total + mix;
         end if;
      end if;
   end process;

end architecture;
