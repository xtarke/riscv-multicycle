--------------------------------------------------------------------------------
-- Arquivo: buzzer_softcore.vhd
-- Author: Amanda Fragoso Franceschini
-- Descrição: Periférico do buzzer no barramento do RISC-V
--            (registradores: +0 música, +1 volume, +2 display)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity buzzer_softcore is
	generic(
		--! Chip selec
		MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
		MY_WORD_ADDRESS   : unsigned(15 downto 0)        := x"0160"; -- posicao 22 (x"16") + registrador
		DADDRESS_BUS_SIZE : integer                      := 32
	);

	port(
		clk      : in  std_logic;
		rst      : in  std_logic;
		-- Core data bus signals
		daddress : in  unsigned(DADDRESS_BUS_SIZE - 1 downto 0);
		ddata_w  : in  std_logic_vector(31 downto 0);
		ddata_r  : out std_logic_vector(31 downto 0);
		d_we     : in  std_logic;       --escreve
		d_rd     : in  std_logic;       --le
		dcsel    : in  std_logic_vector(1 downto 0); --! Chip select 
		-- ToDo: Module should mask bytes (Word, half word and byte access)
		dmask    : in  std_logic_vector(3 downto 0); --! Byte enable mask

		-- hardware input/output signals
		wave_out : out std_logic;       -- saida para o buzzer (ARDUINO_IO(8))
		display  : out std_logic_vector(47 downto 0) -- saida para os displays HEX5 a HEX0
	);
end entity buzzer_softcore;

architecture RTL of buzzer_softcore is
	signal music         : std_logic_vector(1 downto 0);
	signal volume        : std_logic_vector(2 downto 0);
	signal sw_imperial   : std_logic;
	signal sw_jingle     : std_logic;
	signal buzzer_out    : std_logic;
	signal disp          : std_logic_vector(1 downto 0);
	signal disp_imperial : std_logic;
	signal disp_jingle   : std_logic;

begin
	-- Input register --leitura
	process(clk, rst)
	begin
		if rst = '1' then
			ddata_r <= (others => '0');
		else
			if rising_edge(clk) then
				if (d_rd = '1') and (dcsel = MY_CHIPSELECT) then
					if daddress(15 downto 0) = MY_WORD_ADDRESS then
						ddata_r(1 downto 0) <= music;
					elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + 1) then
						ddata_r(2 downto 0) <= volume;
					elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + 2) then
						ddata_r(1 downto 0) <= disp;

					end if;
				end if;
			end if;
		end if;
	end process;

	-- Output register  -- escrita
	process(clk, rst)
	begin
		if rst = '1' then
			music  <= (others => '0');
			volume <= (others => '0');
			disp   <= (others => '0');
		else
			if rising_edge(clk) then
				if (d_we = '1') and (dcsel = MY_CHIPSELECT) then
					if daddress(15 downto 0) = (MY_WORD_ADDRESS) then
						music <= (ddata_w(1 downto 0));
					elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + 1) then
						volume <= (ddata_w(2 downto 0));
					elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + 2) then
						disp <= (ddata_w(1 downto 0));

					end if;

				end if;
			end if;
		end if;
	end process;
	-- o registrador music faz o papel das chaves da versao original

	sw_imperial <= '1' when music = "01" else
	               '0';
	sw_jingle   <= '1' when music = "10" else
	               '0';

	-- reprodutor com ROM 
	buzzer_rom_inst : entity work.buzzer_rom
		generic map(
			CLK_FREQ => 1_000_000
		)
		port map(
			clk         => clk,
			sw_imperial => sw_imperial,
			sw_jingle   => sw_jingle,
			wave_out    => buzzer_out
		);

	-- controle de volume
	buzzer_vol_inst : entity work.buzzer_vol
		port map(
			clk      => clk,
			rst      => rst,
			wave_in  => buzzer_out,
			volume   => unsigned(volume),
			wave_out => wave_out
		);

	-- o registrador disp escolhe o texto do display (independente da musica)
	disp_imperial <= '1' when disp = "01" else
	                 '0';
	disp_jingle   <= '1' when disp = "10" else
	                 '0';

	buzzer_display_inst : entity work.buzzer_display
		port map(
			sw_imperial => disp_imperial,
			sw_jingle   => disp_jingle,
			display     => display
		);

end architecture RTL;
