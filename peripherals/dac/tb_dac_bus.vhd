library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_dac_bus is
end entity tb_dac_bus;

architecture RTL of tb_dac_bus is
    constant MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
    constant MY_WORD_ADDRESS   : unsigned(15 downto 0)        := x"0030";
    constant DADDRESS_BUS_SIZE : integer := 32;
    constant FIFO_SIZE         : integer := 16;

    signal clk           : std_logic := '0';
    signal rst           : std_logic;
    signal daddress      : unsigned(DADDRESS_BUS_SIZE-1 downto 0);
    signal ddata_w       : std_logic_vector(31 downto 0);
    signal ddata_r       : std_logic_vector(31 downto 0);
    signal d_we          : std_logic;
    signal d_rd          : std_logic;
    signal dcsel         : std_logic_vector(1 downto 0);
    signal dmask         : std_logic_vector(3 downto 0);
    signal dac_interrupt : std_logic_vector(1 downto 0);
    signal dac_out       : std_logic;

begin

    dac_bus_inst : entity work.dac_bus
        generic map(
            MY_CHIPSELECT     => MY_CHIPSELECT,
            MY_WORD_ADDRESS   => MY_WORD_ADDRESS,
            DADDRESS_BUS_SIZE => DADDRESS_BUS_SIZE,
            FIFO_SIZE         => FIFO_SIZE
        )
        port map(
            clk           => clk,
            rst           => rst,
            daddress      => daddress,
            ddata_w       => ddata_w,
            ddata_r       => ddata_r,
            d_we          => d_we,
            d_rd          => d_rd,
            dcsel         => dcsel,
            dmask         => dmask,
            dac_interrupt => dac_interrupt,
            dac_out       => dac_out
        );

    clk <= not clk after 5 ns;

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

        -- offset: 0 = CTRL, 1 = DATA, 2 = STATUS, 3 = DIV
        procedure bus_write(offset : integer; data : integer; cs : std_logic_vector(1 downto 0) := MY_CHIPSELECT) is
        begin
            daddress <= resize(MY_WORD_ADDRESS, DADDRESS_BUS_SIZE) + offset;
            ddata_w  <= std_logic_vector(to_unsigned(data, 32));
            dcsel    <= cs;
            d_we     <= '1';
            wait until rising_edge(clk);
            d_we     <= '0';
        end procedure;

        procedure bus_read(offset : integer) is
        begin
            daddress <= resize(MY_WORD_ADDRESS, DADDRESS_BUS_SIZE) + offset;
            dcsel    <= MY_CHIPSELECT;
            d_rd     <= '1';
            wait until rising_edge(clk);
            d_rd     <= '0';
        end procedure;

    begin
        daddress <= (others => '0');
        ddata_w  <= (others => '0');
        d_we     <= '0';
        d_rd     <= '0';
        dcsel    <= "00";
        dmask    <= "1111";

        wait until rst = '0';
        wait until rising_edge(clk);

        -- depois do reset: CTRL = 0 e STATUS com a fifo vazia
        bus_read(0);
        bus_read(2);

        -- DIV: escreve, le de volta, tenta com chipselect errado e le de novo
        bus_write(3, 10);
        bus_read(3);
        bus_write(3, 99, "00");
        bus_read(3);

        -- CTRL: so o bit de interrupcao (sem enable o irq nao sobe)
        bus_write(0, 2);
        bus_read(0);

        -- enche a fifo (o 17o dado nao entra) e le o STATUS
        for k in 1 to 16 loop
            bus_write(1, k * 4000);
        end loop;
        bus_write(1, 12345);
        bus_read(2);

        -- liga enable e interrupcao: a cada tick a fifo perde uma amostra
        bus_write(0, 3);
        wait for 2 us;

        -- so enable, sem interrupcao
        bus_write(0, 1);
        wait for 200 ns;

        -- desliga e le o STATUS duas vezes (a leitura limpa o underrun)
        bus_write(0, 0);
        bus_read(2);
        bus_read(2);

        wait;
    end process stim_p;

end architecture RTL;