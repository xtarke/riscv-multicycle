#include "../_core/hardware.h"  
#include "dac_wave.h"

int main(void)
{
    dac_wave_init(2000);

    dac_wave_set_amplitude(32767);
    // dac_sine(100);
    // dac_saw(100);
    // dac_square(100);
    dac_triangle(100);

    while (1)
    {
        dac_wave_process();
    }

    return 0;
}