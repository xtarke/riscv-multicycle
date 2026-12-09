#include "mx_rm_5v.h"

uint8_t mx_rm_5v_read(void)
{
    return (uint8_t)(MX_RM_5V_DATA & 0xFF);
}