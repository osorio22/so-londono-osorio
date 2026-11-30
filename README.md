# Mi servidor en producción

## 1. Descripción del proyecto

Proyecto académico de Infraestructura de Sistemas Operativos, cuyo propósito es construir, configurar y asegurar un servidor basado en Ubuntu Server, aplicando buenas prácticas de administración, control de acceso, almacenamiento, automatización, virtualización mediante contenedores y auditoría de seguridad.

El proyecto busca implementar un entorno de servidor funcional, seguro, documentado y reproducible, aplicando el principio de mínimo privilegio y mecanismos de protección del sistema.

## 2. Integrantes

- **Juan Osorio**
- **Camilo Londoño**

## 3. Tecnologías utilizadas

| Tecnología | Uso |
|---|---|
| Ubuntu Server 22.04.5 LTS | Sistema operativo |
| Git y GitHub | Control de versiones y trabajo colaborativo |
| Docker | Ejecución de contenedores aislados |
| systemd | Administración y automatización de servicios |
| LVM | Administración de almacenamiento |
| ACL | Administración avanzada de permisos |
| Lynis | Auditoría y evaluación de seguridad |
| OpenSSH | Administración remota segura |

---

## 4. Inspección inicial del servidor

Antes de realizar las configuraciones, se identificaron las características del entorno y los recursos disponibles.

### 4.1 Información general

| Elemento | Resultado |
|---|---|
| Sistema operativo | Ubuntu Server 22.04.5 LTS |
| Arquitectura | x86_64 |
| Kernel | Linux 5.15.0-203-generic |
| Nombre del servidor | ubuntu-server |
| Memoria RAM | Aproximadamente 6.3 GiB |
| Docker | 29.1.3 |

### 4.2 Comandos de inspección

```bash
cat /etc/os-release
uname -a
hostname
hostname -I
ip a
free -h
lscpu
lsblk
df -h
```

### 4.3 Inspección de almacenamiento

Se identificaron los siguientes dispositivos:

| Dispositivo | Tamaño | Uso |
|---|---:|---|
| `/dev/sda` | 25 GB | Sistema operativo |
| `/dev/sdb` | 5 GB | Almacenamiento LVM |
| `/dev/sdc` | 5 GB | Disco disponible |

Se identificó la siguiente estructura LVM:

- Volumen físico (PV): `/dev/sdb1`.
- Grupo de volúmenes (VG): `datos`.
- Volumen lógico (LV): `respaldos`.
- Tamaño del volumen lógico: 2 GB.
- Punto de montaje: `/srv/respaldos`.

Comandos de verificación:

```bash
sudo pvs
sudo vgs
sudo lvs
findmnt /srv/respaldos
```

---

## 5. Organización del repositorio

El proyecto se organizó para separar los scripts, las unidades de systemd, las configuraciones y la documentación.

```text
so-londono-osorio/
│
├── README.md
│
├── scripts/
│   ├── respaldo.sh
│   └── contenedor.sh
│
├── systemd/
│   ├── estado.service
│   ├── respaldo.service
│   └── respaldo.timer
│
├── config/
│   ├── nginx.conf
│   ├── sshd-hardening.conf
│   └── 99-hardening.conf
│
└── docs/
    ├── inventario-suid.txt
    ├── lynis-linea-base.txt
    └── lynis-final.txt
```

**Descripción de los directorios:**

- `scripts/`: automatizaciones del servidor.
- `systemd/`: archivos de servicios y temporizadores.
- `config/`: configuraciones de seguridad y del contenedor.
- `docs/`: auditorías, inventarios y evidencias.

---

## 6. Administración de usuarios, grupos y privilegios

### 6.1 Restricción de privilegios de Beto

Se aplicó el principio de mínimo privilegio al usuario `beto`, permitiéndole únicamente reiniciar el servicio SSH.

Se creó una regla específica:

```bash
sudo visudo -f /etc/sudoers.d/beto
```

Regla configurada:

```text
beto ALL=(root) /usr/bin/systemctl restart ssh
```

Se verificó la sintaxis:

```bash
sudo visudo -c
```

Y los permisos asignados:

```bash
sudo -l -U beto
```

**Resultado:** Beto tiene permitido ejecutar el comando autorizado, sin recibir privilegios administrativos generales.

### 6.2 Creación del grupo proyecto

Se creó el grupo `proyecto` y se agregó el usuario administrador:

```bash
sudo groupadd proyecto
sudo usermod -aG proyecto vboxuser
```

Verificación:

```bash
getent group proyecto
```

### 6.3 Directorio principal del proyecto

Se creó el directorio `/srv/proyecto` y se asignaron propietario y grupo:

```bash
sudo mkdir -p /srv/proyecto
sudo chown root:proyecto /srv/proyecto
sudo chmod 2770 /srv/proyecto
```

El permiso `2` activa SGID, permitiendo que los nuevos archivos y directorios hereden el grupo propietario del directorio.

### 6.4 Configuración de ACL

Se concedió al grupo `auditoria` acceso de lectura y recorrido:

```bash
sudo setfacl -m g:auditoria:r-x,o::--- /srv/proyecto
```

También se establecieron ACL predeterminadas:

```bash
sudo setfacl -m d:u::rwx,d:g::rwx,d:g:auditoria:r-x,d:m::rwx,d:o::--- /srv/proyecto
```

Las ACL predeterminadas permiten heredar las reglas de acceso en los elementos nuevos.

### 6.5 Verificación de permisos

```bash
ls -ld /srv/proyecto
getfacl /srv/proyecto
```

Configuración esperada:

```text
drwxrws---+ root proyecto /srv/proyecto
```

### 6.6 Pruebas de acceso

Se creó un archivo de prueba:

```bash
echo "Prueba de permisos del proyecto" | sudo -u vboxuser tee /srv/proyecto/prueba.txt
```

Se realizaron pruebas de lectura y escritura con diferentes usuarios.

| Usuario | Lectura | Escritura |
|---|---|---|
| vboxuser | Permitida | Permitida |
| carla | Permitida | Denegada |
| elena | Permitida | Denegada |
| beto | Denegada | Denegada |

Comandos utilizados:

```bash
sudo -u carla cat /srv/proyecto/prueba.txt
sudo -u elena cat /srv/proyecto/prueba.txt
sudo -u carla bash -c 'echo "Prueba" >> /srv/proyecto/prueba.txt'
sudo -u beto cat /srv/proyecto/prueba.txt
```

**Resultado:** las pruebas confirmaron el funcionamiento de SGID y las ACL, restringiendo el acceso según la pertenencia a los grupos.

---

## 7. Servicio web de estado con systemd

Se implementó un servicio web llamado `estado`, administrado por systemd, que publica una página informativa del servidor.

### 7.1 Usuario del servicio

Se creó un usuario de sistema sin acceso interactivo:

```bash
sudo useradd --system --no-create-home --shell /usr/sbin/nologin estado
```

Este usuario permite ejecutar el servicio sin utilizar privilegios de administrador.

### 7.2 Página web

Se creó el directorio y el archivo HTML:

```bash
sudo mkdir -p /opt/estado
sudo nano /opt/estado/index.html
```

Se establecieron permisos restrictivos:

```bash
sudo chown -R root:estado /opt/estado
sudo chmod 750 /opt/estado
sudo chmod 640 /opt/estado/index.html
```

### 7.3 Configuración del servicio

Archivo:

`/etc/systemd/system/estado.service`

La unidad utiliza las siguientes medidas de seguridad:

- Ejecución con el usuario `estado`.
- Reinicio automático ante fallos.
- Límite de memoria de 128 MB.
- Máximo de 32 tareas.
- Protección del sistema de archivos.
- Restricción de capacidades.
- Aislamiento de dispositivos y directorios temporales.
- Protección contra elevación de privilegios.

La configuración completa se encuentra en:

`systemd/estado.service`

### 7.4 Activación y verificación

```bash
sudo systemd-analyze verify /etc/systemd/system/estado.service
sudo systemctl daemon-reload
sudo systemctl enable --now estado
```

Comprobación del servicio:

```bash
systemctl status estado --no-pager
systemctl is-enabled estado
systemctl is-active estado
curl -s http://127.0.0.1:8080/
```

### 7.5 Límites de recursos

```bash
systemctl show estado -p MemoryMax -p TasksMax
```

Resultado:

| Recurso | Límite |
|---|---:|
| Memoria | 128 MiB |
| Tareas | 32 |

### 7.6 Prueba de recuperación

Se simuló una terminación inesperada:

```bash
sudo systemctl kill -s KILL estado
```

Después se verificó:

```bash
systemctl is-active estado
```

**Resultado:** systemd detectó la terminación y recuperó el servicio automáticamente.

### 7.7 Evaluación de seguridad del servicio

```bash
systemd-analyze security estado --no-pager | tail -1
```

Resultado obtenido:

**Nivel de exposición: 4.2 — OK.**

La configuración del servicio se encuentra respaldada en `systemd/estado.service`.

---

## 8. Administración de almacenamiento y respaldos con LVM

Se utilizó LVM para administrar el almacenamiento destinado a las copias de seguridad.

### 8.1 Verificación del volumen lógico

```bash
sudo pvs
sudo vgs
sudo lvs
```

Configuración:

| Elemento | Valor |
|---|---|
| PV | `/dev/sdb1` |
| VG | `datos` |
| LV | `respaldos` |
| Tamaño | 2 GB |
| Montaje | `/srv/respaldos` |

### 8.2 Protección del punto de montaje

Se configuró el volumen para evitar la ejecución de archivos y limitar ciertos usos del sistema de archivos.

Opciones verificadas:

- `nosuid`: impide aplicar privilegios SUID desde ese montaje.
- `nodev`: impide utilizar archivos de dispositivo.
- `noexec`: impide ejecutar directamente programas desde ese montaje.

Verificación:

```bash
findmnt /srv/respaldos
```

### 8.3 Script de respaldo

Se creó el script:

`/usr/local/sbin/respaldo.sh`

Su contenido:

```bash
#!/bin/bash
set -euo pipefail

FECHA=$(date +%Y%m%d_%H%M%S)
DESTINO="/srv/respaldos/proyecto-${FECHA}.tar.gz"

mkdir -p /srv/respaldos

tar --acls --xattrs --numeric-owner \
    -czpf "$DESTINO" \
    -C /srv proyecto

echo "Respaldo creado correctamente: $DESTINO"
```

Se asignaron permisos:

```bash
sudo chown root:root /usr/local/sbin/respaldo.sh
sudo chmod 750 /usr/local/sbin/respaldo.sh
```

Prueba manual:

```bash
sudo /usr/local/sbin/respaldo.sh
```

El script utiliza `tar` con soporte para ACL, atributos extendidos y conservación de propietarios numéricos.

### 8.4 Automatización mediante systemd

Se crearon dos unidades:

- `systemd/respaldo.service`
- `systemd/respaldo.timer`

El servicio ejecuta el script de respaldo como `root`.

El temporizador utiliza `OnCalendar=daily` y `Persistent=true`, para programar respaldos diarios y recuperar ejecuciones omitidas cuando corresponda.

Activación:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now respaldo.timer
```

Verificación:

```bash
systemctl list-timers respaldo.timer --no-pager
sudo systemctl status respaldo.timer --no-pager
```

Prueba manual:

```bash
sudo systemctl start respaldo.service
sudo systemctl status respaldo.service --no-pager
```

### 8.5 Prueba de restauración

Se verificó el contenido del respaldo:

```bash
sudo tar -tzvf /srv/respaldos/proyecto-20261129_224424.tar.gz
```

Se eliminó el archivo de prueba:

```bash
sudo rm /srv/proyecto/prueba.txt
```

Se restauró el contenido:

```bash
sudo tar --acls --xattrs --numeric-owner \
    -xzpf /srv/respaldos/proyecto-20261129_224424.tar.gz \
    -C /srv
```

Finalmente, se verificaron los permisos:

```bash
sudo getfacl /srv/proyecto/prueba.txt
```

**Resultado:** se recuperó el archivo y se conservaron los permisos y las ACL originales.

---

## 9. Contenedor Docker con restricciones de seguridad

Se desplegó un contenedor Nginx llamado `estado-c`, utilizando una configuración personalizada y restricciones de seguridad.

### 9.1 Imagen utilizada

```bash
sudo docker pull nginx:alpine
sudo docker image ls nginx
```

### 9.2 Configuración de Nginx

Se creó el archivo:

`config/nginx.conf`

La configuración utiliza:

- Puerto interno 8080.
- Directorio web `/usr/share/nginx/html`.
- Archivos temporales en `/tmp`.
- Registros enviados a la salida estándar y de error.

### 9.3 Creación del contenedor

Se configuró el contenedor con las siguientes restricciones:

```bash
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
  --mount "type=bind,source=$PWD/config/nginx.conf,target=/etc/nginx/nginx.conf,readonly" \
  nginx:alpine
```

### 9.4 Medidas de seguridad aplicadas

| Configuración | Resultado |
|---|---|
| Usuario | UID 65534, no privilegiado |
| Capacidades Linux | Todas eliminadas |
| Sistema de archivos raíz | Solo lectura |
| Memoria máxima | 128 MB |
| Procesos máximos | 32 |
| CPU | 0.5 |
| Escalamiento de privilegios | Deshabilitado |
| Puerto publicado | Solo localhost, 127.0.0.1:8081 |

### 9.5 Verificaciones

Estado del contenedor:

```bash
sudo docker ps -a
```

Registros:

```bash
sudo docker logs estado-c
```

Identidad del usuario:

```bash
sudo docker exec estado-c id
```

Restricciones:

```bash
sudo docker inspect estado-c --format \
'Usuario: {{.Config.User}} | Solo lectura: {{.HostConfig.ReadonlyRootfs}} | Memoria: {{.HostConfig.Memory}} | PIDs: {{.HostConfig.PidsLimit}} | Capacidades eliminadas: {{.HostConfig.CapDrop}}'
```

Consumo:

```bash
sudo docker stats --no-stream estado-c
```

Prueba web:

```bash
curl -I http://127.0.0.1:8081
```

La automatización para reconstruir el contenedor se encuentra en:

`scripts/contenedor.sh`

**Resultado:** el contenedor se ejecuta con usuario no privilegiado, sistema de archivos de solo lectura, capacidades eliminadas y límites de recursos.

---

## 10. Auditoría y endurecimiento de seguridad con Lynis

Se utilizó Lynis para evaluar la seguridad del servidor antes y después de aplicar medidas de endurecimiento.

### 10.1 Auditoría inicial

Instalación:

```bash
sudo apt install lynis
```

Auditoría:

```bash
sudo lynis audit system --quick --no-colors 2>&1 | tee docs/lynis-linea-base.txt
```

Resultado inicial:

**Índice de endurecimiento: 57/100.**

El resultado corresponde a la evaluación inicial y sirve como referencia para comparar las mejoras.

### 10.2 Punto de recuperación

Antes de modificar configuraciones de seguridad, se creó una instantánea de la máquina virtual denominada:

`antes-hardening`

Esta instantánea permite regresar al estado anterior en caso de problemas durante el endurecimiento.

### 10.3 Endurecimiento de SSH

Se modificó la configuración de OpenSSH para reducir riesgos de acceso y mejorar el registro de actividad.

Parámetros configurados:

```ini
PermitRootLogin no
MaxAuthTries 3
X11Forwarding no
LogLevel VERBOSE
ClientAliveInterval 300
ClientAliveCountMax 2
```

Validación:

```bash
sudo sshd -t
```

Aplicación:

```bash
sudo systemctl reload ssh
```

Verificación:

```bash
sudo sshd -T | grep -E '^(permitrootlogin|maxauthtries|x11forwarding|loglevel|clientaliveinterval|clientalivecountmax)'
```

La referencia de esta configuración se encuentra en `config/sshd-hardening.conf`.

### 10.4 Endurecimiento del kernel

Se creó el archivo:

`/etc/sysctl.d/99-hardening.conf`

Configuración aplicada:

```ini
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
```

Se aplicaron los cambios:

```bash
sudo sysctl --system
```

Verificación:

```bash
sysctl kernel.kptr_restrict kernel.dmesg_restrict kernel.yama.ptrace_scope
```

La configuración documentada se encuentra en `config/99-hardening.conf`.

### 10.5 Auditoría final

Se ejecutó una segunda auditoría:

```bash
sudo lynis audit system --quick --no-colors 2>&1 | tee docs/lynis-final.txt
```

Se consultó el resultado:

```bash
sudo grep -E "Hardening index|Warnings|Suggestions" /var/log/lynis.log | tail -20
```

Resultado obtenido:

**Índice de endurecimiento final: 60/100.**

### 10.6 Comparación de resultados

| Auditoría | Índice |
|---|---:|
| Inicial | 57/100 |
| Final | 60/100 |
| Mejora | +3 puntos |

El índice aumentó tres puntos después de aplicar las medidas de endurecimiento.

Los archivos de auditoría se encuentran almacenados en `docs/`.

---

## 11. Inventario de archivos SUID

Se realizó una búsqueda de archivos con el bit SUID activo en el sistema de archivos principal:

```bash
sudo find / -xdev -type f -perm -4000 -ls 2>/dev/null
```

Se identificaron 13 archivos SUID.

Entre los componentes encontrados están:

- `passwd`
- `sudo`
- `su`
- `newgrp`
- `mount`
- `umount`
- `chfn`
- `gpasswd`
- `chsh`
- `pkexec`
- `ssh-keysign`
- `dbus-daemon-launch-helper`
- `fusermount3`

Estos archivos pertenecen a componentes habituales de Ubuntu y proporcionan funciones que requieren privilegios específicos.

No se eliminaron permisos SUID de forma indiscriminada, porque hacerlo podría afectar el funcionamiento normal del sistema.

Se revisó PolicyKit:

```bash
pkexec --version
dpkg -l policykit-1
apt-cache policy policykit-1 polkitd
```

Versión del paquete instalada durante la revisión:

`policykit-1 0.105-33ubuntu0.2`

También se comprobó la disponibilidad de actualizaciones:

```bash
sudo apt update
apt list --upgradable 2>/dev/null | grep -i polkit
```

En esa comprobación no aparecieron actualizaciones pendientes que coincidieran con `polkit`.

El inventario completo se encuentra en:

`docs/inventario-suid.txt`

---

## 12. Control de versiones y trabajo colaborativo

El proyecto se administra mediante Git y GitHub.

Repositorio:

`https://github.com/osorio22/so-londono-osorio`

Se utilizaron tres ramas de trabajo:

- `main`: rama principal.

- `juan`: rama de trabajo de Juan Osorio.
- `camilo`: rama de trabajo de Camilo Londoño.

Se realizaron commits para documentar las diferentes etapas del proyecto y se sincronizaron las tres ramas.

### Verificación de sincronización

```bash
git fetch origin
git branch -vv
git log --oneline --decorate --all -5
git status -sb
```

Último commit sincronizado:

`bf8e5c1 docs: add SUID files security inventory`

Las ramas `main`, `juan` y `camilo`, junto con sus referencias remotas, quedaron apuntando al mismo commit.

---

## 13. Verificación general del proyecto

Los siguientes comandos permiten comprobar los principales componentes implementados.

### Usuarios y permisos

```bash
sudo -l -U beto
getent group proyecto
ls -ld /srv/proyecto
getfacl /srv/proyecto
```

### Servicio web

```bash
systemctl is-enabled estado
systemctl is-active estado
systemctl show estado -p MemoryMax -p TasksMax
systemd-analyze security estado --no-pager | tail -1
curl -s http://127.0.0.1:8080/
```

### Almacenamiento y respaldos

```bash
sudo lvs
sudo vgs datos
findmnt /srv/respaldos
systemctl list-timers respaldo.timer --no-pager
```

### Docker

```bash
sudo docker ps
sudo docker exec estado-c id
sudo docker stats --no-stream estado-c
curl -I http://127.0.0.1:8081
```

### Seguridad

```bash
sudo sshd -t
sysctl kernel.kptr_restrict kernel.dmesg_restrict kernel.yama.ptrace_scope
sudo lynis audit system --quick --no-colors
```

---

## 14. Conclusiones

Durante el desarrollo del proyecto se implementaron mecanismos de administración y protección en Ubuntu Server, aplicando principios de seguridad y buenas prácticas de infraestructura.

Los principales resultados fueron:

1. Administración de usuarios, grupos y privilegios mediante sudo.
2. Implementación de permisos SGID y ACL para controlar el acceso al directorio del proyecto.
3. Creación de un servicio web administrado por systemd, con límites de recursos y medidas de aislamiento.
4. Configuración de almacenamiento LVM para respaldos.
5. Automatización de copias de seguridad y pruebas de restauración conservando ACL.
6. Despliegue de un contenedor Docker con restricciones de seguridad.
7. Auditoría y endurecimiento del sistema mediante Lynis, SSH y parámetros del kernel.
8. Documentación de los archivos SUID encontrados y revisión de PolicyKit.
9. Trabajo colaborativo mediante Git y GitHub.

El proyecto permitió aplicar conocimientos de administración de sistemas operativos, automatización, almacenamiento, control de acceso y seguridad en un entorno de servidor.

---

**Proyecto académico desarrollado por Juan Osorio y Camilo Londoño.**
