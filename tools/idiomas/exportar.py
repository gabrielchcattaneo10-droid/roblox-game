"""Exporta src/shared/Textos.luau para o CSV de tradução da nuvem (Creator Hub > Localization > Upload CSV).
Só é preciso se quiser editar as traduções pela página ou somar outros idiomas: no jogo a tabela já entra sozinha.
Uso: python3 tools/idiomas/exportar.py  ->  assets/idiomas/textos.csv"""
import csv, os, re
AQUI = os.path.join(os.path.dirname(__file__), "..", "..")
fonte = open(os.path.join(AQUI, "src/shared/Textos.luau"), encoding="utf-8").read()
fonte = fonte.split("Textos.FONTE = [==[\n", 1)[1].split("]==]", 1)[0]
linhas, chaves, vistos, secao, contexto = [], set(), set(), "", ""
for l in fonte.split("\n"):
    if m := re.match(r"^\[([a-z_]+)\] (.+)$", l):
        secao, contexto = m.groups()
        continue
    if " => " not in l:
        continue
    pt, en = l.split(" => ", 1)
    pares = [(pt.lstrip("^"), en)] + ([(pt[1:].upper(), en.upper())] if pt.startswith("^") else [])
    for o, e in pares:
        o, e = o.replace("\\n", "\n"), e.replace("\\n", "\n")
        if o in vistos:
            continue
        vistos.add(o)
        base = secao + "." + re.sub(r"[^a-z0-9]+", "_", o.lower())[:48]
        k, n = base, 2
        while k in chaves:
            k, n = f"{base}_{n}", n + 1
        chaves.add(k)
        linhas.append([k, "", contexto, o, e])
os.makedirs(os.path.join(AQUI, "assets/idiomas"), exist_ok=True)
with open(os.path.join(AQUI, "assets/idiomas/textos.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["Key", "Context", "Example", "Source", "en-us"])
    w.writerows(linhas)
print(len(linhas), "textos")
