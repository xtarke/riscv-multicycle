/*
 * dac.c
 *
 * Driver do DAC sigma-delta (dac_bus.vhd).
 * -----------------------------------------
 */
#include "../_core/hardware.h"
#include "dac.h"

// Configura o divisor (fs = clk / div) e liga o DAC.
void dac_init(uint32_t div)
{
	DAC->div  = div;
	DAC->ctrl = DAC_CTRL_EN;
}

// Escreve uma amostra de 16 bits (0 a 65535, offset binário).
void dac_write(uint16_t sample)
{
	while (DAC->status & DAC_STATUS_FULL);
	DAC->data = sample;
}

// Nível atual da FIFO (bits 15..8 do STATUS).
uint32_t dac_level(void)
{
	return (DAC->status >> 8) & 0xFF;
}

// Retorna 1 se houve underrun desde a última leitura do STATUS.
uint32_t dac_underrun(void)
{
	uint32_t st = DAC->status;
	return (st & DAC_STATUS_UNDER) ? 1 : 0;
}
