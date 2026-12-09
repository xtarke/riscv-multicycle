--------------------------------------------------------------------------------
-- Arquivo: song_rom.vhd
-- Author: Amanda Fragoso Franceschini
-- Descrição: Memória ROM com as músicas (Imperial March & Jingle Bells)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity song_rom is
    port(
        clk      : in  std_logic;
        endereco : in  unsigned(4 downto 0); -- bit 4 = musica (0 = Imperial, 1 = Jingle)
        we       : in  std_logic;       -- precisa existir para o Quartus inferir a memoria
        data_in  : in  std_logic_vector(13 downto 0);
        q        : out std_logic_vector(13 downto 0) --saida

    );
end entity song_rom;

architecture RTL of song_rom is

    subtype word_t   is std_logic_vector(13 downto 0);
    type    memory_t is array (natural range <>) of word_t; -- tamanho variado, usado com 16 (musica) e 32 (memoria)

    -- codigo de cada nota (4 bits); o reprodutor converte o codigo na frequencia
    constant NOTE_C4  : integer := 1;
    constant NOTE_D4  : integer := 2;
    constant NOTE_E4  : integer := 3;
    constant NOTE_F4  : integer := 4;
    constant NOTE_G4  : integer := 5;
    constant NOTE_A4  : integer := 6;
    constant NOTE_Bb4 : integer := 7;
    constant NOTE_Eb4 : integer := 8;

    --une a nota (4 bits) com a sua duracao em ms (10 bits)
    function note(code : integer; duration_ms : integer) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(code, 4)) & std_logic_vector(to_unsigned(duration_ms, 10));
    end function;

    --fim da musica
    constant FIM : word_t := (others => '0');

    --16 posicoes por musica
    constant MAX_LEN : integer := 16;
    subtype  t_song  is memory_t(0 to MAX_LEN - 1);

    --1. MARCHA IMPERIAL (9 notas)
    constant SONG_IMP : t_song := (
        note(NOTE_G4, 500),
        note(NOTE_G4, 500),
        note(NOTE_G4, 500),
        note(NOTE_Eb4, 350),
        note(NOTE_Bb4, 150),
        note(NOTE_G4, 500),
        note(NOTE_Eb4, 350),
        note(NOTE_Bb4, 150),
        note(NOTE_G4, 1000),
        others => FIM
    );

    -- 2. JINGLE BELLS (11 notas)
    constant SONG_JINGLE : t_song := (
        note(NOTE_E4, 300),
        note(NOTE_E4, 300),
        note(NOTE_E4, 600),
        note(NOTE_E4, 300),
        note(NOTE_E4, 300),
        note(NOTE_E4, 600),
        note(NOTE_E4, 300),
        note(NOTE_G4, 300),
        note(NOTE_C4, 300),
        note(NOTE_D4, 300),
        note(NOTE_E4, 900),
        others => FIM
    );

    --memoria com as 2 musicas: Imperial nos enderecos 0 a 15, Jingle nos 16 a 31
    signal rom : memory_t(0 to 2 * MAX_LEN - 1) := SONG_IMP & SONG_JINGLE;

begin
    process(clk)
    begin
        if (rising_edge(clk)) then
            if we = '1' then            -- funciona como ROM
                rom(to_integer(endereco)) <= data_in; -- escreve o data_in na posicao do endereco
            end if;
            q <= rom(to_integer(endereco));
        end if;
    end process;
end architecture RTL;
