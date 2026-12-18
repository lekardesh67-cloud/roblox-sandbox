#!/usr/bin/env bash
# Décode la sortie d'ExportGroom (fichier texte enregistré par le MCP) en fichier .rbxm.
# Usage : tools/groom/decode-export.sh sortie.txt assets/replicated/Groom.rbxm
set -euo pipefail
awk '/BEGIN/{f=1;next} /^END/{f=0} f' "$1" | tr -d '\n\r" ' | sed 's/\\n//g' | base64 -d > "$2"
head -c 8 "$2" | grep -q '<roblox!' && echo "OK $(stat -c %s "$2") octets"
