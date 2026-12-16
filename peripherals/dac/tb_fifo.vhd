library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_fifo is
end entity tb_fifo;

architecture RTL of tb_fifo is
	constant FIFO_SIZE : integer := 16;
	constant DATA_SIZE : integer := 16;
	signal clk : std_logic := '0';
	signal rst : std_logic;
	signal push : std_logic;
	signal din : std_logic_vector(DATA_SIZE - 1 downto 0);
	signal pop : std_logic;
	signal dout : std_logic_vector(DATA_SIZE - 1 downto 0);
	signal empty : std_logic;
	signal full : std_logic;
	signal level : integer range 0 to FIFO_SIZE;
    
begin

    fifo_inst : entity work.fifo
        generic map(
            FIFO_SIZE => FIFO_SIZE,
            DATA_SIZE => DATA_SIZE
        )
        port map(
            clk   => clk,
            rst   => rst,
            push  => push,
            din   => din,
            pop   => pop,
            dout  => dout,
            empty => empty,
            full  => full,
            level => level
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

    push_pop_p: process is
        variable var : unsigned(1 downto 0) := "00";
    begin
        var := var + 1;
        push <= var(0);
        pop <= var(1);
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        
    end process push_pop_p;


end architecture RTL;
