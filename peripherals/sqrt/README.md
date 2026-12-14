## Periférico de Raiz Quadrada

Este projeto implementa um periférico capaz de calcular a raiz quadrada inteira de um número utilizando a megafunction `ALTSQRT` do Quartus. O valor de entrada é definido pelas chaves da placa, lido pelo softcore e escrito no periférico de raiz quadrada através do barramento de dados. O resultado ou o resto da operação é exibido nos displays de sete segmentos da FPGA.

## Código

As chaves físicas da FPGA definem um valor entre 0 e 511. Esse valor é lido pelo softcore através do GPIO e, no `main.c`, é escrito no periférico através de `SQRT_INPUT`. No arquivo `raiz.vhd`, o valor enviado pelo softcore é recebido através de `ddata_w` e armazenado no registrador input_softcore. Esse valor é então enviado ao módulo `sqrt`, responsável pelo cálculo da raiz quadrada inteira e do resto utilizando o `ALTSQRT`.

Os valores obtidos satisfazem a relação:

$$
\text{entrada} = \text{resultado}^2 + \text{resto}
$$

Por exemplo, para uma entrada igual a 26:

$$
\sqrt{26} \approx 5{,}10
$$

Logo:

$$
\text{resultado} = 5
$$

$$
\text{resto} = 26 - 5^2 = 1
$$

Portanto:

$$
26 = 5^2 + 1
$$

## Simulação

Foi elaborada uma simulação no ModelSim, antes da integração do periférico à síntese, para verificar se o arquivo `raiz.vhd` realizava corretamente o cálculo da raiz quadrada e do resto.

<img width="1193" height="106" alt="image" src="https://github.com/user-attachments/assets/e3e3d0b8-9457-4648-a6cb-51dbe8a8320d" />

## Fluxograma do periférico

O fluxograma apresenta a integração entre o hardware e o software. 
<div align="center">
<img width="1583" height="993" alt="image" src="https://github.com/user-attachments/assets/b1618ac0-676a-472c-bb9a-c88adb739700" />
</div>

## Funcionamento na FPGA

Na placa, as chaves `SW0`–`SW8` representam o número de entrada em binário e `SW9` sendo o reset. Assim, a configuração `000000100` corresponde ao valor 4.Esse valor é lido pelo softcore através do GPIO e escrito no periférico de raiz quadrada. Como $\sqrt{4} = 2$, o display apresenta o número 2.

O botão `KEY0` permite alternar a informação exibida. O valor de entrada definido pelas chaves `SW0`–`SW8` é apresentado nos três displays da esquerda. Com o botão solto, os displays mostram o resultado da raiz quadrada. Enquanto o botão estiver pressionado, mostram o resto da operação para a entrada 4, sendo que o resto é zero, pois $4 = 2^2 + 0$.

Os valores são organizados pelo main.c para exibição decimal nos displays de sete segmentos. Ligando todas as chaves de entrada, o valor de entrada é 511:

$$
\sqrt{511} \approx 22{,}6 \implies \text{resultado} = 22, \quad \text{resto} = 511 - 22^2 = 27
$$

Nesse caso, os displays apresentam 511 como entrada e 22 como resultado ou 27 como resto, de acordo com o estado do botão `KEY0`.

