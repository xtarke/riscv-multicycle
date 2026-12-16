--------------------------------------------------------------------------------
-- Arquivo: testbench_vol.vhd
-- Author: Amanda Fragoso Franceschini
-- Descrição: Testbench do controle de volume
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_buzzer_vol is
end entity tb_buzzer_vol;

architecture sim of tb_buzzer_vol is
    signal clk_tb         : std_logic := '0';
    signal rst_tb         : std_logic := '1';
    signal sw_imperial_tb : std_logic := '0';
    signal sw_jingle_tb   : std_logic := '0';
    signal nota_tb        : std_logic;                     -- fio entre os dois blocos
    signal volume_tb      : unsigned(2 downto 0) := "000"; -- volume de 0 a 7
    signal wave_out_tb    : std_logic;                    
    constant CLK_PERIOD : time := 20 ns;                   -- 50 MHz
begin

    -- Buzzer da Sarah: gera a nota
    buzzer_sarah : entity work.buzzer
        generic map ( CLK_FREQ => 50_000_000 )
        port map (
            clk         => clk_tb,
            sw_imperial => sw_imperial_tb,
            sw_jingle   => sw_jingle_tb,
            wave_out    => nota_tb
        );

    -- Seu bloco: recebe a nota e aplica o volume
    buzzer_volume : entity work.buzzer_vol
        port map (
            clk      => clk_tb,
            rst      => rst_tb,
            wave_in  => nota_tb,
            volume   => volume_tb,
            wave_out => wave_out_tb
        );

    -- Clock de 50 MHz
    process
    begin
        clk_tb <= '0'; wait for CLK_PERIOD / 2;
        clk_tb <= '1'; wait for CLK_PERIOD / 2;
    end process;

    -- Estimulos
    process
    begin
        -- Reset no inicio
        rst_tb <= '1';
        wait for 100 ns;
        rst_tb <= '0';

        -- Toca a Imperial e muda o volume a cada 5 ms
        sw_imperial_tb <= '1';

        volume_tb <= "111"; wait for 5 ms;   -- volume 7
        volume_tb <= "100"; wait for 5 ms;   -- volume 4
        volume_tb <= "001"; wait for 5 ms;   -- volume 1
        volume_tb <= "000"; wait for 5 ms;   -- volume 0 (mudo)

        sw_imperial_tb <= '0';
        wait;
    end process;

end architecture sim;