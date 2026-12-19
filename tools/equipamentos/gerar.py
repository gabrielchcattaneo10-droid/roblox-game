"""Gera os equipamentos esculpidos: elmo, colar de Hércules, sandálias de Hermes e manto do Leão de Nemeia.

  assets/equipamentos.glb             -> ServerStorage > ModelosEquipamentos (texturas junto)
  src/shared/EquipamentosMalhas.luau  -> parte do corpo, centro e tamanho de cada malha

Cada peça é esculpida em alta (SDF) e simplificada; a cor, o relevo (normal map), a aspereza e o metal da alta são
gravados em textura no Blender (blender.py). O pelo são mechas com um atlas pintado.

Uso (numpy, scipy, scikit-image e pyfqmr num venv; Blender do flatpak ou em $BLENDER):
  python -I tools/equipamentos/gerar.py [pasta_de_trabalho] [so=Elmo,Cadarco...]
"""
import os
import shlex
import subprocess
import sys
import tempfile

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from comum import *  # noqa: E402
import colar  # noqa: E402
import elmo  # noqa: E402
import leao  # noqa: E402
import sandalias  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(AQUI))
SAIDA_GLB = os.path.join(RAIZ, "assets", "equipamentos.glb")
SAIDA_LUAU = os.path.join(RAIZ, "src", "shared", "EquipamentosMalhas.luau")
MAX_TRI = 19800

# nome: (parte do corpo, escultura, resolução da textura)
ASSAR = {
    "Elmo": ("Head", elmo.elmo, 2048),
    "Medalhao": ("UpperTorso", colar.medalhao, 1024),
    "Corrente": ("UpperTorso", colar.corrente, 256),
    "Sandalia": ("RightFoot", sandalias.sandalia, 1024),
    "Tornozeleira": ("RightLowerLeg", sandalias.tornozeleira, 1024),
    "Cadarco": ("RightLowerLeg", sandalias.cadarco, 512),
    "LeaoRosto": ("Head", leao.rosto, 2048),
    "LeaoBroche": ("UpperTorso", leao.broche, 1024),
}
MECHAS = {
    "ElmoCrista": ("Head", elmo.crista, "crina"),
    "LeaoJuba": ("Head", leao.juba, "leao"),
    "LeaoOmbros": ("UpperTorso", leao.ombros, "leao"),
    "LeaoCapa": ("UpperTorso", leao.capa, "leao"),
}
ESPELHAR = ("Sandalia", "Tornozeleira", "Cadarco")  # só a direita é esculpida: sai também a "..._E"


def luau(info):
    def v(a):
        return "Vector3.new(" + ", ".join(f"{x:.4f}" for x in a) + ")"
    linhas = ["--!strict", "-- GERADO por tools/equipamentos/gerar.py (não edite à mão: mude lá e gere de novo).",
              "-- Malhas dos equipamentos (assets/equipamentos.glb em ServerStorage > ModelosEquipamentos): a parte do corpo,",
              "-- o centro no espaço dela (corpo \"Man\" sem músculos) e o tamanho. Medalhao: centro a partir do meio do disco;",
              "-- LeaoCapa: a partir da dobradiça nos ombros.", "return {"]
    for nome, (parte, c, t) in info.items():
        linhas.append(f'\t{nome} = {{ parte = "{parte}", centro = {v(c)}, tamanho = {v(t)} }},')
    open(SAIDA_LUAU, "w", encoding="utf-8").write("\n".join(linhas + ["}"]) + "\n")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("so=")]
    so = [a[3:].split(",") for a in sys.argv[1:] if a.startswith("so=")]
    pasta = args[0] if args else tempfile.mkdtemp()
    for nome, (parte, fazer, res) in ASSAR.items():
        if so and nome not in so[0]:
            continue
        alta, baixas = fazer()
        V = np.concatenate([b[0] for b in baixas])
        T = np.concatenate([b[1] + sum(len(x[0]) for x in baixas[:i]) for i, b in enumerate(baixas)])
        assert len(T) <= MAX_TRI, (nome, len(T))
        np.savez(os.path.join(pasta, f"assar_{nome}.npz"), V=alta["V"], T=alta["T"], C=alta["C"], R=alta["R"], M=alta["M"], bV=V, bT=T, res=res)
        print(f"{nome:12s} alta {len(alta['T'])}, baixa {len(T)}", flush=True)
    for nome, (parte, fazer, at) in MECHAS.items():
        if so and nome not in so[0]:
            continue
        V, T, UV = fazer()
        assert len(T) <= MAX_TRI, (nome, len(T))
        np.savez(os.path.join(pasta, f"mecha_{nome}.npz"), V=V, T=T, UV=UV, atlas=at)
        print(f"{nome:12s} {len(T)}", flush=True)
    for at, n in (("leao", 1024), ("crina", 256)):
        cor, alto, asp = leao.atlas(at, n)
        gy, gx = np.gradient(alto * (1.5 if at == "leao" else 0.8))
        N = np.stack([-gx, gy * 0 - gy, np.ones_like(gx) * 1.6], -1)
        N /= np.linalg.norm(N, axis=-1, keepdims=True)
        np.savez(os.path.join(pasta, f"atlas_{at}.npz"), cor=cor, normal=N * 0.5 + 0.5, asp=asp)
    blender = shlex.split(os.environ.get("BLENDER", f"flatpak run --filesystem={pasta} --filesystem={RAIZ} org.blender.Blender"))
    subprocess.run(blender + ["-b", "--python-exit-code", "1", "-P", os.path.join(AQUI, "blender.py"), "--", pasta, SAIDA_GLB], check=True,
                   stdout=subprocess.DEVNULL)
    info = {}
    for tabela in (ASSAR, MECHAS):
        for nome, (parte, _f, _r) in tabela.items():
            V = np.load(os.path.join(pasta, ("assar_" if tabela is ASSAR else "mecha_") + nome + ".npz"))["bV" if tabela is ASSAR else "V"]
            lo, hi = V.min(0), V.max(0)
            info[nome] = (parte, (lo + hi) / 2, hi - lo)
            if nome in ESPELHAR:
                info[nome + "_E"] = (parte.replace("Right", "Left"), (lo + hi) / 2 * [-1, 1, 1], hi - lo)
    luau(info)
    print(SAIDA_GLB, os.path.getsize(SAIDA_GLB) // 1024, "KB")
