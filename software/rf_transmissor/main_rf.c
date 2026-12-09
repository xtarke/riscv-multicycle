/*
 *  @file main_rf.c
 *
 *  Created on: 02/12/2026
 *      Author: Lucas Martins Wollinger
 *      Instituto Federal de Santa Catarina
 *
 *  Envia o byte 0xXX repetidamente pelo transmissor RF 433 MHz.
 */

#include "_core/utils.h"
#include "_core/hardware.h"
#include "rf.h"

int main(void)
{
	rf_init();
	uint8_t byte = 0x34;

	while (1) {
		if (rf_busy() == 0) {
			rf_send(byte);
		}
		delay_(10000);
	}

	return 0;
}