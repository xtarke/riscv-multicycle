library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Mapa de registradores (endereçamento por palavra, a partir de MY_WORD_ADDRESS)
--   +0  CTRL    escrita/leitura  bit0 = enable, bit1 = irq enable
--   +1  DATA    escrita          amostra de 16 bits (gera push na FIFO)
--   +2  STATUS  leitura          bit0 = empty, bit1 = full, bit2 = underrun,
--                                bits 15..8 = level da FIFO
--                                (ler o STATUS limpa o underrun)
--   +3  DIV     escrita/leitura  divisor do tick (fs = clk / DIV), 16 bits

entity dac_bus is
    generic(
        MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
        MY_WORD_ADDRESS   : unsigned(15 downto 0)        := x"0030";
        DADDRESS_BUS_SIZE : integer := 32;
        FIFO_SIZE         : integer := 16
    );
    port(
        clk           : in  std_logic;
        rst           : in  std_logic;


        daddress      : in  unsigned(DADDRESS_BUS_SIZE-1 downto 0);
        ddata_w       : in  std_logic_vector(31 downto 0);
        ddata_r       : out std_logic_vector(31 downto 0);
        d_we          : in  std_logic;  --! Write signal
        d_rd          : in  std_logic;  --! Read signal
        dcsel         : in  std_logic_vector(1 downto 0);
  
        dmask         : in  std_logic_vector(3 downto 0);

 
        dac_interrupt : out std_logic_vector(1 downto 0);


        dac_out       : out std_logic
    );
end entity dac_bus;

architecture rtl of dac_bus is

    constant IRQ_LIMIAR : integer := FIFO_SIZE / 4;

    -- registradores do barramento
    signal ctrl_reg   : std_logic_vector(1 downto 0);
    signal div_reg    : std_logic_vector(15 downto 0);
    signal underrun   : std_logic;

    -- FIFO
    signal push       : std_logic;
    signal fifo_din   : std_logic_vector(15 downto 0);
    signal fifo_dout  : std_logic_vector(15 downto 0);
    signal fifo_empty : std_logic;
    signal fifo_full  : std_logic;
    signal fifo_level : integer range 0 to FIFO_SIZE;

    -- tick de amostragem
    signal tick_s     : std_logic;
    signal tick_d     : std_logic;

    -- leitura do STATUS
    signal status_rd  : std_logic;
    signal status_v   : std_logic_vector(31 downto 0);

begin

    ---------------------------------------------------------------
    -- Blocos internos
    ---------------------------------------------------------------
    fifo_u : entity work.fifo
        generic map (
            FIFO_SIZE => FIFO_SIZE,
            DATA_SIZE => 16
        )
        port map (
            clk   => clk,
            rst   => rst,
            push  => push,
            din   => fifo_din,
            pop   => tick_s,
            dout  => fifo_dout,
            empty => fifo_empty,
            full  => fifo_full,
            level => fifo_level
        );

    tick_u : entity work.tick
        generic map (W => 16)
        port map (
            clk     => clk,
            rst     => rst,
            div     => div_reg,
            en      => ctrl_reg(0),
            tick_fs => tick_s
        );

    mod_u : entity work.dac
        generic map (N => 16)
        port map (
            clk     => clk,
            rst     => rst,
            sample  => fifo_dout,
            tick_fs => tick_d,
            bit_out => dac_out
        );

    ---------------------------------------------------------------
    -- Atraso de 1 clock do tick
    ---------------------------------------------------------------
    tick_d_p : process(clk, rst)
    begin
        if rst = '1' then
            tick_d <= '0';
        elsif rising_edge(clk) then
            tick_d <= tick_s;
        end if;
    end process tick_d_p;

    ---------------------------------------------------------------
    -- Escrita nos registradores
    ---------------------------------------------------------------
    write_p : process(clk, rst)
    begin
        if rst = '1' then
            ctrl_reg <= (others => '0');
            div_reg  <= (others => '0');
            fifo_din <= (others => '0');
            push     <= '0';
        elsif rising_edge(clk) then
            push <= '0';
            if (d_we = '1') and (dcsel = MY_CHIPSELECT) then
                if daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0000") then       -- CTRL
                    ctrl_reg <= ddata_w(1 downto 0);
                elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0001") then    -- DATA
                    fifo_din <= ddata_w(15 downto 0);
                    push     <= '1';
                elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0003") then    -- DIV
                    div_reg  <= ddata_w(15 downto 0);
                end if;
            end if;
        end if;
    end process write_p;

    ---------------------------------------------------------------
    -- Leitura (registrada, como no adc_bus)
    ---------------------------------------------------------------
    status_v <= x"0000" & std_logic_vector(to_unsigned(fifo_level, 8)) & "00000" & underrun & fifo_full & fifo_empty;

    read_p : process(clk, rst)
    begin
        if rst = '1' then
            ddata_r <= (others => '0');
        elsif rising_edge(clk) then
            if (d_rd = '1') and (dcsel = MY_CHIPSELECT) then
                if daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0000") then       -- CTRL
                    ddata_r <= x"0000000" & "00" & ctrl_reg;
                elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0002") then    -- STATUS
                    ddata_r <= status_v;
                elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0003") then    -- DIV
                    ddata_r <= x"0000" & div_reg;
                else                                                              -- DATA e outros
                    ddata_r <= (others => '0');
                end if;
            end if;
        end if;
    end process read_p;

    ---------------------------------------------------------------
    -- Underrun: tick com a FIFO vazia. Ler o STATUS limpa o flag.
    ---------------------------------------------------------------
    status_rd <= '1' when (d_rd = '1') and (dcsel = MY_CHIPSELECT) and (daddress(15 downto 0) = (MY_WORD_ADDRESS + x"0002")) else '0';

    underrun_p : process(clk, rst)
    begin
        if rst = '1' then
            underrun <= '0';
        elsif rising_edge(clk) then
            if (tick_s = '1') and (fifo_empty = '1') then
                underrun <= '1';
            elsif status_rd = '1' then
                underrun <= '0';
            end if;
        end if;
    end process underrun_p;

    ---------------------------------------------------------------
    -- Interrupção por nível: FIFO com poucas amostras pede mais
    ---------------------------------------------------------------
    interrupt_p : process(clk, rst)
    begin
        if rst = '1' then
            dac_interrupt <= (others => '0');
        elsif rising_edge(clk) then
            dac_interrupt(1) <= '0';
            if (ctrl_reg(1) = '1') and (ctrl_reg(0) = '1') and (fifo_level < IRQ_LIMIAR) then
                dac_interrupt(0) <= '1';
            else
                dac_interrupt(0) <= '0';
            end if;
        end if;
    end process interrupt_p;

end architecture rtl;