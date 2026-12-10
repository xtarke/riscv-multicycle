--------------------------------------------------------------------------------
-- Arquivo: buzzer_display.vhd
-- Author: Amanda Fragoso Franceschini
-- Descrição: Nome da música nos displays de 7 segmentos (1-SItH & 2-bELL)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity buzzer_display is
    port(
        sw_imperial : in  std_logic;
        sw_jingle   : in  std_logic;
        display     : out std_logic_vector(47 downto 0) -- 6 displays x 8 bits (HEX5 ... HEX0)
    );
end entity buzzer_display;

architecture RTL of buzzer_display is
begin

    display <= "11111001" & "10111111" & "10010010" & "11001111" & "10000111" & "10001001" when sw_imperial = '1' else
               --              1            -            S            I            t            H
               "10100100" & "10111111" & "10000011" & "10000110" & "11000111" & "11000111" when sw_jingle = '1' else
               --              2            -            b            E            L            L
               (others => '1');         --  displays apagados

end architecture RTL;
