#include "buzzer.h"

/* Escolhe a musica: PARADO, IMPERIAL ou JINGLE */
void buzzer_play(uint32_t musica)
{
    BUZZER_MUSICA = musica;
}

/* Ajusta o volume: 0 (mudo) a 7 (maximo) */
void buzzer_volume(uint32_t volume)
{
    if (volume > 7)
        volume = 7;

    BUZZER_VOLUME = volume;
}

/* Para a musica */
void buzzer_stop(void)
{
    BUZZER_MUSICA = PARADO;
}

/* Escolhe o que aparece no display: PARADO, IMPERIAL ou JINGLE */
void buzzer_display(uint32_t musica)
{
    if (musica > 2)
        musica = PARADO;

    BUZZER_DISPLAY = musica;
}