/**
 * @file  led_pwm.h
 * @brief HAL do periferico led_pwm (10 canais PWM para os LEDs da DE10-Lite).
 *
 * Mapa de registradores (palavras de 32 bits a partir de LED_PWM_BASE_ADDRESS):
 *   DUTY[0..9]  brilho de cada LED, bits [7:0] (0 = apagado, 255 = maximo)
 *   CTRL        bit 0 EN, bit 1 AUTO (animacao em hardware), bit 2 REGR

 
 *
 */
#ifndef __LED_PWM_H
#define __LED_PWM_H

#include <stdint.h>
#include "../_core/hardware.h"

#ifndef LED_PWM_BASE_ADDRESS
#define LED_PWM_BASE_ADDRESS (*(_IO32 *) (PERIPH_BASE + 0x32*16*4))
#endif

#define LED_PWM_N_CHANNELS 10

typedef struct {
    _IO32 DUTY[LED_PWM_N_CHANNELS];   /* offsets 0..9 */
    _IO32 CTRL;                       /* offset 10    */
} LED_PWM_TYPE;

#define LED_PWM ((LED_PWM_TYPE *) &LED_PWM_BASE_ADDRESS)

#define LED_PWM_CTRL_EN    (1U << 0)
#define LED_PWM_CTRL_AUTO  (1U << 1)
#define LED_PWM_CTRL_REGR  (1U << 2)

void    ledpwm_enable(void);
void    ledpwm_disable(void);
void    ledpwm_set(uint8_t led, uint8_t duty);
void    ledpwm_auto(uint8_t on, uint8_t regressao);

#endif
