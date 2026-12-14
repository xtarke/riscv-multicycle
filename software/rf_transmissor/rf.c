/*
 *  @file rf.c
 *
 *  Created on: 01/12/2026
 *      Author: Lucas Martins Wollinger
 *      Instituto Federal de Santa Catarina
 *
 */

#include "rf.h"

/*
 * Diagrama de tempo da transmissão
 * Escala: 1 caractere = 1T = 350 us
 *
 * Símbolos:  bit 0 = -___  (1T alto, 3T baixo)
 *            bit 1 = ---_  (3T alto, 1T baixo)
 *
 * Momento            | busy | Estado    | O que acontece
 * ------------------ | ---- | --------- | -----------------------------------
 * Antes do envio     |  0   | IDLE      | Livre, tx = 0
 * Escreve START      |  1   | BIT_H/L   | DATA b7, b6, ... até b0 (MSB primeiro)
 * Fim dos bits       |  1   | TOFF      | Silêncio de 5T, tx = 0
 * Depois do TOFF     |  0   | IDLE      | Livre para um novo rf_send()
 *
 * Tempo total por byte: 32T (bits) + 5T (TOFF) = 37T = 12,95 ms
 */

void rf_init(void) {
    RF_CTRL = 0;
    RF_DATA = 0;
}

uint8_t rf_busy(void) {
    /* Lê o registrador de status do RF. O bit 0 é o BUSY:
     *   1 = transmitindo (ou no silêncio TOFF)
     *   0 = livre para um novo envio
     */
    uint32_t status = RF_STATUS;

    if (status & RF_STATUS_BUSY) {
        return 1; // ocupado
    }
    else {
        return 0; // livre
    }
}

void rf_send(uint8_t byte) {
    while (rf_busy()); /* espera acabar o frame anterior (inclui o TOFF) */

    RF_DATA = byte;          /* o dado precisa estar estável antes do start */
    RF_CTRL = RF_CTRL_START; /* o wrapper converte esta escrita em pulso de 1 clock */
}