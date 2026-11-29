#!/bin/bash
set -euo pipefail

FECHA=$(date +%Y%m%d_%H%M%S)
DESTINO="/srv/respaldos/proyecto-${FECHA}.tar.gz"

mkdir -p /srv/respaldos

tar --acls --xattrs --numeric-owner \
    -czpf "$DESTINO" \
    -C /srv proyecto

echo "Respaldo creado correctamente: $DESTINO"
