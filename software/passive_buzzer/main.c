#include "buzzer.h"
#include "../gpio/gpio.h"

int main(void)
{
    uint32_t chaves;
    uint32_t volume;
    uint32_t display;

    while (1) {
        /* Lê as chaves */
        chaves = INBUS;

        /* Volume nas chaves SW8, SW7 e SW6 */
        volume = (chaves >> 6) & 0x7;
        buzzer_volume(volume);
        
        /* Seleção da música */
       if (chaves & 0x1) {
            buzzer_play(IMPERIAL);
            buzzer_display(IMPERIAL);
        }
        else if (chaves & 0x2) {
            buzzer_play(JINGLE);
            buzzer_display(JINGLE);
        }
        else {
            buzzer_stop();
            buzzer_display(PARADO);
        }
    }

    return 0;
}

