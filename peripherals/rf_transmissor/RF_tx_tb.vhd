library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity RF_tx_tb is
end entity RF_tx_tb;

architecture RTL of RF_tx_tb is

    constant CLK_HZ_tb : natural := 1_000_000;
    constant T_US_tb   : natural := 350;

    signal clk_tb   : std_logic := '0';
    signal rst_a_tb : std_logic := '0';
    signal start_tb : std_logic := '0';

    signal data_tb  : std_logic_vector(7 downto 0) := x"34";
    signal tx_tb    : std_logic;
    signal busy_tb  : std_logic;

begin

    rf_tx_inst : entity work.rf_tx
        generic map(
            CLK_HZ => CLK_HZ_tb,
            T_US   => T_US_tb
        )
        port map(
            clk   => clk_tb,
            rst_a => rst_a_tb,
            start => start_tb,
            data  => data_tb,
            tx    => tx_tb,
            busy  => busy_tb
        );

    -- Clock de 1 MHz (período de 1 us)
    clockDriver : process
    begin
        clk_tb <= '0';
        wait for 500 ns;

        clk_tb <= '1';
        wait for 500 ns;
    end process;

    -- Teste
    stimulus : process
    begin
        -- Reset
        rst_a_tb <= '1';
        wait for 100 us;

        -- start
        rst_a_tb <= '0';
        wait for 100 ns;

        -- Envia o byte 0x34
        data_tb  <= x"34";
        start_tb <= '1';
        wait for 1 us;

        start_tb <= '0';

        -- Aguarda iniciar a transmissão
        wait until busy_tb = '1';

        -- Aguarda terminar a transmissão
        wait until busy_tb = '0';

        wait for 1 ms;

        wait;
    end process;

end architecture RTL;

