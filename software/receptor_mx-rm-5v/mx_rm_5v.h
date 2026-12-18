#ifndef MX_RM_5V_H
#define MX_RM_5V_H

#include <stdint.h>
#include "../_core/hardware.h"

#define MX_RM_5V_DATA (*(&MX_RM_5V_BASE_ADDRESS))

uint8_t mx_rm_5v_read(void);

#endif