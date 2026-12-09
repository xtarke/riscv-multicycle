--------------------------------------------------------------------------------
-- Arquivo: buzzer_rom.vhd
-- Author: Amanda Fragoso Franceschini (baseado no buzzer.vhd de Sarah Bararua)
-- Descrição: Reprodutor de música que lê as notas da memória ROM (song_rom)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity buzzer_rom is
    generic(
        CLK_FREQ : integer := 50_000_000
    );
    port(
        clk         : in  std_logic;
        sw_imperial : in  std_logic;    -- SW0
        sw_jingle   : in  std_logic;    -- SW1
        wave_out    : out std_logic     --- saída do buzzer
    );
end entity buzzer_rom;

architecture rtl of buzzer_rom is

    -- frequências das notas

    constant NOTE_C4  : integer := 261;
    constant NOTE_D4  : integer := 294;
    constant NOTE_E4  : integer := 330;
    constant NOTE_F4  : integer := 349;
    constant NOTE_G4  : integer := 392;
    constant NOTE_A4  : integer := 440;
    constant NOTE_Bb4 : integer := 466;
    constant NOTE_Eb4 : integer := 311;

    -- Calculo dos Toggles (Clock / Freq / 2)
    function calc_tog(freq : integer) return integer is
    begin
        return (CLK_FREQ / freq) / 2;
    end function;

    --estrutura da nota

    type t_note is record
        half_period : integer;          --- frequencia da nota
        duration_ms : integer;          ---- quanto tempo dura
    end record;

    --tamanho máximo das músicas 
    constant MAX_LEN : integer := 16;

    --sinais de controle 

    signal note_idx : integer range 0 to MAX_LEN - 1 := 0; --- nota atual
    signal cnt_tone : integer                        := 0; --- contador para gerar frequencia
    signal cnt_time : integer                        := 0; --- duracao da nota em ms
    signal ms_tick  : integer                        := 0; --- divisor declock para ms
    signal wave_reg : std_logic                      := '0'; --- registrador da onda de saida

    --sinais da ROM
    signal music        : std_logic;    --- bit 4 do endereco
    signal endereco     : unsigned(4 downto 0); --- musica & note_idx
    signal q            : std_logic_vector(13 downto 0); --- palavra lida: 
    signal current_note : t_note;       --- nota atual

begin
    -- escolha da musica, a Imperial tem prioridade
    music    <= '1' when (sw_imperial = '0' and sw_jingle = '1') else
                '0';
    endereco <= music & to_unsigned(note_idx, 4);

    -- memoria com as musicas: we em '0', entao so e lida 
    song_rom_inst : entity work.song_rom
        port map(
            clk      => clk,
            endereco => endereco,
            we       => '0',
            data_in  => (others => '0'),
            q        => q
        );

    process(q)
    begin
        current_note.duration_ms <= to_integer(unsigned(q(9 downto 0)));
        case q(13 downto 10) is
            when "0001" =>
                current_note.half_period <= calc_tog(NOTE_C4);
            when "0010" =>
                current_note.half_period <= calc_tog(NOTE_D4);
            when "0011" =>
                current_note.half_period <= calc_tog(NOTE_E4);
            when "0100" =>
                current_note.half_period <= calc_tog(NOTE_F4);
            when "0101" =>
                current_note.half_period <= calc_tog(NOTE_G4);
            when "0110" =>
                current_note.half_period <= calc_tog(NOTE_A4);
            when "0111" =>
                current_note.half_period <= calc_tog(NOTE_Bb4);
            when "1000" =>
                current_note.half_period <= calc_tog(NOTE_Eb4);
            when others =>
                current_note.half_period <= 0; --silencio
        end case;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then

            if sw_imperial = '0' and sw_jingle = '0' then
                note_idx <= 0;
                cnt_time <= 0;
                cnt_tone <= 0;
                wave_reg <= '0';
            else
                --gerador de Tom 
                if current_note.half_period > 0 then
                    if cnt_tone >= current_note.half_period then
                        cnt_tone <= 0;
                        wave_reg <= not wave_reg;
                    else
                        cnt_tone <= cnt_tone + 1;
                    end if;
                else
                    wave_reg <= '0';    -- silêncio se for fim da música
                end if;

                ---  Controle de Tempo 
                if ms_tick >= (CLK_FREQ / 1000) - 1 then
                    ms_tick <= 0;

                    -- Se a duração for 0, é fim da música ou padding
                    if current_note.duration_ms > 0 then
                        if cnt_time >= current_note.duration_ms then
                            cnt_time <= 0;

                            if note_idx < MAX_LEN - 1 then
                                note_idx <= note_idx + 1;
                            else
                                note_idx <= 0; -- Loop reinicia a musica
                            end if;
                            cnt_tone <= 0;
                        else
                            cnt_time <= cnt_time + 1;
                        end if;
                    else
                        -- Se chegou numa nota vazia, volta pro começo
                        note_idx <= 0;
                    end if;
                else
                    ms_tick <= ms_tick + 1;
                end if;
            end if;
        end if;
    end process;
    wave_out <= wave_reg;

end architecture rtl;
