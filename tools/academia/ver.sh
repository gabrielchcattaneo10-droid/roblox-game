#!/bin/sh
# Prévia da academia sem o Studio: roda Academia.construir num Roblox de mentira (Luau) e renderiza no Blender.
# Uso: sh tools/academia/ver.sh /tmp/academia   (precisa do luau em /tmp/luau e do bpy em /opt/bpy-venv)
set -e
RAIZ=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
cp "$RAIZ/tools/academia/mock.luau" "$RAIZ/tools/academia/rodar.luau" "$T/"
echo 'return {}' > "$T/env.luau"
( echo 'local E = require("./env"); local Vector3, CFrame, Color3, UDim2, Enum, Instance, game = E.Vector3, E.CFrame, E.Color3, E.UDim2, E.Enum, E.Instance, E.game'
  sed 's/^--!strict//' "$RAIZ/src/server/Academia.luau" ) > "$T/Academia.luau"
(cd "$T" && /tmp/luau/luau rodar.luau > pecas.txt)
/opt/bpy-venv/bin/python -I "$RAIZ/tools/academia/blender_academia.py" "$T/pecas.txt" "${1:-/tmp/academia}"
