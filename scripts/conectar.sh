#!/usr/bin/env bash
# Abre los túneles SSH hacia Jupyter y PostgreSQL del servidor de AWS.
#
# Uso:
#   ./scripts/conectar.sh <IP_PUBLICA> [RUTA_A_LA_CLAVE.pem]
#
# La clave también puede indicarse con la variable OBSERVATORIO_KEY
# (por defecto: ~/.ssh/observatorio-key.pem).
#
# Qué hace:
#   1. Comprueba los argumentos y que existe la clave privada.
#   2. Si el servidor no es conocido, muestra su huella ED25519 y pide
#      compararla con la de la consola de AWS antes de confiar en él.
#   3. Abre los túneles (se quedan abiertos hasta pulsar Ctrl+C):
#        Jupyter     -> http://127.0.0.1:18888/?token=<JUPYTER_TOKEN>
#        PostgreSQL  -> 127.0.0.1:15432
#
# La IP pública cambia cada vez que se arranca la instancia.
# Los puertos locales pueden cambiarse con PUERTO_JUPYTER y PUERTO_POSTGRES.

set -euo pipefail

USUARIO="ubuntu"
PUERTO_JUPYTER="${PUERTO_JUPYTER:-18888}"
PUERTO_POSTGRES="${PUERTO_POSTGRES:-15432}"

uso() {
  echo "Uso: $0 <IP_PUBLICA> [RUTA_A_LA_CLAVE.pem]" >&2
  exit 1
}

# 1. Argumentos y clave
[ $# -ge 1 ] || uso
IP="$1"
CLAVE="${2:-${OBSERVATORIO_KEY:-$HOME/.ssh/observatorio-key.pem}}"

if ! [[ "$IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
  echo "Error: '$IP' no parece una dirección IPv4." >&2
  uso
fi
if [ ! -f "$CLAVE" ]; then
  echo "Error: no existe la clave privada en '$CLAVE'." >&2
  echo "Indica la ruta como segundo argumento o con OBSERVATORIO_KEY." >&2
  exit 1
fi

# 2. Verificación de la huella del servidor
if ssh-keygen -F "$IP" >/dev/null 2>&1; then
  echo "Servidor ya verificado antes (está en known_hosts)."
else
  CLAVES_SERVIDOR="$(ssh-keyscan -T 10 -t ed25519 "$IP" 2>/dev/null || true)"
  if [ -z "$CLAVES_SERVIDOR" ]; then
    echo "Error: no hay respuesta de $IP en el puerto 22." >&2
    echo "Comprueba que la instancia está en ejecución y que tu IP actual" >&2
    echo "sigue permitida en el grupo de seguridad." >&2
    exit 1
  fi
  HUELLA="$(printf '%s\n' "$CLAVES_SERVIDOR" | ssh-keygen -lf - | awk '{print $2}')"
  echo
  echo "Huella ED25519 que presenta el servidor:"
  echo "  $HUELLA"
  echo
  echo "Compárala con la del registro del sistema de la instancia en la consola"
  echo "de AWS (Acciones > Supervisar y solucionar problemas > Obtener registro"
  echo "del sistema, bloque BEGIN SSH HOST KEY FINGERPRINTS)."
  read -r -p "¿Coincide exactamente? (yes/no): " RESPUESTA
  if [ "$RESPUESTA" != "yes" ]; then
    echo "Cancelado: no se confía en el servidor." >&2
    exit 1
  fi
  mkdir -p "$HOME/.ssh"
  printf '%s\n' "$CLAVES_SERVIDOR" >> "$HOME/.ssh/known_hosts"
  echo "Huella guardada en known_hosts."
fi

# 3. Túneles
echo
echo "Túneles abiertos mientras este script siga en marcha (Ctrl+C para cerrarlos):"
echo "  Jupyter:    http://127.0.0.1:${PUERTO_JUPYTER}/?token=<JUPYTER_TOKEN>"
echo "  PostgreSQL: 127.0.0.1:${PUERTO_POSTGRES}"
echo "(El token está en el .env del servidor: grep JUPYTER_TOKEN ~/dashboard-sismico/.env)"
echo

exec ssh -i "$CLAVE" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=30 \
  -N \
  -L "${PUERTO_JUPYTER}:127.0.0.1:8888" \
  -L "${PUERTO_POSTGRES}:127.0.0.1:5432" \
  "${USUARIO}@${IP}"
