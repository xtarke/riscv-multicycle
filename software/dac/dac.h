/*
 * dac.h
 *
 * Driver do DAC sigma-delta (dac_bus.vhd).
 * -----------------------------------------
 */

#ifndef __DAC_H
#define __DAC_H

#include <stdint.h>
#include "../_core/hardware.h"

typedef struct
{
	_IO32 ctrl;    // +0  bit0 = enable, bit1 = irq enable
	_IO32 data;    // +1  escrita: amostra de 16 bits (push na FIFO)
	_IO32 status;  // +2  bit0 empty, bit1 full, bit2 underrun, bits 15..8 level
	_IO32 div;     // +3  fs = clk / div
} DAC_TYPE;


#define DAC ((DAC_TYPE *) &DAC_BASE_ADDRESS)

#define DAC_CTRL_EN       (1u << 0)
#define DAC_CTRL_IRQ_EN   (1u << 1)

#define DAC_STATUS_EMPTY  (1u << 0)
#define DAC_STATUS_FULL   (1u << 1)
#define DAC_STATUS_UNDER  (1u << 2)

void     dac_init(uint32_t div);        // configura fs = clk/div e liga o DAC
void     dac_write(uint16_t sample);    // espera vaga na FIFO e escreve a amostra
uint32_t dac_level(void);               // quantas amostras há na FIFO
uint32_t dac_underrun(void);            // 1 se houve underrun (a leitura limpa o flag)

#endif //__DAC_H
