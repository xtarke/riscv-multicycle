#ifndef DAC_WAVE_H
#define DAC_WAVE_H

#include <stdint.h>
#include "dac.h"

#define DAC_CLK_HZ          1000000UL       // Confirme com o seu PLL (c0)
#define DAC_SINE_TABLE_SIZE 256

typedef enum {
    WAVE_SINE = 0,
    WAVE_SQUARE,
    WAVE_TRIANGLE,
    WAVE_SAW
} wave_type_t;

// Inicializa o DAC com a taxa de amostragem desejada (fs)
void dac_wave_init(uint32_t fs_hz);

// Define tipo de onda e frequência
void dac_wave_set(wave_type_t type, uint32_t freq_hz);

// Define amplitude (0 a 32767). Padrão = 29490 (~90%)
void dac_wave_set_amplitude(uint16_t amp);

// Gera e envia a próxima amostra (chamar no loop principal)
void dac_wave_process(void);

// Funções de conveniência
void dac_sine(uint32_t freq_hz);
void dac_square(uint32_t freq_hz);
void dac_triangle(uint32_t freq_hz);
void dac_saw(uint32_t freq_hz);

#endif // DAC_WAVE_H