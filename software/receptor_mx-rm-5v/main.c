#include <stdint.h>
#include "../_core/utils.h"
#include "../_core/hardware.h"
#include "mx_rm_5v.h"

int main(void){
    uint8_t byte_recebido;
    
    while(1){
        byte_recebido = mx_rm_5v_read();
        SEGMENTS_BASE_ADDRESS = byte_recebido;

        delay_(100);
    }
    return 0;
}