"""Sons da invocação de classe, sintetizados (nada de áudio de outro jogo). Ver docs/icones.md, "Invocação".

  inicio.ogg     o círculo se abre: sopro + duas cordas graves da lira
  acumulo.ogg    2,2 s de energia subindo
  impacto.ogg    a invocação: pancada grave + estilhaço
  revela_<raridade>.ogg   lira em modo dórico; mais notas, coro e grave quanto mais rara

O trovão do Zeus é o que o jogo já usa (rbxassetid://9126099928).
Uso (numpy e scipy num venv, ffmpeg no PATH):  python -I tools/sons/invocacao.py pasta_de_saida
"""
import os
import subprocess
import sys

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 44100
rng = np.random.default_rng(7)
DORICO = [0, 2, 3, 5, 7, 9, 10]


def hz(grau, base=146.83):  # ré dórico
    o, g = divmod(grau, 7)
    return base * 2 ** (o + DORICO[g] / 12)


def tempo(s):
    return np.arange(int(s * SR)) / SR


def corda(f, dur=2.2, brilho=0.5):
    """Corda dedilhada (Karplus-Strong): laço de atraso com média."""
    n = int(SR / f - 0.5)
    x = np.zeros(int(dur * SR))
    e = rng.uniform(-1, 1, n)
    x[:n] = lfilter([brilho], [1, brilho - 1], e)
    a = np.zeros(n + 2)
    a[0], a[n], a[n + 1] = 1, -0.4985, -0.4985
    y = lfilter([1], a, x)
    return y / np.abs(y).max() * np.minimum(1, (dur - tempo(dur)) / 0.3)


def ruido_banda(s, lo, hi):
    return sosfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), rng.normal(0, 1, int(s * SR)))


def soma(dur, partes):
    m = np.zeros(int(dur * SR))
    for t0, g, x in partes:
        i = int(t0 * SR)
        x = x[:len(m) - i]
        m[i:i + len(x)] += x * g
    return m


def sala(x, cauda=1.6, mistura=0.3):
    """Eco de templo de pedra: estéreo, cada lado com o seu ruído."""
    t = tempo(cauda)
    lados = []
    for _ in range(2):
        ir = rng.normal(0, 1, len(t)) * np.exp(-t * 4.2 / cauda)
        ir = sosfilt(butter(1, 4200, fs=SR, output="sos"), ir)
        ir /= np.sqrt((ir ** 2).sum())
        lados.append(np.concatenate([x, np.zeros(len(t) - 1)]) + fftconvolve(x, ir) * mistura)
    return np.stack(lados, 1)


def salvar(x, caminho, pico=0.85):
    n = int(0.25 * SR)
    x[-n:] *= np.linspace(1, 0, n)[:, None]
    x = np.tanh(x / np.abs(x).max() * 1.2)
    x *= pico / np.abs(x).max()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", caminho], input=x.astype("<f4").tobytes(), check=True)


def inicio():
    t = tempo(1.0)
    sopro = ruido_banda(1.0, 300, 1800) * np.sin(np.pi * t / 1.0) ** 2
    return sala(soma(1.4, [(0, .12, sopro), (.05, .5, corda(hz(-7), 1.3, .3)), (.2, .4, corda(hz(-3), 1.2, .3))]), 1.2, .35)


def acumulo():
    d = 2.2
    t = tempo(d)
    k = t / d
    fase = 2 * np.pi * np.cumsum(70 * 2 ** (k ** 1.5 * 2.2)) / SR
    tom = (np.sin(fase) + .5 * np.sin(fase * 1.5 + .3) + .3 * np.sin(fase * 2.01)) * k ** 1.2
    pulso = 1 - .45 * (.5 + .5 * np.cos(2 * np.pi * np.cumsum(4 + 12 * k ** 2) / SR))
    ar = (ruido_banda(d, 250, 900) * (1 - k) + ruido_banda(d, 1200, 5200) * k) * k ** 1.8
    brilhos = [(d * (i / 26) ** .6, .05 + .1 * i / 26, corda(hz(14 + int(rng.integers(0, 10))), .5, .8)) for i in range(25)]
    x = soma(d, [(0, .5, tom * pulso), (0, .3, ar * pulso)] + brilhos)
    return sala(x, .8, .2)


def impacto():
    t = tempo(1.8)
    grave = np.sin(2 * np.pi * np.cumsum(38 + 95 * np.exp(-t * 16)) / SR) * np.exp(-t * 3.4)
    estalo = ruido_banda(.5, 900, 7000) * np.exp(-tempo(.5) * 16)
    corpo = ruido_banda(1.2, 80, 420) * np.exp(-tempo(1.2) * 5)
    bronze = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * (2 + i)) / (i + 1.5) for i, f in enumerate((196, 311, 467, 688, 1013)))
    return sala(soma(1.8, [(0, 1, grave), (0, .35, estalo), (0, .5, corpo), (0, .12, bronze)]), 1.6, .3)


def coro(notas, dur):
    t = tempo(dur)
    x = np.zeros_like(t)
    for f in notas:
        for des in (-.004, 0, .005):
            vib = 1 + .003 * np.sin(2 * np.pi * (5 + des * 90) * t)
            ph = 2 * np.pi * np.cumsum(f * (1 + des) * vib) / SR
            x += sum(np.sin(ph * h) * a for h, a in ((1, 1), (2, .5), (3, .32), (4, .12)))
    return x / np.abs(x).max() * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** .7


# raridade: (graus da lira, espaço entre notas, grave, coro)
REVELA = {
    "comum": ([0, 4], .13, 0, None),
    "rara": ([0, 4, 7], .11, 0, None),
    "epica": ([0, 2, 4, 7], .10, .35, None),
    "lendaria": ([0, 4, 7, 9, 11, 14], .085, .45, [0, 4]),
    "mitica": ([-2, 1, 5, 7, 8, 12, 14], .08, .7, [-7, -3, 1]),
    "god": ([0, 2, 4, 7, 9, 11, 14, 16, 18, 21], .07, .8, [0, 4, 7, 9]),
    "dev": ([21, 18, 15, 12, 9, 6, 3, 0], .075, 1.0, [-14, -10, -7, -5]),
}


def revela(q):
    graus, passo, grave, voz = REVELA[q]
    dur = 1.5 + passo * len(graus) + (1.4 if voz else 0)
    ps = [(i * passo, .55, corda(hz(g), 1.8, .55)) for i, g in enumerate(graus)]
    ps += [(len(graus) * passo, .35, corda(hz(g), 1.8, .5)) for g in graus[-3:]]  # o acorde do fim
    if grave:
        t = tempo(1.4)
        ps.append((0, grave, np.sin(2 * np.pi * np.cumsum(46 + 60 * np.exp(-t * 12)) / SR) * np.exp(-t * 3)))
    if voz:
        ps.append((.1, .42, coro([hz(g) for g in voz], dur - .1)))
    return sala(soma(dur, ps), 1.8, .38)


def main():
    saida = sys.argv[1]
    os.makedirs(saida, exist_ok=True)
    p = lambda n: os.path.join(saida, n + ".ogg")  # noqa: E731
    for f in (inicio, acumulo, impacto):
        salvar(f(), p(f.__name__))
    for q in REVELA:
        salvar(revela(q), p("revela_" + q))
    print("ok")


if __name__ == "__main__":
    main()
