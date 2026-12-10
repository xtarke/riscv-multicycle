-------------------------------------------------------------------------------
--! @file   led_pwm.vhd
--! @brief  Periferico PWM de 10 canais mapeado no barramento do RISC-V.
--!         Evolucao do projeto leds_pwm (Giovanna Liz Souza, PLD 2025.2).
--! Autor:  Mateus Fontana Tatim (PLD 2026.2, 12/2026)
--!
--! Hierarquia:
--!   led_pwm                    <- registradores + decodificacao de endereco
--!   |-- divisor_clock (pwm)    <- pulso 'tick' do contador PWM
--!   |-- divisor_clock (anim)   <- pulso 'step' da animacao (modo automatico)
--!   |-- fsm                    <- animacao "barrinha" original (modo AUTO)
--!   '-- pwm_gen                <- contador 8 bits + 10x pwm_channel (FSM)
--!
--! Mapa de registradores (offset em palavras a partir de MY_WORD_ADDRESS):
--!   0..9  DUTY0..DUTY9  R/W  bits [7:0]: brilho do canal n (0..255)
--!   10    CTRL          R/W  bit 0: EN   (1 = periferico ligado)
--!                            bit 1: AUTO (1 = animacao da fsm nos LEDs 0..3)
--!                            bit 2: REGR (sentido da animacao: 0 progride,
--!                                         1 regride)
--!
--! f_pwm = f_clk / (PWM_DIV * 256). Com clk = 1 MHz e PWM_DIV = 1: ~3,9 kHz.
--! Passo da animacao = ANIM_DIV ciclos (500_000 a 1 MHz = 0,5 s).
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity led_pwm is
    generic (
        MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
        MY_WORD_ADDRESS   : unsigned(15 downto 0)        := x"0320";
        DADDRESS_BUS_SIZE : integer  := 32;
        N_CHANNELS        : positive := 10;
        PWM_DIV           : positive := 1;
        ANIM_DIV          : positive := 500_000
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;

        -- Barramento de dados do core
        daddress : in  unsigned(DADDRESS_BUS_SIZE - 1 downto 0);
        ddata_w  : in  std_logic_vector(31 downto 0);
        ddata_r  : out std_logic_vector(31 downto 0);
        d_we     : in  std_logic;
        d_rd     : in  std_logic;
        dcsel    : in  std_logic_vector(1 downto 0);
        dmask    : in  std_logic_vector(3 downto 0);  

        -- Saidas para os LEDs
        pwm_out  : out std_logic_vector(N_CHANNELS - 1 downto 0)
    );
end entity led_pwm;

architecture RTL of led_pwm is

    constant CTRL_OFFSET : natural := N_CHANNELS;

    type duty_array_t is array (0 to N_CHANNELS - 1) of std_logic_vector(7 downto 0);
    signal duty_reg  : duty_array_t;              -- duties escritos pelo software
    signal en        : std_logic;                 -- CTRL bit 0
    signal auto      : std_logic;                 -- CTRL bit 1
    signal regr      : std_logic;                 -- CTRL bit 2

    signal tick      : std_logic;                 -- avanca o contador PWM
    signal step      : std_logic;                 -- avanca a animacao
    signal fsm_duty  : std_logic_vector(31 downto 0);  -- duties da fsm (LEDs 0..3)
    signal duties    : std_logic_vector(8 * N_CHANNELS - 1 downto 0);

    signal offset    : unsigned(15 downto 0);     -- palavra acessada no slot

begin

    offset <= daddress(15 downto 0) - MY_WORD_ADDRESS;

    ---------------------------------------------------------------------------
    -- Escrita nos registradores
    ---------------------------------------------------------------------------
    write_regs : process(clk, rst)
    begin
        if rst = '1' then
            duty_reg <= (others => (others => '0'));
            en       <= '0';
            auto     <= '0';
            regr     <= '0';
        elsif rising_edge(clk) then
            if d_we = '1' and dcsel = MY_CHIPSELECT then
                if offset < N_CHANNELS then
                    duty_reg(to_integer(offset)) <= ddata_w(7 downto 0);
                elsif offset = CTRL_OFFSET then
                    en   <= ddata_w(0);
                    auto <= ddata_w(1);
                    regr <= ddata_w(2);
                end if;
            end if;
        end if;
    end process write_regs;

    ---------------------------------------------------------------------------
    -- Leitura dos registradores (mesmo padrao do gpio: ddata_r registrado)
    ---------------------------------------------------------------------------
    read_regs : process(clk, rst)
    begin
        if rst = '1' then
            ddata_r <= (others => '0');
        elsif rising_edge(clk) then
            if d_rd = '1' and dcsel = MY_CHIPSELECT then
                ddata_r <= (others => '0');
                if offset < N_CHANNELS then
                    ddata_r(7 downto 0) <= duty_reg(to_integer(offset));
                elsif offset = CTRL_OFFSET then
                    ddata_r(2 downto 0) <= regr & auto & en;
                end if;
            end if;
        end if;
    end process read_regs;

    ---------------------------------------------------------------------------
    -- Bases de tempo (divisor_clock da Giovanna, agora como clock enable)
    ---------------------------------------------------------------------------
    div_pwm : entity work.divisor_clock
        generic map (DIVISAO => PWM_DIV)
        port map (
            clock => clk, 
            reset => rst, 
            enable => en, 
            enable_out => tick);

    div_anim : entity work.divisor_clock
        generic map (DIVISAO => ANIM_DIV)
        port map (
            clock => clk, 
            reset => rst, 
            enable => auto, 
            enable_out => step);

    ---------------------------------------------------------------------------
    -- Animacao original (modo automatico)
    ---------------------------------------------------------------------------
    animacao : entity work.fsm
        port map (
            clk        => clk,
            rst        => rst,
            enable     => auto,
            step       => step,
            progr_regr => regr,
            duties     => fsm_duty
        );

    ---------------------------------------------------------------------------
    -- Selecao: AUTO = 1 -> fsm nos LEDs 0..3, demais apagados
    --          AUTO = 0 -> duties escritos pelo software
    ---------------------------------------------------------------------------
    sel : for n in 0 to N_CHANNELS - 1 generate
        auto_ch : if n < 4 generate
            duties(8 * n + 7 downto 8 * n) <= fsm_duty(8 * n + 7 downto 8 * n)
                                              when auto = '1' else duty_reg(n);
        end generate auto_ch;
        soft_ch : if n >= 4 generate
            duties(8 * n + 7 downto 8 * n) <= (others => '0')
                                              when auto = '1' else duty_reg(n);
        end generate soft_ch;
    end generate sel;

    ---------------------------------------------------------------------------
    -- Gerador PWM (pwm_gen da Giovanna, agora programavel e com N canais)
    ---------------------------------------------------------------------------
    gerador : entity work.pwm_gen
        generic map (N_CHANNELS => N_CHANNELS)
        port map (
            clock  => clk,
            reset  => rst,
            en     => en,
            tick   => tick,
            duties => duties,
            pwm    => pwm_out
        );

end architecture RTL;
