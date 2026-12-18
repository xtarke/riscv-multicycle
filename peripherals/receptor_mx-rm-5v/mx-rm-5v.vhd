library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mx_rm_5v is
    generic(
        -- coisas para integração com softcore (peguei do projeto sqrt)
        MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
        MY_WORD_ADDRESS   : unsigned(15 downto 0)        := x"0210";
        DADDRESS_BUS_SIZE : integer                      := 32;
        -- Parametros para contagem de amostras
        SAMPLE_CYCLES     : integer                      := 50; -- 50 us por amostra (clk = 1 MHz)
        LOW_MIN           : integer                      := 5; -- 250 us
        LOW_MAX           : integer                      := 9; -- 450 us
        HIGH_MIN          : integer                      := 19; -- 950 us
        HIGH_MAX          : integer                      := 23; -- 1150 us
        TOFF_SAMPLES      : integer                      := 36 -- 1800 us (>= 5T = 1750 us)
    );
    port(
        clk      : in  std_logic;
        rst      : in  std_logic;
        data     : in  std_logic;       -- Entrada do modulo
        data_out : out std_logic_vector(7 downto 0)             := (others => '0');
        -- Barramento do processador
        daddress : in  unsigned(DADDRESS_BUS_SIZE - 1 downto 0) := (others => '0');
        ddata_w  : in  std_logic_vector(31 downto 0)            := (others => '0');
        ddata_r  : out std_logic_vector(31 downto 0);
        d_we     : in  std_logic                                := '0';
        d_rd     : in  std_logic                                := '0';
        dcsel    : in  std_logic_vector(1 downto 0)             := "00";
        dmask    : in  std_logic_vector(3 downto 0)             := "0000"
    );
end entity mx_rm_5v;

architecture RTL of mx_rm_5v is

    type   state_t is (IDLE, BIT_HIGH, BIT_LOW, BIT_INVALIDO, SEND);
    signal state   : state_t := IDLE;

    -- Parametros para gerar as amostras
    signal sample_cnt  : integer range 0 to SAMPLE_CYCLES - 1 := 0;
    signal sample_tick : std_logic                            := '0';

    -- Contadores de amostras em nivel alto e baixo
    signal cnt_high : integer range 0 to HIGH_MAX + 1 := 0;
    signal cnt_low  : integer range 0 to TOFF_SAMPLES := 0;

    -- Montagem do byte recebido (MSB) e registrador de saida
    signal rx_byte      : std_logic_vector(7 downto 0) := (others => '0');
    signal bit_cnt      : integer range 0 to 7         := 0;
    signal data_out_reg : std_logic_vector(7 downto 0) := (others => '0');

begin

    data_out <= data_out_reg;

    tick_gen : process(clk, rst)
    begin
        if rst = '1' then
            sample_cnt  <= 0;
            sample_tick <= '0';
        elsif rising_edge(clk) then
            if sample_cnt = SAMPLE_CYCLES - 1 then
                sample_cnt  <= 0;
                sample_tick <= '1';
            else
                sample_cnt  <= sample_cnt + 1;
                sample_tick <= '0';
            end if;
        end if;
    end process;

    fsm : process(clk, rst)
    begin
        if rst = '1' then
            state        <= IDLE;
            cnt_high     <= 0;
            cnt_low      <= 0;
            rx_byte      <= (others => '0');
            bit_cnt      <= 0;
            data_out_reg <= (others => '0');

        elsif rising_edge(clk) then
            case state is
                when IDLE =>
                    if sample_tick = '1' then
                        if data = '1' then
                            cnt_low <= 0;
                            if cnt_high >= HIGH_MAX then
                                state <= BIT_INVALIDO;
                            else
                                cnt_high <= cnt_high + 1;
                            end if;
                        elsif data = '0' and cnt_high > 0 then
                            if (cnt_high >= LOW_MIN) and (cnt_high <= LOW_MAX) then
                                state <= BIT_LOW;
                            elsif (cnt_high >= HIGH_MIN) and (cnt_high <= HIGH_MAX) then
                                state <= BIT_HIGH;
                            else
                                state <= BIT_INVALIDO;
                            end if;
                            cnt_high <= 0;
                        else
                            if bit_cnt > 0 then
                                if cnt_low >= TOFF_SAMPLES - 1 then
                                    bit_cnt <= 0;
                                    rx_byte <= (others => '0');
                                    cnt_low <= 0;
                                else
                                    cnt_low <= cnt_low + 1;
                                end if;
                            end if;
                        end if;
                    end if;
                when BIT_HIGH =>
                    rx_byte(7 - bit_cnt) <= '1';
                    if bit_cnt = 7 then
                        state <= SEND;
                    else
                        bit_cnt <= bit_cnt + 1;
                        state   <= IDLE;
                    end if;
                when BIT_LOW =>
                    rx_byte(7 - bit_cnt) <= '0';
                    if bit_cnt = 7 then
                        state <= SEND;
                    else
                        bit_cnt <= bit_cnt + 1;
                        state   <= IDLE;
                    end if;
                when BIT_INVALIDO =>
                    bit_cnt  <= 0;
                    rx_byte  <= (others => '0');
                    cnt_high <= 0;
                    cnt_low  <= 0;
                    if data = '0' then
                        state <= IDLE;
                    end if;
                when SEND =>
                    data_out_reg <= rx_byte;
                    rx_byte      <= (others => '0');
                    bit_cnt      <= 0;
                    state        <= IDLE;
            end case;
        end if;
    end process;

    -- Leitura pelo software
    bus_read : process(clk, rst)
    begin
        if rst = '1' then
            ddata_r <= (others => '0');
        elsif rising_edge(clk) then
            --ddata_r <= (others => '0');
            if (d_rd = '1') and (dcsel = MY_CHIPSELECT) then
                if daddress(15 downto 0) = MY_WORD_ADDRESS then
                    ddata_r <= (31 downto 8 => '0') & data_out_reg;
                --else
                    --ddata_r <= (others => '0');
                end if;
            end if;
        end if;
    end process;

end architecture RTL;
