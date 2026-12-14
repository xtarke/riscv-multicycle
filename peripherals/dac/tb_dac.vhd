library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_dac is
end entity tb_dac;

architecture RTL of tb_dac is
    constant N : integer := 16;
    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal sample  : std_logic_vector (N-1 downto 0) := (others => '0');
    signal tick_fs : std_logic := '0';
    signal bit_out : std_logic;

begin

    dac_inst : entity work.dac
        generic map(
            N => N
        )
        port map(
            clk     => clk,
            rst     => rst,
            sample  => sample,
            tick_fs => tick_fs,
            bit_out => bit_out
        );

    clk <= not clk after 5 ns; -- Clock driver

    rst_p : process is
    begin
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait;
    end process rst_p;

    stim_p : process is
    begin
        wait until rst = '0';
        wait until rising_edge(clk);

        -- sample = 0
        sample  <= x"0000";
        tick_fs <= '1';
        wait until rising_edge(clk);
        tick_fs <= '0';
        wait for 1 us;

        -- sample = meia escala
        sample  <= x"8000";
        tick_fs <= '1';
        wait until rising_edge(clk);
        tick_fs <= '0';
        wait for 1 us;

        -- sample = 1/4 de escala
        sample  <= x"4000";
        tick_fs <= '1';
        wait until rising_edge(clk);
        tick_fs <= '0';
        wait for 1 us;

        -- sample = fundo de escala
        sample  <= x"FFFF";
        tick_fs <= '1';
        wait until rising_edge(clk);
        tick_fs <= '0';
        wait for 1 us;

        -- sample = 3/16 de escala
        sample  <= x"3000";
        tick_fs <= '1';
        wait until rising_edge(clk);
        tick_fs <= '0';
        wait for 1 us;

        wait;
    end process stim_p;

end architecture RTL;