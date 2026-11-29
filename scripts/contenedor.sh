#!/bin/bash
set -euo pipefail

DIRECTORIO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

sudo docker rm -f estado-c 2>/dev/null || true

sudo docker run -d \
  --name estado-c \
  --restart unless-stopped \
  --user 65534:65534 \
  --cap-drop ALL \
  --security-opt no-new-privileges:true \
  --read-only \
  --memory 128m \
  --pids-limit 32 \
  --cpus 0.5 \
  --publish 127.0.0.1:8081:8080 \
  --tmpfs /tmp:rw,noexec,nosuid,size=16m,uid=65534,gid=65534,mode=1777 \
  --mount "type=bind,source=$DIRECTORIO/config/nginx.conf,target=/etc/nginx/nginx.conf,readonly" \
  nginx:alpine

echo "Contenedor estado-c creado correctamente."
