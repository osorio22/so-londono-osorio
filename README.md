# Mi servidor en producción

## 1. Descripción del proyecto

Proyecto académico de Infraestructura de Sistemas Operativos. Consiste en construir, configurar y asegurar un servidor Ubuntu Server, aplicando administración de usuarios y grupos, permisos, listas de control de acceso (ACL), servicios, almacenamiento, copias de seguridad, contenedores y auditoría de seguridad.

El objetivo es implementar un entorno de producción seguro, funcional, documentado y reproducible.

## 2. Integrantes

- **Juan Osorio**
- **Camilo Londoño**

## 3. Tecnologías utilizadas

| Tecnología | Descripción |
|---|---|
| Ubuntu Server 22.04.5 LTS | Sistema operativo del servidor |
| Git y GitHub | Control de versiones y trabajo colaborativo |
| Docker | Contenedores |
| systemd | Administración de servicios |
| LVM | Administración de volúmenes lógicos |
| ACL | Control avanzado de permisos |
| Lynis | Auditoría de seguridad |

---

# 4. Construcción e inspección inicial del servidor

Antes de realizar modificaciones, se inspeccionó el entorno para conocer sus características y los recursos disponibles.

### 4.1 Sistema operativo

Comando:

```bash
cat /etc/os-release
```

Resultado: Ubuntu Server 22.04.5 LTS.

Arquitectura: 64 bits (x86_64).

### 4.2 Kernel

```bash
uname -a
```

Kernel identificado: Linux 5.15.0-203-generic.

### 4.3 Nombre del servidor

```bash
hostname
```

Nombre del equipo: `ubuntu-server`.

### 4.4 Dirección IP

```bash
hostname -I
```

Permite identificar las direcciones IP asignadas al servidor.

### 4.5 Interfaces de red

```bash
ip a
```

Permite consultar las interfaces de red y sus direcciones IP.

### 4.6 Memoria RAM

```bash
free -h
```

Información identificada:

- Memoria total: 6.3 GiB.
- Memoria utilizada: 248 MiB.
- Memoria libre: 5.7 GiB.
- Memoria disponible: 5.9 GiB.
- Memoria Swap: 0 B.

### 4.7 Procesadores

```bash
lscpu
```

Permite consultar la arquitectura, los procesadores y las características de la CPU.

### 4.8 Discos y particiones

```bash
lsblk
```

Dispositivos identificados:

| Dispositivo | Tamaño | Uso |
|---|---:|---|
| `/dev/sda` | 25 GB | Sistema operativo |
| `/dev/sdb` | 5 GB | Almacenamiento LVM |
| `/dev/sdc` | 5 GB | Disco disponible para configuración posterior |

Distribución del almacenamiento:

- `/dev/sda2`: partición principal del sistema.
- `/dev/sdb1`: partición utilizada como volumen físico LVM.
- `datos`: grupo de volúmenes.
- `respaldos`: volumen lógico de 2 GB montado en `/srv/respaldos`.

### 4.9 Espacio disponible

```bash
df -h
```

También se consultó el espacio disponible del grupo de volúmenes mediante:

```bash
sudo vgs
```

Grupo identificado: `datos`, con aproximadamente 3 GB libres.

### 4.10 Inspección de LVM

```bash
sudo pvs
sudo vgs
sudo lvs
```

Se identificaron los siguientes componentes:

- PV (Physical Volume): `/dev/sdb1`.
- VG (Volume Group): `datos`.
- LV (Logical Volume): `respaldos`.

El volumen lógico se encuentra montado en `/srv/respaldos`.

### 4.11 Usuarios existentes

```bash
cut -d: -f1 /etc/passwd
```

Usuarios de trabajo identificados:

- `vboxuser`
- `carla`
- `beto`
- `elena`

### 4.12 Usuarios con privilegios sudo

```bash
getent group sudo
```

Resultado:

```text
sudo:x:27:vboxuser
```

El usuario `vboxuser` cuenta con privilegios administrativos mediante el grupo sudo.

### 4.13 Permisos sudo del administrador

```bash
sudo -l
```

El usuario `vboxuser` tiene permisos administrativos completos.

### 4.14 Docker

```bash
docker --version
```

Versión instalada: Docker 29.1.3.

Se verificaron los contenedores existentes:

```bash
sudo docker ps -a
```

Inicialmente no había contenedores creados.

También se inspeccionó el servicio:

```bash
sudo systemctl status docker --no-pager
```

### 4.15 Directorios y almacenamiento

Se inspeccionaron los directorios:

```bash
ls -ld /srv /srv/proyecto /srv/
```

Y el montaje del volumen de respaldos:

```bash
findmnt /srv/respaldos
```

---

# 5. Organización del repositorio

Una vez inspeccionado el servidor, se creó la estructura inicial del proyecto.

```bash
mkdir -p scripts systemd config docs
```

Estructura:

```text
so-londono-osorio/
│
├── README.md
├── scripts/
├── systemd/
├── config/
└── docs/
```

Descripción de los directorios:

- `scripts/`: automatizaciones y comandos de configuración.
- `systemd/`: unidades de servicios y temporizadores.
- `config/`: archivos de configuración del servidor.
- `docs/`: documentación y evidencias del proyecto.

---

# 6. Administración de usuarios y privilegios

## 6.1 Restricción de privilegios para Beto

Se estableció una política de mínimo privilegio para el usuario `beto`.

El objetivo es permitirle únicamente reiniciar el servicio SSH, sin otorgarle privilegios administrativos generales.

Primero se verificaron sus permisos:

```bash
sudo -l -U beto
```

Se utilizó `visudo` para editar de forma segura las reglas de sudo:

```bash
sudo visudo -f /etc/sudoers.d/beto
```

Regla configurada:

```text
beto ALL=(root) /usr/bin/systemctl restart ssh
```

Esta regla permite que Beto ejecute como administrador únicamente el comando autorizado para reiniciar SSH.

Se verificó la configuración:

```bash
sudo visudo -c
```

Y posteriormente:

```bash
sudo -l -U beto
```

Resultado esperado: Beto solamente puede ejecutar el comando autorizado.

## 6.2 Creación del grupo proyecto

Se creó el grupo encargado de administrar el acceso al directorio principal del proyecto:

```bash
sudo groupadd proyecto
```

Se agregó el usuario administrador `vboxuser`:

```bash
sudo usermod -aG proyecto vboxuser
```

Se verificó la pertenencia:

```bash
getent group proyecto
```

## 6.3 Creación del directorio principal

Se creó el directorio de trabajo:

```bash
sudo mkdir -p /srv/proyecto
```

Se asignó como propietario a `root` y como grupo propietario a `proyecto`:

```bash
sudo chown root:proyecto /srv/proyecto
```

Se establecieron permisos con SGID:

```bash
sudo chmod 2770 /srv/proyecto
```

El valor `2` activa el bit SGID. Esto permite que los nuevos archivos y directorios hereden el grupo propietario del directorio.

Los permisos `770` permiten acceso completo al propietario y al grupo, mientras que los demás usuarios no tienen acceso.

## 6.4 Configuración de ACL

ACL significa *Access Control List* (Lista de Control de Acceso).

Se utilizó para conceder permisos específicos al grupo `auditoria`, sin necesidad de incluirlo como grupo propietario del directorio.

Se concedieron permisos de lectura y recorrido:

```bash
sudo setfacl -m g:auditoria:r-x,o::--- /srv/proyecto
```

Se configuraron ACL predeterminadas para heredar permisos en los nuevos elementos:

```bash
sudo setfacl -m d:u::rwx,d:g::rwx,d:g:auditoria:r-x,d:m::rwx,d:o::--- /srv/proyecto
```

Las ACL predeterminadas permiten que los archivos y subdirectorios nuevos hereden las reglas establecidas en el directorio.

## 6.5 Verificación de permisos y ACL

Se verificó el directorio:

```bash
ls -ld /srv/proyecto
```

Resultado:

```text
drwxrws---+ root proyecto /srv/proyecto
```

Se consultaron las ACL:

```bash
getfacl /srv/proyecto
```

Configuración aplicada:

```text
user::rwx
group::rwx
group:auditoria:r-x
mask::rwx
other::---
default:user::rwx
default:group::rwx
default:group:auditoria:r-x
default:mask::rwx
default:other::---
```

Interpretación:

- `rwx`: el propietario tiene permisos completos.
- `rws`: el grupo tiene permisos completos y está activo el bit SGID.
- `r-x`: el grupo auditoria puede leer y recorrer el directorio.
- `---`: los demás usuarios no tienen acceso.
- `+`: indica que existen ACL adicionales.

---

# 7. Pruebas prácticas de permisos

Se realizaron pruebas para verificar el funcionamiento real de los permisos y no solamente su configuración.

## 7.1 Creación del archivo de prueba

Se creó un archivo dentro del directorio:

```bash
echo "Prueba de permisos del proyecto" | sudo -u vboxuser tee /srv/proyecto/prueba.txt
```

Se verificaron sus permisos:

```bash
sudo ls -l /srv/proyecto/prueba.txt
```

Resultado:

```text
-rw-rw----+ 1 vboxuser proyecto 32 prueba.txt
```

Se consultaron las ACL:

```bash
sudo getfacl /srv/proyecto/prueba.txt
```

Resultado:

```text
user::rw-
group::rwx
group:auditoria:r-x
mask::rw-
other::---
```

Los permisos efectivos de auditoria son de lectura, porque la máscara ACL limita los permisos de acceso.

## 7.2 Prueba de lectura con Carla

Se ejecutó:

```bash
sudo -u carla cat /srv/proyecto/prueba.txt
```

Resultado:

```text
Prueba de permisos del proyecto
```

Carla pudo leer el archivo porque pertenece al grupo `auditoria`.

## 7.3 Prueba de escritura con Carla

Se intentó modificar el archivo:

```bash
sudo -u carla bash -c 'echo "Intento de modificacion" >> /srv/proyecto/prueba.txt'
```

Resultado:

```text
Permission denied
```

La prueba confirmó que Carla puede leer, pero no modificar el archivo.

## 7.4 Prueba de acceso con Beto

Se intentó leer el archivo:

```bash
sudo -u beto cat /srv/proyecto/prueba.txt
```

Resultado:

```text
Permission denied
```

La prueba confirmó que Beto no tiene acceso al directorio del proyecto.

## 7.5 Resumen de resultados

| Usuario | Lectura | Escritura |
|---|---|---|
| vboxuser | Permitida | Permitida |
| carla | Permitida | Denegada |
| elena | Permitida | Denegada |
| beto | Denegada | Denegada |

Estas pruebas permiten comprobar el funcionamiento de los permisos SGID y las ACL configuradas en el servidor.


