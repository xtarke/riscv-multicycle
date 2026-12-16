#ifndef __BUZZER_H
#define __BUZZER_H

#include <stdint.h>
#include "../_core/hardware.h"

/* Registradores do buzzer_softcore.vhd */
#define BUZZER_MUSICA   *(&BUZZER_BASE_ADDRESS)       /* +0: 0 = parado, 1 = Imperial, 2 = Jingle */
#define BUZZER_VOLUME   *(&BUZZER_BASE_ADDRESS + 1)   /* +1: 0 a 7 */
#define BUZZER_DISPLAY  *(&BUZZER_BASE_ADDRESS + 2)   /* +2: 0 = apagado, 1 = Imperial, 2 = Jingle */

/* Musicas */
#define PARADO    0
#define IMPERIAL  1
#define JINGLE    2

void buzzer_play(uint32_t musica);
void buzzer_volume(uint32_t volume);
void buzzer_stop(void);
void buzzer_display(uint32_t musica);

#endif