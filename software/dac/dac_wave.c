#include "dac_wave.h"

// Tabela de seno 256 pontos
// Gerada com: round(32768 + 29490 * sin(2*pi*i/256))
static const uint16_t sine_table[DAC_SINE_TABLE_SIZE] = {
    32768, 33492, 34215, 34937, 35659, 36378, 37095, 37810,
    38521, 39229, 39933, 40633, 41328, 42018, 42703, 43381,
    44053, 44719, 45377, 46027, 46669, 47304, 47929, 48545,
    49152, 49749, 50335, 50911, 51476, 52030, 52572, 53103,
    53621, 54126, 54619, 55098, 55564, 56016, 56455, 56879,
    57288, 57683, 58062, 58427, 58776, 59109, 59427, 59728,
    60013, 60282, 60534, 60770, 60988, 61190, 61374, 61541,
    61691, 61824, 61939, 62036, 62116, 62178, 62222, 62249,
    62258, 62249, 62222, 62178, 62116, 62036, 61939, 61824,
    61691, 61541, 61374, 61190, 60988, 60770, 60534, 60282,
    60013, 59728, 59427, 59109, 58776, 58427, 58062, 57683,
    57288, 56879, 56455, 56016, 55564, 55098, 54619, 54126,
    53621, 53103, 52572, 52030, 51476, 50911, 50335, 49749,
    49152, 48545, 47929, 47304, 46669, 46027, 45377, 44719,
    44053, 43381, 42703, 42018, 41328, 40633, 39933, 39229,
    38521, 37810, 37095, 36378, 35659, 34937, 34215, 33492,
    32768, 32044, 31321, 30599, 29877, 29158, 28441, 27726,
    27015, 26307, 25603, 24903, 24208, 23518, 22833, 22155,
    21483, 20817, 20159, 19509, 18867, 18232, 17607, 16991,
    16384, 15787, 15201, 14625, 14060, 13506, 12964, 12433,
    11915, 11410, 10917, 10438,  9972,  9520,  9081,  8657,
     8248,  7853,  7474,  7109,  6760,  6427,  6109,  5808,
     5523,  5254,  5002,  4766,  4548,  4346,  4162,  3995,
     3845,  3712,  3597,  3500,  3420,  3358,  3314,  3287,
     3278,  3287,  3314,  3358,  3420,  3500,  3597,  3712,
     3845,  3995,  4162,  4346,  4548,  4766,  5002,  5254,
     5523,  5808,  6109,  6427,  6760,  7109,  7474,  7853,
     8248,  8657,  9081,  9520,  9972, 10438, 10917, 11410,
    11915, 12433, 12964, 13506, 14060, 14625, 15201, 15787,
    16384, 16991, 17607, 18232, 18867, 19509, 20159, 20817,
    21483, 22155, 22833, 23518, 24208, 24903, 25603, 26307,
    27015, 27726, 28441, 29158, 29877, 30599, 31321, 32044
};

// ===================== Estado interno =====================
static uint32_t     phase     = 0;
static uint32_t     phase_inc = 0;
static uint32_t     fs        = 8000;
static wave_type_t  wave      = WAVE_SINE;
static uint16_t     amplitude = 29490;      // ~90%

// ===================== Implementação =====================

void dac_wave_init(uint32_t fs_hz)
{
    if (fs_hz < 100)   fs_hz = 100;
    if (fs_hz > 100000) fs_hz = 100000;

    fs = fs_hz;

    uint32_t div = DAC_CLK_HZ / fs_hz;
    if (div < 2) div = 2;

    dac_init(div);
}

void dac_wave_set_amplitude(uint16_t amp)
{
    if (amp > 32767) amp = 32767;
    amplitude = amp;
}

void dac_wave_set(wave_type_t type, uint32_t freq_hz)
{
    wave = type;

    // phase_inc = (freq * 2^32) / fs
    uint64_t temp = ((uint64_t)freq_hz << 32) / fs;
    phase_inc = (uint32_t)temp;
}

void dac_wave_process(void)
{
    phase += phase_inc;

    uint16_t sample;
    uint32_t idx = (phase >> 24) & 0xFF;   // 8 bits → índice 0..255

    switch (wave)
    {
        case WAVE_SINE:
            // Escala a tabela de acordo com a amplitude atual
            sample = (uint16_t)(32768 + ((int32_t)(sine_table[idx] - 32768) * amplitude) / 32768);
            break;

        case WAVE_SQUARE:
            sample = (phase & 0x80000000UL) ? (32768 + amplitude) : (32768 - amplitude);
            break;

        case WAVE_TRIANGLE:
        {
            uint32_t p = phase >> 16;               // 16 bits
            if (p & 0x8000)
                p = 0xFFFF - p;
            p <<= 1;                                // 0..32767 -> 0..65534 (excursao completa)
            sample = (uint16_t)(32768 + ((int32_t)(p - 32768) * amplitude) / 32768);
            break;
        }

        case WAVE_SAW:
            sample = (uint16_t)(32768 + ((int32_t)((phase >> 16) - 32768) * amplitude) / 32768);
            break;

        default:
            sample = 32768;
            break;
    }

    dac_write(sample);
}

// ===================== Funções de conveniência =====================

void dac_sine(uint32_t freq_hz)
{
    dac_wave_set(WAVE_SINE, freq_hz);
}

void dac_square(uint32_t freq_hz)
{
    dac_wave_set(WAVE_SQUARE, freq_hz);
}

void dac_triangle(uint32_t freq_hz)
{
    dac_wave_set(WAVE_TRIANGLE, freq_hz);
}

void dac_saw(uint32_t freq_hz)
{
    dac_wave_set(WAVE_SAW, freq_hz);
}