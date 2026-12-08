//---------------------------------------------------
// IFSC
//Projeto Final - Sofia e Ueslei, com atualização de Beatriz Magalhães (07/12/26)
// Periférico de Raiz Quadrada
//---------------------------------------------------

#include <stdint.h>

#include "../_core/utils.h"
#include "../_core/hardware.h"
#include "raiz.h"
// Converte um valor decimal de 0 a 999 para três dígitos
// no formato usado pelos displays de 7 segmentos
uint32_t converte_display(uint32_t valor)
{
    uint32_t centena;
    uint32_t dezena;
    uint32_t unidade;

    centena = valor / 100;
    dezena  = (valor / 10) % 10;
    unidade = valor % 10;

    return (centena << 8) | (dezena << 4) | unidade;
}

int main(void)
{
    uint32_t valor; // NAO USO MAIS
    uint32_t entrada; // VALOR DAS CHAVES
    uint32_t saida; // RESULTADO OU RESTO
    uint32_t display; //VALOR ENVIADO AOS DISPLAYS
while (1)
{
    // Lê SW0 até SW8
    entrada = IONBUS_BASE_ADDRESS & 0x1FF;

    // Envia a entrada para o periférico de raiz
    SQRT_INPUT = entrada;

    // KEY0 solto -> resultado
    // KEY0 pressionado -> resto
    if ((IONBUS_BASE_ADDRESS & (1 << 10)) == 0)
    {
        saida = raiz_get_remainder();
    }
    else
    {
        saida = raiz_get_result();
    }

    // Coloca a entrada nos 3 displays da esquerda
    // e resultado/resto nos 3 displays da direita
    display = (converte_display(entrada) << 12)
            |  converte_display(saida);

    // Envia tudo para os 6 displays
    SEGMENTS_BASE_ADDRESS = display;
}

    return 0;
}