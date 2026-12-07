# Corpo base do MakeHuman

Arquivos do MakeHuman / MPFB (https://github.com/makehumancommunity/mpfb2), licença **CC0 1.0**
(domínio público: pode usar e modificar à vontade, inclusive em jogos).

- `base.obj` → malha base do corpo humano (só o grupo `body` é usado; olhos, dentes etc. são ignorados)
- `caucasian-male-young.target.gz` → forma de homem jovem
- `universal-male-young-*muscle-minweight.target.gz` → pouco / médio / muito músculo, pouca gordura

`tools/makehuman.py` lê esses arquivos e encaixa o corpo no esqueleto R15 do jogo.
