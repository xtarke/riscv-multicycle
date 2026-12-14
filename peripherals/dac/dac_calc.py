#!/usr/bin/env python3
"""
dac_calc.py - calculadora de configuração do DAC PDM (dac_bus) e do filtro RC de saída.

Dado o clock do modulador, a taxa de amostragem, a frequência do sinal e o filtro RC,
mostra: DIV, fc, ganho/fase do filtro, degraus da amostragem, ripple do PDM e o valor de
amplitude (dac_wave_set_amplitude) que entrega a tensão desejada na saída do filtro.

Exemplos (a partir da pasta peripherals/dac):
    python3 dac_calc.py --fs 2000 --fsig 100 --r 1000 --c 100e-9
    python3 dac_calc.py --fs 1000 --fsig 3 --fc 300 --c 100e-9 --vpp 2.0
    python3 dac_calc.py --clk 1e6 --fs 100000 --fsig 10000 --r 1000 --c 4.7e-9 --stages 2

As regras de ripple e de amplitude foram obtidas por simulação do modulador (veja o README).
Valem para 1 bit/1ª ordem, Vdd = 3,3 V, e são estimativas de pior caso.
"""
import argparse
import math

VDD = 3.3
FORMAS = {            # fator k: Vpp na saída do DAC = k * Vdd * amp / 32768
    "seno":      0.9,     # tabela de seno escalada em 90 % (dac_wave.c)
    "quadrada":  1.0,
    "triangular": 1.0,    # com a correção p <<= 1 no dac_wave.c
    "dente-de-serra": 1.0,
}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--clk", type=float, default=1e6, help="clock do modulador em Hz (DAC_CLK_HZ). Padrão: 1e6")
    ap.add_argument("--fs", type=float, required=True, help="taxa de amostragem desejada em Hz")
    ap.add_argument("--fsig", type=float, required=True, help="frequência do sinal (fundamental) em Hz")
    ap.add_argument("--r", type=float, help="resistor do filtro em ohms")
    ap.add_argument("--c", type=float, required=True, help="capacitor do filtro em farads (ex.: 100e-9)")
    ap.add_argument("--fc", type=float, help="frequência de corte desejada em Hz (calcula o R)")
    ap.add_argument("--stages", type=int, default=1, help="estágios RC iguais em cascata, com buffer entre eles")
    ap.add_argument("--vpp", type=float, help="tensão pico a pico desejada na SAÍDA do filtro, em volts")
    a = ap.parse_args()

    if a.r is None and a.fc is None:
        ap.error("informe --r ou --fc")
    r = a.r if a.r is not None else 1.0 / (2 * math.pi * a.fc * a.c)
    fc = 1.0 / (2 * math.pi * r * a.c)

    # --- sistema ---
    div = max(2, round(a.clk / a.fs))
    fs = a.clk / div
    erro_fs = (fs / a.fs - 1) * 100
    fsig_real = a.fsig * fs / a.fs      # o firmware usa o fs nominal na conta da fase
    print(f"Modulador  : clk = {a.clk/1e6:g} MHz  ->  DIV = {div}  ->  fs real = {fs:,.1f} Hz"
          f"  (erro de fs {erro_fs:+.2f} %)")
    if abs(erro_fs) > 0.1:
        print(f"  ! DIV não é exato: o sinal sai em {fsig_real:,.2f} Hz em vez de {a.fsig:g} Hz."
              f" Prefira fs que divida {a.clk:g} exatamente.")
    print(f"Amostras   : {fs/a.fsig:.1f} por período do sinal"
          + ("  ! menos de 10: a forma de onda fica muito 'quebrada'" if fs / a.fsig < 10 else ""))
    if a.fsig >= fs / 2:
        print("  ! fsig deve ser menor que fs/2 (Nyquist)")

    # --- filtro ---
    n = a.stages
    h = lambda f: (1 / math.sqrt(1 + (f / fc) ** 2)) ** n
    fase = -n * math.degrees(math.atan(fsig_real / fc))
    zoh = 1.0 if fsig_real == 0 else math.sin(math.pi * fsig_real / fs) / (math.pi * fsig_real / fs)
    g_sig = h(fsig_real) * zoh
    f_img = fs - fsig_real
    print(f"\nFiltro RC  : R = {r:,.1f} ohm, C = {a.c*1e9:g} nF, {n} estágio(s)  ->  fc = {fc:,.1f} Hz")
    print(f"No sinal   : ganho = {g_sig:.3f} ({20*math.log10(g_sig):+.1f} dB), fase = {fase:.1f} graus"
          f"  (inclui a queda do segurador de ordem zero, sinc = {zoh:.3f})")
    print(f"1ª imagem  : {f_img:,.0f} Hz atenuada por {h(f_img):.3f} ({20*math.log10(h(f_img)):.1f} dB)"
          f"  <- é o que gera os degraus na saída")

    # ripple do PDM, pior caso para filtro de 1 estágio: pp ~ Vdd/(R*C*clk)
    ripple1 = VDD / (r * a.c * a.clk)
    print(f"Ripple PDM : ~{ripple1*1e3:.1f} mV pico a pico no pior caso (1 estágio; "
          f"= Vdd/(R*C*clk), o passo do capacitor em UM clock)"
          + ("; com mais estágios cai bem mais" if n > 1 else ""))

    # degraus da amostragem (segurador de ordem zero): passo ~ pi*Vpp*fsig/fs, filtrado na imagem fs-fsig
    vpp_in = (a.vpp / g_sig) if a.vpp else 0.9 * VDD          # Vpp na saída do DAC (antes do filtro)
    vpp_out = a.vpp if a.vpp else vpp_in * g_sig
    degrau_in = math.pi * vpp_in * fsig_real / fs
    degrau_out = degrau_in * h(f_img)
    print(f"Degraus    : ~{degrau_in*1e3:.0f} mV por amostra antes do filtro, ~{degrau_out*1e3:.1f} mV pico a pico"
          f" depois ({100*degrau_out/vpp_out:.2f} % do sinal)")

    # --- recomendações ---
    print("\nChecagens  :")
    ok = True
    fc_min = 3 * fsig_real
    fc_max = 0.02 * a.clk / (2 * math.pi)      # ripple PDM <= 2 % de Vdd com 1 estágio
    if fc < fc_min:
        print(f"  ! fc ({fc:,.0f} Hz) < 3 x fsig ({fc_min:,.0f} Hz): o sinal perde amplitude e ganha atraso"
              f" (ganho {h(fsig_real):.2f}). Compense na amplitude (se houver folga) ou suba fc."); ok = False
    if n == 1 and fc > fc_max:
        print(f"  ! ripple do PDM acima de 2 % de Vdd (fc {fc:,.0f} Hz > clk/314 = {fc_max:,.0f} Hz)."
              f" Reduza fc, aumente o clock do modulador ou use filtro de 2ª ordem."); ok = False
    if degrau_out > 0.02 * vpp_out:
        print(f"  ! degraus acima de 2 % do sinal. Aumente fs (mais amostras por período), reduza fc"
              f" ou use mais estágios."); ok = False
    if r < 330:
        print("  ! R muito baixo: o pino do FPGA pode ser sobrecarregado (use R >= 330 ohm)"); ok = False
    if ok:
        print("  ok (sem alertas)")
    if n == 1:
        print(f"  Janela de fc com 1 estágio: {fc_min:,.0f} Hz (3 x fsig) a {fc_max:,.0f} Hz (clk/314)"
              + ("" if fc_min <= fc_max else "  -> vazia: com este clock, 1 estágio não atende essa fsig"))

    # --- amplitude ---
    if a.vpp:
        print(f"\nAmplitude  : para {a.vpp:g} Vpp na saída do filtro (ganho {g_sig:.3f} no fundamental):")
        for nome, k in FORMAS.items():
            amp = a.vpp / g_sig * 32768 / (k * VDD)
            vmax = k * VDD * 32767 / 32768 * g_sig
            aviso = "" if amp <= 32767 else f"  ! acima do máximo, saturaria; máximo na saída = {vmax:.2f} Vpp"
            print(f"  {nome:<15} dac_wave_set_amplitude({min(round(amp), 32767)});{aviso}")
        print("  (para triangular, dente de serra e quadrada a conta usa só o ganho do fundamental)")


if __name__ == "__main__":
    main()
