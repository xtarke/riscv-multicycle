library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_tick is
end entity tb_tick;

architecture RTL of tb_tick is
	constant W : integer := 4;
	signal clk : std_logic := '0';
	signal rst : std_logic := '1';
	signal div : std_logic_vector(W - 1 downto 0);
	signal en : std_logic;
	signal tick_fs : std_logic;
    
begin

    tick_inst : entity work.tick
        generic map(
            W => W
        )
        port map(
            clk     => clk,
            rst     => rst,
            div     => div,
            en      => en,
            tick_fs => tick_fs
        );
    
    clk <= not clk after 5 ns; -- Clock driver

    reset_p : process is
    begin
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait;
    end process reset_p;
    
    enable_p : process is
    begin
        en <= '0';
        for i in 1 to 7 loop
            wait until rising_edge(clk);
        end loop;
        en <= '1';
        wait;
    end process enable_p;
    
    div_p: process is
        variable div_add : unsigned(div'length - 1 downto 0) := (others => '0');
    begin
        div_add := div_add + 1;
        div <= std_logic_vector(div_add);
        for i in 1 to 30 loop
            wait until rising_edge(clk);
        end loop;
    end process div_p;


end architecture RTL;
