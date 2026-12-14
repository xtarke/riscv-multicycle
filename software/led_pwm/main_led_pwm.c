/**
 *
 * O software so configura o periferico; quem gera as ondas e a animacao e
 * o hardware (fsm da Giovanna + pwm_gen).
 *
 * Modos (KEY0 alterna):
 *   0 auto   : animacao "barrinha" da Giovanna rodando em hardware
 *              (CTRL.AUTO = 1). SW0 inverte o sentido (CTRL.REGR).
 *   1 manual : o software escreve os brilhos 10/30/60/90% nos registradores
 * 
 *
 * Placa (DE10-Lite):
 *   LEDR9..0 -> saidas PWM     KEY0 -> troca o modo (gpio, bit 4)
 *   SW0      -> sentido (gpio, bit 0)   HEX0 -> modo atual
 *   SW9      -> reset
 */
#include <stdint.h>
#include "../_core/utils.h"
#include "../_core/hardware.h"
#include "../gpio/gpio.h"
#include "led_pwm.h"

#define IN_SW0   (1U << 0)
#define IN_KEY0  (1U << 4)

enum { MODO_AUTO, MODO_MANUAL };

static void entra_modo(uint8_t modo, uint32_t entradas){
    if (modo == MODO_AUTO)
        ledpwm_auto(1, entradas & IN_SW0);   /* animacao em hardware */
    else
        ledpwm_auto(0, 0);                   /* duties escritos pelo C */
    SEGMENTS_BASE_ADDRESS = modo;            /* HEX0 mostra o modo */
}

int main(void){
    uint8_t  modo = MODO_AUTO;
    uint32_t entradas = INBUS;
    uint32_t anterior = entradas;

    /* brilhos usados no modo manual: os mesmos 10/30/60/90% da Giovanna */
    ledpwm_set(0, 26);
    ledpwm_set(1, 77);
    ledpwm_set(2, 153);
    ledpwm_set(3, 230);

    ledpwm_enable();
    entra_modo(modo, entradas);

    while (1){
        entradas = INBUS;

        /* borda de subida do KEY0 (o top ja inverte o botao) */
        if ((entradas & IN_KEY0) && !(anterior & IN_KEY0)){
            modo = (modo == MODO_AUTO) ? MODO_MANUAL : MODO_AUTO;
            entra_modo(modo, entradas);
        }

        /* SW0 muda o sentido da animacao a qualquer momento */
        if (modo == MODO_AUTO && ((entradas ^ anterior) & IN_SW0))
            ledpwm_auto(1, entradas & IN_SW0);

        anterior = entradas;
        delay_(1000);   /* ~10 ms: filtra o repique do botao */
    }

    return 0;
}
