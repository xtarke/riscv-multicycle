--------------------------------------------------------------------------------
-- Arquivo: buzzer_vol.vhd
-- Author: Amanda Fragoso Franceschini
-- Descrição: Controle de volume por PWM de 3 bits (volume de 0 a 7)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity buzzer_vol is
    port(
        clk      : in  std_logic;
        rst      : in  std_logic;
        wave_in  : in  std_logic;       -- nota que vem do buzzer
        volume   : in  unsigned(2 downto 0); -- 3 bits: 0 (mudo) a 7 (maximo)
        wave_out : out std_logic        -- saida do buzzer
    );
end entity buzzer_vol;

architecture RTL of buzzer_vol is

    signal pwm_cont : unsigned(2 downto 0);
begin

    process(clk, rst)
    begin
        if rst = '1' then
            wave_out <= '0';
            pwm_cont <= (others => '0');
        elsif rising_edge(clk) then
            pwm_cont <= pwm_cont + 1;
            if pwm_cont < volume then   -- se o contador for menor que o volume
                wave_out <= wave_in;    -- a saida copia a nota
            else                        -- senão
                wave_out <= '0';        -- a saida fica em zero
            end if;
        end if;
    end process;
end architecture RTL;
