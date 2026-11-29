#!/usr/bin/env bash
# Actualiza la IP pública del servidor en ~/.ssh/config.
#
# Uso:
#   ./scripts/actualizar-ip.sh <IP_PUBLICA>
#
# Cambia la línea HostName de los bloques "observatorio-aws" y "observatorio-tunel"
# (los de ssh/config.example). Antes guarda una copia en ~/.ssh/config.bak.
# La IP pública cambia cada vez que se arranca la instancia en AWS.
#
# Otro archivo de configuración puede indicarse con la variable SSH_CONFIG.

set -euo pipefail

CONFIG="${SSH_CONFIG:-$HOME/.ssh/config}"
BLOQUES="observatorio-aws observatorio-tunel"

if [ $# -ne 1 ]; then
  echo "Uso: $0 <IP_PUBLICA>" >&2
  exit 1
fi
IP="$1"
if ! [[ "$IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
  echo "Error: '$IP' no parece una dirección IPv4." >&2
  exit 1
fi
if [ ! -f "$CONFIG" ]; then
  echo "Error: no existe $CONFIG." >&2
  echo "Créalo a partir de ssh/config.example." >&2
  exit 1
fi

cp "$CONFIG" "$CONFIG.bak"

awk -v ip="$IP" -v bloques="$BLOQUES" '
  BEGIN { n = split(bloques, lista, " "); for (i = 1; i <= n; i++) objetivo[lista[i]] = 1 }
  {
    linea = $0
    cr = (linea ~ /\r$/) ? "\r" : ""
    sub(/\r$/, "", linea)
    if (linea ~ /^[ \t]*Host[ \t]+/) {
      nombre = linea
      sub(/^[ \t]*Host[ \t]+/, "", nombre)
      actual = (nombre in objetivo) ? nombre : ""
    } else if (actual != "" && linea ~ /^[ \t]*HostName[ \t]+/) {
      sangria = linea
      sub(/HostName.*/, "", sangria)
      print sangria "HostName " ip cr
      cambiados[actual] = 1
      next
    }
    print $0
  }
  END {
    for (i = 1; i <= n; i++) {
      if (lista[i] in cambiados) print "Actualizado: " lista[i] " -> " ip > "/dev/stderr"
      else print "Aviso: no se encontró HostName en el bloque " lista[i] > "/dev/stderr"
    }
  }
' "$CONFIG.bak" > "$CONFIG"

echo "Copia de seguridad en $CONFIG.bak"
