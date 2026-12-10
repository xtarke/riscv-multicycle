/**
 * @file  led_pwm.c
 * @brief HAL do periferico led_pwm.
 */
#include "led_pwm.h"

/* Liga o periferico (mantem o modo atual). */
void ledpwm_enable(void){
    LED_PWM->CTRL = LED_PWM->CTRL | LED_PWM_CTRL_EN;
}

/* Desliga todas as saidas. Os duties ficam guardados nos registradores. */
void ledpwm_disable(void){
    LED_PWM->CTRL = LED_PWM->CTRL & ~LED_PWM_CTRL_EN;
}

/* Define o brilho de um LED (0..9). Entra em vigor no proximo periodo PWM. */
void ledpwm_set(uint8_t led, uint8_t duty){
    if (led < LED_PWM_N_CHANNELS)
        LED_PWM->DUTY[led] = duty;
}

/* Liga/desliga a animacao "barrinha" em hardware (fsm da Giovanna). */
void ledpwm_auto(uint8_t on, uint8_t regressao){
    uint32_t ctrl = LED_PWM->CTRL & LED_PWM_CTRL_EN;
    if (on)        ctrl |= LED_PWM_CTRL_AUTO;
    if (regressao) ctrl |= LED_PWM_CTRL_REGR;
    LED_PWM->CTRL = ctrl;
}
