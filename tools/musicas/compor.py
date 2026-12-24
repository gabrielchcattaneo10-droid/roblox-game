"""MÚSICAS ORIGINAIS do OLYMPUS, sintetizadas do zero (nenhuma gravação, amostra ou melodia de terceiros).
  python tools/musicas/compor.py assets/musicas        (precisa de numpy e ffmpeg)
Cada faixa termina onde começa: dá para repetir sem emenda."""
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

R = 44100
saida = Path(sys.argv[1])
rng = np.random.default_rng(7)
tempo = lambda s: np.arange(int(s * R)) / R
hz = lambda n: 440 * 2 ** ((n - 69) / 12)


def filtro(x, baixo=None, alto=None, ordem=2):
    """passa-baixa em 'alto' e passa-alta em 'baixo', pela FFT"""
    f = np.fft.rfftfreq(len(x), 1 / R)
    g = np.ones_like(f)
    if alto:
        g /= np.sqrt(1 + (f / alto) ** (2 * ordem))
    if baixo:
        g *= 1 - 1 / np.sqrt(1 + (f / baixo) ** (2 * ordem))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def env(n, a, d):
    """ataque linear em a s e queda exponencial com constante d s"""
    t = np.arange(n) / R
    return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) / d)


def borda(x, a=0.01, r=0.05):
    a, r = int(a * R), int(r * R)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r)
    return x


def serra(f, s, det=0.0):
    fase = (f * (1 + det) * tempo(s) + rng.random()) % 1
    return 2 * fase - 1


# ---------------------------------------------------------------- instrumentos
def lira(n, s=2.4, brilho=0.5):
    """corda pinçada (soma de harmônicos que morrem mais rápido quanto mais agudos)"""
    f, t = hz(n), tempo(s)
    x = np.zeros_like(t)
    for k in range(1, 14):
        fk = f * k * np.sqrt(1 + 0.00025 * k * k)
        if fk > 15000:
            break
        x += np.sin(2 * np.pi * fk * t) * abs(np.sin(np.pi * k * 0.21)) / k ** (1.5 - brilho * 0.5) * np.exp(-t * (1.1 + 0.55 * k * (f / 300) ** 0.4))
    x += filtro(rng.standard_normal(len(t)), 1200, 5000) * np.exp(-t * 160) * 0.12
    return borda(x, 0.002, 0.2) * 0.5


def metais(n, s, brilho=1.0):
    """naipe: serras levemente desafinadas, com o filtro abrindo no ataque"""
    x = sum(serra(hz(n), s, d) for d in (-0.004, -0.0015, 0.002, 0.0045)) / 4
    grave, agudo = filtro(x, 60, 500), filtro(x, 60, 2300 * brilho)
    t = tempo(s)
    abre = np.minimum(t / 0.09, 1) * (0.55 + 0.45 * np.exp(-t / 0.5))
    return borda(grave * (1 - abre) + agudo * abre, 0.03, min(0.18, s / 3)) * 0.6


def coro(n, s, vogal=((620, 90), (1080, 110), (2600, 180))):
    """vozes 'ah': serras com vibrato passando por três formantes"""
    t = tempo(s)
    x = np.zeros_like(t)
    for d in (-0.006, -0.002, 0.003, 0.007):
        vib = 1 + 0.005 * np.sin(2 * np.pi * (4.6 + d * 60) * t + rng.random() * 6) * np.minimum(t, 1)
        x += 2 * ((np.cumsum(hz(n) * (1 + d) * vib) / R + rng.random()) % 1) - 1
    f = np.fft.rfftfreq(len(x), 1 / R)
    g = sum(np.exp(-0.5 * ((f - c) / w) ** 2) * p for (c, w), p in zip(vogal, (1, 0.6, 0.22))) + 0.12 * np.exp(-f / 500)
    return borda(np.fft.irfft(np.fft.rfft(x) * g, len(x)), min(0.35, s / 4), min(0.5, s / 3)) * 0.7


def almofada(n, s):
    t = tempo(s)
    x = sum(np.sin(2 * np.pi * hz(n) * m * (1 + d) * t + rng.random() * 6) * p for m, p in ((1, 1), (2, 0.35), (3, 0.12)) for d in (-0.0018, 0.0016))
    return borda(x, min(1.2, s / 3), min(1.4, s / 3)) * 0.22


def tambor(f=62, s=0.9, pele=0.35):
    t = tempo(s)
    x = np.sin(2 * np.pi * (f * t + f * 0.09 * (1 - np.exp(-t * 28)))) * np.exp(-t * 5.5)
    x += np.sin(2 * np.pi * f * 1.59 * t) * np.exp(-t * 11) * 0.35
    return borda(x + filtro(rng.standard_normal(len(t)), 200, 2600) * np.exp(-t * 38) * pele, 0.001, 0.1)


def bumbo(s=0.42, f=47):
    t = tempo(s)
    x = np.sin(2 * np.pi * (f * t + 5.2 * (1 - np.exp(-t * 34)))) * np.exp(-t * 7)
    return borda(np.tanh(x * 2.2) * 0.8 + filtro(rng.standard_normal(len(t)), 2500) * np.exp(-t * 320) * 0.3, 0.0005, 0.05)


def palma(s=0.3):
    t = tempo(s)
    e = sum(np.exp(-np.maximum(t - d, 0) * 210) * (t >= d) for d in (0, 0.011, 0.022)) + np.exp(-np.maximum(t - 0.03, 0) * 20) * (t >= 0.03) * 0.8
    return filtro(rng.standard_normal(len(t)), 800, 5200) * e * 0.55


def prato(s=0.06):
    t = tempo(s)
    return filtro(rng.standard_normal(len(t)), 7500, 14000) * np.exp(-t * 70) * 0.5


def estouro(s=2.6):
    t = tempo(s)
    return filtro(rng.standard_normal(len(t)), 3000, 11000) * np.exp(-t * 2) * 0.35


def bigorna(n=86, s=1.0):
    t = tempo(s)
    x = sum(np.sin(2 * np.pi * hz(n) * r * t) * p * np.exp(-t * q) for r, p, q in ((1, 1, 6), (1.48, 0.7, 8), (2.09, 0.6, 11), (3.42, 0.4, 18), (5.1, 0.25, 30)))
    return borda(x, 0.001, 0.1) * 0.35


def sino(n, s=0.34):
    """cincerro: duas ondas quadradas"""
    t, f = tempo(s), hz(n)
    x = np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.483 * t)) * 0.6
    return borda(filtro(x, 350, 3800) * np.exp(-t * 11), 0.001, 0.04) * 0.42


def grave808(n, s):
    t = tempo(s)
    x = np.sin(2 * np.pi * (hz(n) * t + 1.6 * (1 - np.exp(-t * 40))))
    return borda(np.tanh(x * 2.6) * 0.75 * np.exp(-t * 1.1), 0.003, 0.06)


# ---------------------------------------------------------------- mesa
class Faixa:
    def __init__(self, bpm, compassos):
        self.b = 60 / bpm
        self.n = int(compassos * 4 * self.b * R)
        self.seco, self.sala = np.zeros((2, self.n)), np.zeros((2, self.n))

    def toca(self, som, batida, vol=1.0, lado=0.0, sala=0.2):
        i = int(batida * self.b * R) % self.n
        ganho = np.array([[np.cos((lado + 1) * np.pi / 4)], [np.sin((lado + 1) * np.pi / 4)]]) * vol
        idx = (i + np.arange(len(som))) % self.n  # o que passa do fim volta no começo: repete sem emenda
        for c in (0, 1):
            np.add.at(self.seco[c], idx, som * ganho[c])
            np.add.at(self.sala[c], idx, som * ganho[c] * sala)

    def fecha(self, nome, cauda=2.4, alvo=-15.0, bombeia=None):
        t = tempo(cauda * 1.6)
        x = self.seco.copy()
        for c in (0, 1):
            ir = filtro(rng.standard_normal(len(t)) * np.exp(-t * 6.9 / cauda), 180, 5200)
            ir /= np.sqrt(np.sum(ir ** 2))
            ir = np.pad(ir, (int(0.02 * R), 0))[: self.n]
            molhado = np.fft.irfft(np.fft.rfft(self.sala[c]) * np.fft.rfft(ir, self.n), self.n)
            x[c] += molhado
        for c in (0, 1):
            x[c] = filtro(x[c], 28, 15000)
        x *= 10 ** (alvo / 20) / np.sqrt(np.mean(x ** 2))
        x = np.tanh(x * 1.05) * 0.94
        pico, rms = np.abs(x).max(), 20 * np.log10(np.sqrt(np.mean(x ** 2)))
        bruto = (np.clip(x, -1, 1).T * 32767).astype("<i2").tobytes()
        destino = saida / f"{nome}.ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", str(destino)], input=bruto, check=True)
        print(nome, f"{self.n / R:.1f} s  pico {pico:.2f}  rms {rms:.1f} dB  {destino.stat().st_size // 1024} KB")


# ---------------------------------------------------------------- 1. MARCHA DOS TITÃS: tambores de guerra e metais (ré frígio)
def marcha():
    f = Faixa(92, 32)
    grave, medio, seco = tambor(52, 1.2), tambor(84, 0.7), tambor(150, 0.35, 0.6)
    acordes = [(38, 50, 57, 62), (39, 51, 55, 63), (36, 48, 55, 60), (38, 50, 57, 65)]
    tema = [(0, 62, 1.5), (1.5, 63, 0.5), (2, 65, 2), (4, 67, 1), (5, 65, 1), (6, 63, 2), (8, 60, 1.5), (9.5, 62, 0.5), (10, 63, 2), (12, 62, 3.5)]
    for c in range(32):
        b, parte = c * 4, c // 8
        for q, v in ((0, 1), (1.5, 0.6), (2, 0.9), (3.5, 0.5)):
            f.toca(grave, b + q, 0.95 * v, 0, 0.35)
        if parte > 0:
            for q in (0.5, 1, 2.5, 3, 3.25):
                f.toca(medio, b + q, 0.45, -0.35, 0.3)
        if parte in (1, 3):
            for q in np.arange(0, 4, 0.5):
                f.toca(seco, b + q, 0.22 if q % 1 else 0.32, 0.4, 0.3)
        ac = acordes[(c // 2) % 4]
        if c % 2 == 0:
            for n in ac[1:]:
                f.toca(coro(n, 8 * f.b * 0.98), b, 0.34 if parte in (0, 2) else 0.26, 0.15 * (n % 3 - 1), 0.5)
            f.toca(metais(ac[0], 8 * f.b * 0.96, 0.6), b, 0.5, 0, 0.2)
        if parte in (1, 3):
            for q in (0, 1.5, 2):
                f.toca(metais(ac[1], 0.42 * f.b * 1.6), b + q, 0.34, -0.2, 0.3)
        if c % 8 == 0:
            f.toca(estouro(), b, 0.7, 0.1, 0.4)
    for bloco in (32, 48, 96, 112):
        for q, n, d in tema:
            f.toca(metais(n, d * f.b * 0.96, 1.2), bloco + q, 0.42, 0.12, 0.4)
            if bloco >= 96:
                f.toca(metais(n + 12, d * f.b * 0.96, 1.0), bloco + q, 0.2, -0.15, 0.4)
    for bloco in (64, 80):
        for q, n, d in tema:
            f.toca(lira(n + 12, 2.2), bloco + q, 0.5, 0.25, 0.5)
    f.fecha("marcha_dos_titas", 2.8)


# ---------------------------------------------------------------- 2. FORJA DE HEFESTO: grave pesado, cincerro e bigorna (dó sustenido menor)
def forja():
    f = Faixa(130, 40)
    k, p, h, big = bumbo(), palma(), prato(), bigorna()
    raiz = [37, 37, 33, 35]
    riff = [(0, 73), (0.75, 73), (1.5, 76), (2, 75), (2.75, 73), (3.5, 71), (4, 73), (4.75, 73), (5.5, 78), (6, 76), (6.75, 75), (7.5, 71)]
    for c in range(40):
        b, parte = c * 4, c // 8
        forte = parte in (1, 2, 4)
        r = raiz[(c // 2) % 4]
        if forte:
            for q in ((0, 0.75, 2.5) if c % 2 == 0 else (0, 1.5, 2.5, 3.25)):
                f.toca(k, b + q, 0.95, 0, 0.03)
                f.toca(grave808(r, 1.1 * f.b), b + q, 0.62, 0, 0.02)
            for q in (1, 3):
                f.toca(p, b + q, 0.7, 0, 0.25)
            for i, q in enumerate(np.arange(0, 4, 0.25 if c % 4 == 3 else 0.5)):
                f.toca(h, b + q, 0.3 if i % 2 else 0.42, 0.3, 0.05)
        else:
            f.toca(k, b, 0.6, 0, 0.1)
            f.toca(grave808(r, 3.6 * f.b), b, 0.38, 0, 0.05)
        f.toca(big, b + 2, 0.42 if forte else 0.55, 0.45, 0.6)
        if c % 4 == 3:
            f.toca(bigorna(81), b + 3.5, 0.4, -0.45, 0.6)
        if c % 2 == 0:
            for n in (r + 24, r + 31):
                f.toca(coro(n, 8 * f.b * 0.98), b, 0.3 if parte != 0 else 0.2, -0.2, 0.4)
            if parte != 0:
                for q, n in riff:
                    if parte != 3 or q < 4:
                        f.toca(sino(n), b + q, 0.36, -0.1, 0.2)
                        f.toca(sino(n - 12), b + q, 0.18, 0.2, 0.2)
        if c % 8 == 0:
            f.toca(estouro(), b, 0.6, 0, 0.3)
    f.fecha("forja_de_hefesto", 1.8, -13.5)


# ---------------------------------------------------------------- 3. LIRA DE APOLO: calma, para descansar entre as séries (mi dórico)
def apolo():
    f = Faixa(76, 32)
    acordes = [(40, 55, 59, 64), (45, 57, 61, 64), (38, 54, 57, 62), (47, 54, 59, 62)]
    melodia = [(0, 76, 2), (2, 78, 1), (3, 79, 1), (4, 81, 3), (7, 79, 1), (8, 78, 2), (10, 74, 2), (12, 76, 1), (13, 74, 1), (14, 71, 2)]
    for c in range(32):
        b, ac = c * 4, acordes[c % 4]
        notas = [ac[1], ac[2], ac[3], ac[2] + 12, ac[3], ac[1] + 12, ac[3], ac[2]]
        for i, n in enumerate(notas):
            f.toca(lira(n, 2.6, 0.3), b + i * 0.5 + (0.012 if i % 2 else 0), 0.42 + 0.1 * (i % 4 == 0), -0.35 + 0.1 * i, 0.55)
        f.toca(lira(ac[0], 3.4, 0.2), b, 0.6, 0, 0.35)
        for n in ac[1:]:
            f.toca(almofada(n, 4 * f.b * 1.5), b, 0.5, 0.2 * (n % 3 - 1), 0.5)
        if c >= 16:
            f.toca(coro(ac[1], 4 * f.b * 1.2), b, 0.13, 0, 0.8)
        if c // 8 in (1, 3):
            f.toca(tambor(70, 1.0, 0.1), b, 0.32, 0, 0.5)
            f.toca(tambor(105, 0.6, 0.12), b + 2.5, 0.18, 0.2, 0.5)
    for bloco in (16, 32, 48, 80, 96, 112):
        for q, n, d in melodia:
            f.toca(lira(n, 3, 0.7), bloco + q, 0.5, 0.2, 0.6)
    f.fecha("lira_de_apolo", 3.6, -18)


# ---------------------------------------------------------------- 4. FÚRIA DO OLIMPO: bumbo direto, serras e coro (lá menor)
def furia():
    f = Faixa(150, 48)
    k, p, h = bumbo(0.34, 50), palma(), prato()
    raiz = [33, 29, 36, 31]
    gancho = [(0, 69), (0.5, 72), (1, 76), (1.75, 74), (2.5, 72), (3, 71), (4, 69), (4.5, 72), (5, 77), (5.75, 76), (6.5, 74), (7, 71)]
    acorde = {33: (57, 60, 64), 29: (57, 60, 65), 36: (55, 60, 64), 31: (55, 59, 62)}
    bomba = lambda s: 1 - 0.75 * np.exp(-((tempo(s) / f.b) % 1) * 4.5)  # o som abaixa a cada bumbo
    for c in range(48):
        b, parte = c * 4, c // 8
        cheio = parte in (1, 2, 4, 5)
        r = raiz[(c // 2) % 4]
        if cheio:
            for q in range(4):
                f.toca(k, b + q, 1.0, 0, 0.03)
                for m in (0.25, 0.5, 0.75):
                    f.toca(borda(filtro(serra(hz(r + 12), 0.22 * f.b, 0.002) + serra(hz(r + 12), 0.22 * f.b, -0.003), 50, 900), 0.003, 0.02), b + q + m, 0.3, 0, 0.02)
                f.toca(h, b + q + 0.5, 0.55, 0.2, 0.08)
            for q in (1, 3):
                f.toca(p, b + q, 0.6, 0, 0.25)
        elif c % 8 >= 6:  # subida
            for q in np.arange(0, 4, 0.5 if c % 8 == 6 else 0.25):
                f.toca(p, b + q, 0.12 + 0.1 * (c % 8 - 6) + 0.05 * q, 0, 0.3)
        if c % 2 == 0:
            s = 8 * f.b * 0.99
            for n in acorde[r]:
                x = coro(n, s) * 0.8 + metais(n, s, 1.3) * 0.35
                f.toca(x * bomba(s) if cheio else x, b, 0.36, 0.25 * (n % 3 - 1), 0.35)
            if parte in (2, 3, 5):
                for q, n in gancho:
                    x = metais(n, 0.55 * f.b, 2.2) + metais(n + 12, 0.55 * f.b, 2.2) * 0.4
                    f.toca(x, b + q, 0.42 if cheio else 0.26, 0.1, 0.35)
        if c % 8 == 0:
            f.toca(estouro(), b, 0.8, 0, 0.3)
            f.toca(tambor(45, 1.6), b, 0.7, 0, 0.5)
    f.fecha("furia_do_olimpo", 2.0, -13.5)


# ---------------------------------------------------------------- fundo da VOZ CALMA: chuva fina no templo, almofada grave e toques de lira
def fundo():
    f = Faixa(60, 24)
    n = f.n
    esp = np.fft.rfftfreq(n, 1 / R)
    forma = np.exp(-((np.log(np.maximum(esp, 1) / 2200)) ** 2) / 1.6)
    for c in (0, 1):  # ruído com espectro moldado: periódico, sem emenda
        chuva = np.fft.irfft(forma * np.exp(2j * np.pi * rng.random(len(esp))), n)
        f.seco[c] += chuva / np.abs(chuva).max() * 0.16
    for _ in range(260):  # gotas
        t = tempo(0.05)
        g = np.sin(2 * np.pi * rng.uniform(1400, 3600) * t * (1 + t * 4)) * np.exp(-t * 130)
        f.toca(g, rng.random() * 96, rng.uniform(0.01, 0.05), rng.uniform(-0.9, 0.9), 0.5)
    for c in range(12):
        ac = [(40, 52, 59), (43, 50, 59), (45, 52, 60), (38, 50, 57)][c % 4]
        for m in ac:
            f.toca(almofada(m + 12, 11), c * 8, 0.26, 0.2 * (m % 3 - 1), 0.6)
        for i, m in enumerate((ac[1] + 12, ac[2] + 12)):
            f.toca(lira(m + 12, 3.4, 0.1), c * 8 + 3 + i * 2.5, 0.12, -0.4 + 0.8 * i, 0.9)
    f.fecha("templo_na_chuva", 4.0, -24)


saida.mkdir(parents=True, exist_ok=True)
if __name__ == "__main__":
    with ProcessPoolExecutor(3) as p:
        for t in [p.submit(f) for f in (marcha, forja, apolo, furia, fundo)]:
            t.result()
