library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dac is
    generic(
        N : integer := 8
    );
    port(
        clk     : in  std_logic;
        rst     : in  std_logic;
        sample  : in  std_logic_vector (N-1 downto 0);
        tick_fs : in  std_logic;
        bit_out : out std_logic
    );
end entity dac;

architecture RTL of dac is

    signal acc, sample_reg : unsigned (N-1 downto 0);
    signal sum             : unsigned (N downto 0);

begin

    sum <= ("0" & acc) + ("0" & sample_reg);

    dac_p : process (clk, rst) is
    begin
        if rst = '1' then
            sample_reg <= (others => '0');
            acc        <= (others => '0');
            bit_out    <= '0';
        elsif rising_edge(clk) then
            if tick_fs = '1' then
                sample_reg <= unsigned(sample);
            end if;
            acc     <= sum(N-1 downto 0);
            bit_out <= sum(N);
        end if;
    end process dac_p;

end architecture RTL;