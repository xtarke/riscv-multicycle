library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tick is
    generic(
        W : integer := 16
    );
    port(
        clk     : in  std_logic;
        rst     : in  std_logic;
        div     : in  std_logic_vector(W - 1 downto 0);
        en      : in  std_logic;
        tick_fs : out std_logic
    );
end entity tick;

architecture RTL of tick is

begin

    count_p : process (clk, rst) is
        variable counter : integer range 0 to 2**W - 1;
        variable limit  : integer range 0 to 2**W - 1;
    begin
        if rst = '1' then
            counter := 0;
            tick_fs <= '0';
        elsif rising_edge(clk) then

            limit := to_integer(unsigned(div));

            if en = '0' or limit = 0 then
                counter := 0;
                tick_fs <= '0';
            elsif counter >= limit - 1 then
                tick_fs <= '1';
                counter := 0;
            else
                tick_fs <= '0';
                counter := counter + 1;
            end if;

        end if;
    end process count_p;

end architecture RTL;