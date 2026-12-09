library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fifo is
    generic(
        FIFO_SIZE : integer := 16;
        DATA_SIZE : integer := 8
    );
    port(
        clk : in std_logic;
        rst : in std_logic;
        push : in std_logic;
        din : in std_logic_vector(DATA_SIZE - 1 downto 0);
        pop : in std_logic;
        dout : out std_logic_vector(DATA_SIZE - 1 downto 0);
        empty : out std_logic;
        full : out std_logic;
        level : out integer range 0 to FIFO_SIZE
    );
end entity fifo;

architecture RTL of fifo is

    type samples_t is array (0 to FIFO_SIZE - 1) of std_logic_vector(DATA_SIZE - 1 downto 0); -- Fifo memory

    signal samples : samples_t;
    signal lvl     : integer range 0 to FIFO_SIZE;
    signal rd, wr  : integer range 0 to FIFO_SIZE - 1;

begin

    level <= lvl;

    status_p : process(lvl) is
    begin
        empty <= '0';
        full  <= '0';
        if lvl = 0 then
            empty <= '1';
        elsif lvl = FIFO_SIZE then
            full <= '1';
        end if;
    end process status_p;

    process (clk, rst) is
        variable do_push : boolean;
        variable do_pop  : boolean;
    begin
        if rst = '1' then
            lvl  <= 0;
            rd   <= 0;
            wr   <= 0;
            dout <= (others => '0');
        elsif rising_edge(clk) then

            do_push := (push = '1') and (lvl < FIFO_SIZE);
            do_pop  := (pop = '1')  and (lvl > 0);

            if do_push then
                samples(wr) <= din;
                if wr = FIFO_SIZE - 1 then
                    wr <= 0;
                else
                    wr <= wr + 1;
                end if;
            end if;

            if do_pop then
                dout <= samples(rd);
                if rd = FIFO_SIZE - 1 then
                    rd <= 0;
                else
                    rd <= rd + 1;
                end if;
            end if;

            if do_push and not do_pop then
                lvl <= lvl + 1;
            elsif do_pop and not do_push then
                lvl <= lvl - 1;
            end if;

        end if;
    end process;

end architecture RTL;
