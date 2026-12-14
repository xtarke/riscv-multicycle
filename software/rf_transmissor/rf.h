/*
 *  @file rf.h
 *
 *  Created on: 30/11/2026
 *      Author: Lucas Martins Wollinger
 *      Instituto Federal de Santa Catarina
 *
 */

#ifndef __RF_H
#define __RF_H

#include <stdint.h>
#include "../_core/utils.h"
#include "../_core/hardware.h"

/* Registradores */
#define RF_DATA     *(&RF_BASE_ADDRESS + 0)  // Write: byte a transmitir        
#define RF_CTRL     *(&RF_BASE_ADDRESS + 1)  // Write: bit 0 = START (pulso)    
#define RF_STATUS   *(&RF_BASE_ADDRESS + 2)  // Read: bit 0 = BUSY (palavra no endereço 0x4000788)

#define RF_CTRL_START   0x1u // bit 0 = START
#define RF_STATUS_BUSY  0x1u // Mascará para comparação com o valor de STATUS atual

void    rf_init(void);
uint8_t rf_busy(void);
void    rf_send(uint8_t byte);   /* espera livre, dispara e retorna */

#endif